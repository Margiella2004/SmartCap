import AchooDesignSystem
import PhotosUI
import SwiftUI
import Vision
import VisionKit

/// #4. Reads the bottle's label with on-device text recognition, laid out
/// like Klarna's card scanner: a heading, a rounded camera panel with a
/// label-shaped outline, a hint, "Or", then "Type it in" and "Use a photo".
/// Recognised text is matched and thrown away; nothing is stored.
struct LabelScanScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var result: ScanResult?
    @State private var flash = false
    @State private var attempt = 0
    @State private var photo: PhotosPickerItem?

    enum ScanResult: Identifiable, Equatable {
        case found(LabelMatch)
        case notFound
        var id: String {
            switch self {
            case .found(let match): match.summary
            case .notFound: "notFound"
            }
        }
    }

    /// The Simulator has no camera scanner, so it always uses the fake.
    private var usesFake: Bool {
        model.debug.fakeLabelScan || !(DataScannerViewController.isSupported && DataScannerViewController.isAvailable)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 2) {
                    Text("Scan your label")
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Pharmacy label")
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }

                cameraPanel
                    .padding(.top, BrandSpace.medium)

                orDivider
                    .padding(.vertical, BrandSpace.medium)

                VStack(spacing: 0) {
                    Button { typeInstead() } label: {
                        ScanOptionRow(symbol: "pencil", title: "Type it in")
                    }
                    .buttonStyle(SettingsRowStyle())
                    .accessibilityIdentifier("scan.type")
                    Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, 48)
                    PhotosPicker(selection: $photo, matching: .images) {
                        ScanOptionRow(symbol: "photo", title: "Use a photo")
                    }
                    .buttonStyle(SettingsRowStyle())
                    .accessibilityIdentifier("scan.photo")
                }
                .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, BrandSpace.tight)
            .padding(.bottom, BrandSpace.page)
        }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        .task(id: attempt) { await run() }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task { await read(item) }
        }
        .sheet(item: $result) { result in
            ScanResultSheet(
                result: result,
                onUse: { match in
                    self.result = nil
                    model.useLabel(match)
                },
                onRetry: retry,
                onType: {
                    self.result = nil
                    typeInstead()
                }
            )
            .fittedSheet()
            .interactiveDismissDisabled()
        }
    }

    /// Klarna's tall black panel, with the label's wide shape in the middle
    /// and the one hint along the bottom.
    private var cameraPanel: some View {
        ZStack {
            RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                .fill(Color.black)
            if !usesFake, result == nil {
                LabelScanner { text in
                    guard result == nil, let match = LabelParser.parse(text) else { return }
                    found(match)
                }
                .id(attempt)
                .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            }
            // The label's shape: wide and short, like a pharmacy sticker.
            RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous)
                .strokeBorder(.white, lineWidth: flash ? 5 : 2)
                .background(
                    RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).fill(.white.opacity(flash ? 0.25 : 0))
                )
                .aspectRatio(1.7, contentMode: .fit)
                .padding(.horizontal, 40)
            Text("Turn the bottle slowly")
                .achooTypography(BrandType.metadata)
                .foregroundStyle(.white.opacity(0.85))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, BrandSpace.page)
        }
        .frame(height: 380)
        .accessibilityElement()
        .accessibilityLabel("Camera. Hold the label inside the frame and turn the bottle slowly.")
    }

    private var orDivider: some View {
        HStack(spacing: BrandSpace.small) {
            Rectangle().fill(DS.Colour.line).frame(height: 1)
            Text("Or").achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
            Rectangle().fill(DS.Colour.line).frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private func typeInstead() {
        model.path.removeAll { $0 == .labelScan }
        model.push(.addMedication)
    }

    private func found(_ match: LabelMatch) {
        Haptics.play(.success)
        model.log.record("label_scan", ["result": "match", "medication": match.medication.id])
        withAnimation(DS.Motion.fadeQuick) { flash = true }
        if match.isPartial {
            // Some details didn't scan: show what did, and what's missing.
            model.partialLabel = match
            model.path.removeAll { $0 == .labelScan }
            model.push(.scanCheck)
        } else {
            result = .found(match)
        }
        Task {
            try? await Task.sleep(for: .seconds(DS.Motion.seconds(0.25)))
            withAnimation(DS.Motion.fadeQuick) { flash = false }
        }
    }

    private func notFound() {
        model.log.record("label_scan", ["result": "no_match"])
        Haptics.play(.nudge)
        result = .notFound
    }

    private func retry() {
        result = nil
        attempt += 1
    }

    private func run() async {
        if usesFake {
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard result == nil else { return }
            if model.debug.labelScanFails {
                notFound()
            } else if model.debug.labelScanPartial, let fake = LabelParser.parse("SERTRALINE HCL TABLET") {
                found(fake)
            } else if let fake = LabelParser.parse("SERTRALINE HCL 50 MG TABLET  QTY 30") {
                found(fake)
            }
            return
        }
        do { try await Task.sleep(for: .seconds(10)) } catch { return }
        if result == nil { notFound() }
    }

    /// A photo from the library: read once with Vision, then dropped.
    private func read(_ item: PhotosPickerItem) async {
        defer { photo = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data)?.cgImage else { return notFound() }
        let text = await Task.detached { LabelPhotoReader.text(in: image) }.value
        if let match = LabelParser.parse(text) { found(match) } else { notFound() }
    }
}

/// Text from a still image, on the device. Nothing is kept.
enum LabelPhotoReader {
    nonisolated static func text(in image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    }
}

/// #5. What the scan found, as a sheet: "This is it" / "Scan again". When
/// nothing was found: "Type it in" / "Try again". Like Target's scan result
/// and Apple Health's "No Results".
/// Klarna's small grey rows: a line icon, the option, a chevron.
struct ScanOptionRow: View {
    let symbol: String
    let title: String

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title).achooTypography(BrandType.metadata)
            Spacer(minLength: BrandSpace.tight)
            HL.chevronRight.view(size: 14)
        }
        .foregroundStyle(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.medium)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

struct ScanResultSheet: View {
    let result: LabelScanScreen.ScanResult
    let onUse: (LabelMatch) -> Void
    let onRetry: () -> Void
    let onType: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch result {
        case .found(let match):
            SheetLayout(title: "Is this your medication?", message: nil, onClose: { dismiss() }) {
                HStack(spacing: BrandSpace.small) {
                    ArtSlot(name: ArtName.bottle, size: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title(match)).achooTypography(BrandType.section).foregroundStyle(DS.Colour.ink)
                        if let count = count(match) {
                            Text(count).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(BrandSpace.medium)
                .settingsCard()
                .padding(.top, BrandSpace.medium)
            } buttons: {
                PrimaryButton("This is it") { onUse(match) }
                    .accessibilityIdentifier("scan.result.use")
                AchooAction("Scan again", style: .outline, action: onRetry)
            }
        case .notFound:
            SheetLayout(
                title: "We couldn't read the label",
                message: "Try more light, or type the name instead.",
                art: "art.scan.noResult",
                onClose: { dismiss() }
            ) {
                PrimaryButton("Type it in", action: onType)
                    .accessibilityIdentifier("scan.result.type")
                AchooAction("Try again", style: .outline, action: onRetry)
            }
        }
    }

    private func title(_ match: LabelMatch) -> String {
        var text = match.medication.name
        if let mg = match.strengthMg { text += " " + MedicationCatalog.strengthText(mg) }
        return text
    }

    private func count(_ match: LabelMatch) -> String? {
        guard let quantity = match.quantity else { return nil }
        let form = match.form ?? match.medication.forms.first ?? .tablet
        return form.count(quantity) + " in the bottle"
    }
}

/// The live text scanner. It reports everything it can currently read as one string.
private struct LabelScanner: UIViewControllerRepresentable {
    let onText: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onText: onText) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .balanced,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onText = onText
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onText: (String) -> Void

        init(onText: @escaping (String) -> Void) { self.onText = onText }

        private func report(_ items: [RecognizedItem]) {
            let text = items.compactMap { item -> String? in
                if case .text(let text) = item { return text.transcript }
                return nil
            }
            .joined(separator: " ")
            if !text.isEmpty { onText(text) }
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd added: [RecognizedItem], allItems: [RecognizedItem]) {
            report(allItems)
        }

        func dataScanner(_ scanner: DataScannerViewController, didUpdate updated: [RecognizedItem], allItems: [RecognizedItem]) {
            report(allItems)
        }
    }
}
