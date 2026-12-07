import Foundation

/// Whether the prototype's testing tools exist at all: the "Controls" buttons,
/// the three-finger double-tap, shake in the Simulator, and the `smartcap://debug`,
/// `reset` and `jump` links.
///
/// DEBUG builds always have them. Any other build hides them unless the
/// `prototypeControls` flag is set, for example with the launch argument
/// `-prototypeControls YES`.
enum PrototypeControls {
    static let flagKey = "prototypeControls"

    static var isAvailable: Bool {
        #if DEBUG
        true
        #else
        UserDefaults.standard.bool(forKey: flagKey)
        #endif
    }
}
