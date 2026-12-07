import Foundation

/// Add new reproducible situations here as the prototype grows.
enum PrototypeScenario: String, CaseIterable, Identifiable {
    case ready, unpaired, lowStock, empty, taken, unlocked, notFound, bluetoothOff, timedOut
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ready: "Ready to take · paired cap"
        case .unpaired: "No cap · manual logging"
        case .lowStock: "Low stock · 3 pills"
        case .empty: "Empty bottle"
        case .taken: "Already taken today"
        case .unlocked: "Bottle unlocked · awaiting confirmation"
        case .notFound: "Unlock failed · cap not found"
        case .bluetoothOff: "Unlock failed · Bluetooth off"
        case .timedOut: "Unlock failed · timed out"
        }
    }
}

extension OnboardingModel {
    func selectPrototypeScenario(_ scenario: PrototypeScenario) {
        pendingPrototypeScenario = scenario
        isDebugMenuPresented = false
    }

    /// Called after the controller closes, avoiding competing sheet presentations.
    func applyPendingPrototypeScenario() {
        guard let scenario = pendingPrototypeScenario else { return }
        pendingPrototypeScenario = nil
        dismissBottleSheet()
        jump(to: .home)
        lastDoseTakenAt = nil
        setPillCount(30)
        cap = CapInfo(pillCount: 30, batteryPercent: 100)
        debug.capBehaviour = .success
        switch scenario {
        case .ready: break
        case .unpaired: cap = nil
        case .lowStock: setPillCount(3)
        case .empty: setPillCount(0)
        case .taken:
            setPillCount(29)
            lastDoseTakenAt = Date()
        case .unlocked: bottlePhase = .unlocked
        case .notFound:
            debug.capBehaviour = .neverFound
            bottlePhase = .failed(.notFound)
        case .bluetoothOff:
            debug.capBehaviour = .bluetoothOff
            bottlePhase = .failed(.bluetoothOff)
        case .timedOut: bottlePhase = .failed(.timedOut)
        }
        applyDebugSettings()
        log.record("prototype_scenario", ["scenario": scenario.rawValue])
    }
}
