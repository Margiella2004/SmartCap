import Foundation

/// How the cap behaves: its light, its sound, alerts and what the lock screen shows.
struct CapSettings: Codable, Equatable, Sendable {
    enum LightPattern: String, Codable, CaseIterable, Sendable {
        case pulse, breathe, steady, off

        var title: String {
            switch self {
            case .pulse: "Pulse"
            case .breathe: "Breathe"
            case .steady: "Steady"
            case .off: "Off"
            }
        }
    }

    enum Tone: String, Codable, CaseIterable, Sendable {
        case chime, softBell, rising, pulse, click

        var title: String {
            switch self {
            case .chime: "Chime"
            case .softBell: "Soft bell"
            case .rising: "Rising"
            case .pulse: "Pulse"
            case .click: "Click"
            }
        }
    }

    static let brightnessLabels = ["Dim", "Normal", "Bright"]
    static let volumeLabels = ["Quiet", "Normal", "Loud"]
    static let pauseChoices = [5, 10, 15]

    var lightPattern: LightPattern = .pulse
    /// 0 dim, 1 normal, 2 bright.
    var brightness = 1
    var tone: Tone = .chime
    /// 0 quiet, 1 normal, 2 loud.
    var volume = 1
    /// Settings › Sound's "Maximum volume", 0...1. Moving it also sets `volume`.
    var maxVolume = 0.8
    var getLouderIfNotTaken = true
    var ringPhoneToo = true
    var lightOnlyInQuietHours = true
    var pauseMinutes = 10
    /// Minutes after midnight.
    var quietStart = 23 * 60 + 30
    var quietEnd = 7 * 60
    var showNameOnLockScreen = false
    /// The person's own name for the cap, if they set one.
    var capName: String?
    /// Opt-in: the bottle chimes when you pass it before your dose.
    var smartNudge = false
    /// "Quiet for today": no light or sound until this moment.
    var quietUntil: Date?

    func isQuiet(at now: Date = Date()) -> Bool { quietUntil.map { now < $0 } ?? false }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = CapSettings()
        lightPattern = try c.decodeIfPresent(LightPattern.self, forKey: .lightPattern) ?? d.lightPattern
        brightness = try c.decodeIfPresent(Int.self, forKey: .brightness) ?? d.brightness
        tone = try c.decodeIfPresent(Tone.self, forKey: .tone) ?? d.tone
        volume = try c.decodeIfPresent(Int.self, forKey: .volume) ?? d.volume
        maxVolume = try c.decodeIfPresent(Double.self, forKey: .maxVolume) ?? d.maxVolume
        getLouderIfNotTaken = try c.decodeIfPresent(Bool.self, forKey: .getLouderIfNotTaken) ?? d.getLouderIfNotTaken
        ringPhoneToo = try c.decodeIfPresent(Bool.self, forKey: .ringPhoneToo) ?? d.ringPhoneToo
        lightOnlyInQuietHours = try c.decodeIfPresent(Bool.self, forKey: .lightOnlyInQuietHours) ?? d.lightOnlyInQuietHours
        pauseMinutes = try c.decodeIfPresent(Int.self, forKey: .pauseMinutes) ?? d.pauseMinutes
        quietStart = try c.decodeIfPresent(Int.self, forKey: .quietStart) ?? d.quietStart
        quietEnd = try c.decodeIfPresent(Int.self, forKey: .quietEnd) ?? d.quietEnd
        showNameOnLockScreen = try c.decodeIfPresent(Bool.self, forKey: .showNameOnLockScreen) ?? d.showNameOnLockScreen
        capName = try c.decodeIfPresent(String.self, forKey: .capName)
        smartNudge = try c.decodeIfPresent(Bool.self, forKey: .smartNudge) ?? d.smartNudge
        quietUntil = try c.decodeIfPresent(Date.self, forKey: .quietUntil)
    }

    /// "10 pm–7 am"
    var quietHoursText: String {
        Self.clock(quietStart) + "–" + Self.clock(quietEnd)
    }

    /// "10 pm", "7:30 am"
    static func clock(_ minutes: Int) -> String {
        let hour = (minutes / 60) % 24
        let minute = minutes % 60
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        let suffix = hour < 12 ? "am" : "pm"
        return minute == 0 ? "\(twelve) \(suffix)" : "\(twelve):" + String(format: "%02d", minute) + " \(suffix)"
    }
}

/// Today's dose: the one record that Home, the Live Activity and notifications
/// all read. Lives in the App Group store.
struct DoseState: Codable, Equatable, Sendable {
    enum Phase: String, Codable, CaseIterable, Sendable {
        case upcoming, aboutToTake, ringing, paused, capOpen, pillOut, taken, missed, away

        /// Where the phase sits on "Reminder → Cap open → Pill out → Closed".
        /// 0 is before the reminder; 4 is complete.
        var step: Int {
            switch self {
            case .upcoming, .missed: 0
            case .aboutToTake, .ringing, .paused, .away: 1
            case .capOpen: 2
            case .pillOut: 3
            case .taken: 4
            }
        }

        /// Whether today's pill has left the bottle.
        var hasPillOut: Bool { step >= 3 }
    }

    enum Proximity: String, Codable, CaseIterable, Sendable {
        case near, sameHome, outOfRange
    }

    enum CapIssue: String, Codable, CaseIterable, Sendable {
        case none, notResponding, batteryLow
    }

    struct Flags: Codable, Equatable, Sendable {
        var capLeftOpen = false
        var noPillTaken = false
        var twoPillsOut = false
    }

    /// The hours the dose can be taken in.
    struct Window: Codable, Equatable, Sendable {
        var startHour = 8
        var startMinute = 0
        var endHour = 11
        var endMinute = 0
        var label = "Morning"

        func start(on day: Date, calendar: Calendar = .current) -> Date {
            calendar.date(bySettingHour: startHour, minute: startMinute, second: 0, of: day) ?? day
        }

        func end(on day: Date, calendar: Calendar = .current) -> Date {
            calendar.date(bySettingHour: endHour, minute: endMinute, second: 0, of: day) ?? day
        }

        /// A dose in the last hour of the window, or after it, counts as late.
        func isLate(_ date: Date, calendar: Calendar = .current) -> Bool {
            date >= end(on: date, calendar: calendar).addingTimeInterval(-3600)
        }

        /// "11:00"
        var closesText: String {
            "\(endHour):" + String(format: "%02d", endMinute)
        }

        /// "8:00–11:00"
        var rangeText: String {
            "\(startHour):" + String(format: "%02d", startMinute) + "–" + closesText
        }
    }

    struct DayRecord: Codable, Equatable, Sendable, Identifiable {
        /// The start of the day.
        var date: Date
        var takenAt: Date?
        var missed = false
        var late = false
        /// 1 (very low) to 5 (great). Only set on days the person answered.
        var mood: Int?
        /// The day's window from the schedule (Part 5), once there is one.
        var expected: Date?
        var opens: Date?
        var closes: Date?
        var status: DoseStatus?
        var source: DoseSource?

        var id: Date { date }
    }

    /// The one-line warnings at the top of the dose module, most urgent first.
    enum Warning: Int, CaseIterable, Sendable {
        case twoPillsOut, capLeftOpen, noPillTaken, capNotResponding, batteryLow

        var text: String {
            switch self {
            case .twoPillsOut: "2 pills out. Put one back?"
            case .capLeftOpen: "Your cap is still open"
            case .noPillTaken: "No pill taken. Still need it?"
            case .capNotResponding: "Cap not responding"
            case .batteryLow: "Cap battery low"
            }
        }
    }

    static let maxPauses = 2

    var phase: Phase = .upcoming
    var proximity: Proximity = .sameHome
    var pillsLeft = 25
    var takenAt: Date?
    /// Set while `phase` is `paused`.
    var pausedUntil: Date?
    /// How many times the alert has been paused in this window.
    var pauseCount = 0
    var spotName = "Kitchen table"
    var roomName = "Kitchen"
    var capIssue: CapIssue = .none
    var flags = Flags()
    var window = Window()
    var history: [DayRecord] = []
    /// "Sertraline 50 mg", for the lock screen.
    var medicationName = "Your medication"
    var settings = CapSettings()
    /// The current reminder window from `ScheduleEngine`, once a routine and
    /// an anchor time exist.
    var schedule: DoseSchedule?
    /// The time anchor's name, for copy like "right after coffee".
    var anchorName: String?

    /// The window's last 15 minutes, set by the ladder's last call.
    var windowClosingSoon = false

    /// False while the debug menu's "Disconnect cap" is on.
    var isCapConnected = true
    /// True once today's pill has been taken off the count, so stepping back and
    /// forth through the phases never counts it twice.
    var pillCountedToday = false
    /// True once the pill count and last dose from onboarding have been copied in.
    var adoptedOnboarding = false

    init() {}

    /// Older saved states decode too: anything missing takes its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = DoseState()
        phase = try c.decodeIfPresent(Phase.self, forKey: .phase) ?? d.phase
        proximity = try c.decodeIfPresent(Proximity.self, forKey: .proximity) ?? d.proximity
        pillsLeft = try c.decodeIfPresent(Int.self, forKey: .pillsLeft) ?? d.pillsLeft
        takenAt = try c.decodeIfPresent(Date.self, forKey: .takenAt)
        pausedUntil = try c.decodeIfPresent(Date.self, forKey: .pausedUntil)
        pauseCount = try c.decodeIfPresent(Int.self, forKey: .pauseCount) ?? d.pauseCount
        spotName = try c.decodeIfPresent(String.self, forKey: .spotName) ?? d.spotName
        roomName = try c.decodeIfPresent(String.self, forKey: .roomName) ?? d.roomName
        capIssue = try c.decodeIfPresent(CapIssue.self, forKey: .capIssue) ?? d.capIssue
        flags = try c.decodeIfPresent(Flags.self, forKey: .flags) ?? d.flags
        window = try c.decodeIfPresent(Window.self, forKey: .window) ?? d.window
        history = try c.decodeIfPresent([DayRecord].self, forKey: .history) ?? d.history
        medicationName = try c.decodeIfPresent(String.self, forKey: .medicationName) ?? d.medicationName
        settings = try c.decodeIfPresent(CapSettings.self, forKey: .settings) ?? d.settings
        schedule = try c.decodeIfPresent(DoseSchedule.self, forKey: .schedule)
        anchorName = try c.decodeIfPresent(String.self, forKey: .anchorName)
        windowClosingSoon = try c.decodeIfPresent(Bool.self, forKey: .windowClosingSoon) ?? false
        isCapConnected = try c.decodeIfPresent(Bool.self, forKey: .isCapConnected) ?? d.isCapConnected
        pillCountedToday = try c.decodeIfPresent(Bool.self, forKey: .pillCountedToday) ?? d.pillCountedToday
        adoptedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .adoptedOnboarding) ?? d.adoptedOnboarding
    }

    var step: Int { phase.step }
    var canPause: Bool { pauseCount < Self.maxPauses }

    /// The single warning to show, if any.
    var warning: Warning? {
        if flags.twoPillsOut { return .twoPillsOut }
        if flags.capLeftOpen { return .capLeftOpen }
        if flags.noPillTaken { return .noPillTaken }
        if capIssue == .notResponding || !isCapConnected { return .capNotResponding }
        if capIssue == .batteryLow { return .batteryLow }
        return nil
    }

    func record(on day: Date, calendar: Calendar = .current) -> DayRecord? {
        history.first { calendar.isDate($0.date, inSameDayAs: day) }
    }
}
