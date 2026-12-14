import Foundation

// needs clinician review
// Every line of the missed-dose and trusted-contact flow. The two-missed-
// doses threshold, the 3-hour deadline and the daytime-only rule were
// chosen for the prototype and need a clinician to check them.

enum ContactCopy {
    /// Hours between the Level 2 warning and the text to the contact.
    static let deadlineHours = 3
    /// A warning after this hour waits until the next morning.
    static let latestHour = 20
    static let morningHour = 10
    /// Days before "hasn't said yes" appears.
    static let inviteWaitDays = 3

    // MARK: Level 1

    static let missedOnceTitle = "You missed yesterday's dose"
    static let missedOnceBody = "That's OK. Take today's at your usual time. Don't double up."
    static let missedOnceTook = "I did take it"
    static let missedOnceOK = "OK"

    // MARK: Level 2, not set up

    static let offerEyebrow = "Two missed in a row"
    static let offerTitle = "Would it help to have someone check in?"
    static let offerBody = "If it happens again, we can text someone you trust to check in."
    static let offerChoose = "Choose someone"
    static let offerNotNow = "Not now"
    static let offerNever = "Don't ask again"

    // MARK: Sign-up

    static let howTitle = "How check-ins work"
    static let howSteps: [(symbol: String, title: String, detail: String)] = [
        ("person.crop.circle.badge.plus", "You choose someone", "They say yes to an invite first."),
        ("bell.badge", "Two missed in a row", "We ask you first. You have 3 hours."),
        ("message", "Then one short text", "Never your medication or mood."),
    ]
    static let howFooter = "Turn it off any time in Settings."

    static let previewTitle = "What they'll get"
    static let previewBody = "Your invite first. Then one text, only if you miss two in a row and don't answer:"
    static func inviteText(_ name: String) -> String {
        "Hi \(name), I'm using SmartCap to stay on track with something. Would you be OK being the person it texts if I go quiet for a couple of days? Reply YES to say OK."
    }
    static func checkInText(_ name: String) -> String {
        "Hi \(name), this is SmartCap. Your friend hasn't checked in for a couple of days. Could you reach out to them?"
    }
    static let previewNever = "They never see your medication, your doses or your check-ins."

    static func waitingTitle(_ name: String) -> String { "Waiting for \(name)" }
    static func waitingBody(_ name: String) -> String { "We'll let you know when \(name) says yes. Until then, nothing is sent." }
    static func acceptedTitle(_ name: String) -> String { "\(name) said yes" }
    static func acceptedBody(_ name: String) -> String {
        "If you miss two doses in a row, we'll tell you first. \(name) only hears from us if you don't answer."
    }

    static func notAcceptedTitle(_ name: String) -> String { "\(name) hasn't said yes yet" }
    static let notAcceptedBody = "Invites get missed. You can send a reminder, or choose someone else."

    // MARK: Level 2, set up

    static func warningTitle(_ name: String, at time: String) -> String { "We'll check in with \(name) at \(time)" }
    static let warningBody = "Two missed in a row. Tell us you're OK and we won't send anything."
    static let warningTook = "I took it"
    static func warningOK(_ name: String) -> String { "I'm OK, don't tell \(name)" }

    // MARK: Level 3

    static func sentTitle(_ name: String) -> String { "We let \(name) know" }
    static func sentBody(_ name: String) -> String { "We asked \(name) to check in. Nothing else was shared." }
    static func sentMessage(_ name: String) -> String { "Message \(name)" }

    // MARK: Notifications (no medication or mood on the lock screen)

    static func warningNotification(_ name: String, at time: String) -> String {
        "Two missed in a row. We'll check in with \(name) at \(time) unless you answer."
    }
}
