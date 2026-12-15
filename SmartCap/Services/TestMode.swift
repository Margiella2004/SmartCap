import Foundation

/// While test mode is on, nothing in the app can place a real call or send a
/// real text or message: the prescriber, a pharmacy or a trusted contact.
/// Each of those actions shows "Test mode: this would call Dr. Lee at …" instead.
///
/// On by default. The debug menu can turn it off only behind a confirmation.
@MainActor
enum TestMode {
    static let key = "testModeOff"

    static var isOn: Bool {
        get { !UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(!newValue, forKey: key) }
    }

    /// What the test-mode sheet says in place of the real action.
    static func description(of action: String) -> String {
        "Test mode: this would \(action)"
    }
}
