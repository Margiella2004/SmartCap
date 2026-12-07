import SceneKit
import SwiftUI

/// Shows the controller's scene. Touches are handled in SwiftUI, on top of this.
struct SpaceSceneView: UIViewRepresentable {
    let controller: SpaceSceneController

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = controller.scene
        view.pointOfView = controller.cameraNode
        view.backgroundColor = .white
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false
        view.isAccessibilityElement = false
        controller.setDisplayScale(context.environment.displayScale)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        controller.setDisplayScale(context.environment.displayScale)
    }

    static func dismantleUIView(_ view: SCNView, coordinator: ()) {
        view.scene = nil
    }
}
