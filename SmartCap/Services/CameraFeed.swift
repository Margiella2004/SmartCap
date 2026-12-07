import AVFoundation
import Observation
import SwiftUI

/// The live camera behind the fake scan. It shows the real camera feed and checks
/// coarse scene brightness so dark-room coaching only appears when the room is dim.
@MainActor
@Observable
final class CameraFeed {
    /// Coarse ambient brightness flag sampled from the live video feed.
    private(set) var isTooDark = false

    @ObservationIgnored var session: AVCaptureSession { worker.session }
    @ObservationIgnored private let worker = CaptureWorker()
    @ObservationIgnored private var darkSince: CFAbsoluteTime?

    init() {
        worker.onLuma = { [weak self] luma in
            Task { @MainActor [weak self] in
                self?.updateBrightness(luma)
            }
        }
    }

    /// False in the Simulator, where there is no camera.
    static var isAvailable: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        AVCaptureDevice.default(for: .video) != nil
        #endif
    }

    static var isAuthorized: Bool {
        isAvailable && AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    }

    /// Asks for the camera the first time. A "no" simply means a dark background.
    @discardableResult
    static func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }

    func start() {
        worker.start()
    }

    func stop() {
        worker.stop()
        darkSince = nil
        isTooDark = false
    }

    private func updateBrightness(_ luma: Double) {
        let now = CFAbsoluteTimeGetCurrent()
        if luma < 0.14 {
            if let since = darkSince {
                if now - since >= 1.0 {
                    isTooDark = true
                }
            } else {
                darkSince = now
            }
        } else if luma > 0.19 {
            darkSince = nil
            isTooDark = false
        }
    }
}

/// Runs all AVFoundation setup and frame-brightness sampling on a dedicated serial queue.
private final class CaptureWorker: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    var onLuma: (@Sendable (Double) -> Void)?

    private let queue = DispatchQueue(label: "smartcap.camera")
    private let videoOutput = AVCaptureVideoDataOutput()
    private var isConfigured = false
    private var lastLumaCheck = CFAbsoluteTimeGetCurrent()

    func start() {
        queue.async { [self] in
            configureIfNeeded()
            if isConfigured, !session.isRunning {
                session.startRunning()
            }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private func configureIfNeeded() {
        guard !isConfigured,
              let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(input)
        else { return }
        session.beginConfiguration()
        session.sessionPreset = .high
        session.addInput(input)

        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(videoOutput) {
            videoOutput.setSampleBufferDelegate(self, queue: queue)
            session.addOutput(videoOutput)
        }

        session.commitConfiguration()
        isConfigured = true
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastLumaCheck >= 0.4 else { return }
        lastLumaCheck = now

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return }
        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let bytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        guard width > 0, height > 0 else { return }

        let bytes = baseAddress.assumingMemoryBound(to: UInt8.self)
        let stepX = max(width / 8, 1)
        let stepY = max(height / 8, 1)
        var sum = 0
        var samples = 0
        var y = stepY / 2
        while y < height {
            var x = stepX / 2
            while x < width {
                sum += Int(bytes[y * bytesPerRow + x])
                samples += 1
                x += stepX
            }
            y += stepY
        }
        guard samples > 0 else { return }
        let averageLuma = Double(sum) / (Double(samples) * 255.0)
        onLuma?(averageLuma)
    }
}

struct CameraPreview: UIViewRepresentable {
    let feed: CameraFeed

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = feed.session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.backgroundColor = UIColor(white: 0.16, alpha: 1)
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

        var previewLayer: AVCaptureVideoPreviewLayer {
            // The layer class is set above, so this cast always succeeds.
            layer as! AVCaptureVideoPreviewLayer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            // The app is portrait only.
            if let connection = previewLayer.connection, connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }
}
