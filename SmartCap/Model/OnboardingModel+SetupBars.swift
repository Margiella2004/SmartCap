import Foundation

extension OnboardingModel {
    /// The setup progress line's pieces for the current step, or nil off setup.
    /// A piece fills with the steps of it already reached, in setup order.
    var setupBars: [SetupBar]? {
        let route = SetupStage.normalized(currentRoute)
        guard route.isSetupStep, let here = Route.setupFlow.firstIndex(of: route) else { return nil }
        func reached(_ step: Route) -> Bool {
            (Route.setupFlow.firstIndex(of: step) ?? .max) <= here
        }
        let stages = SetupStage.allCases.filter {
            switch $0 {
            case .refills: path.contains(.refillMethod)
            // Once you're past "Someone to check in", so a contact saved
            // earlier doesn't show the piece from the start.
            case .contact: setup.trustedContact != nil && reached(.routineIntro)
            case .routine: path.contains(.routineList)
            default: true
            }
        }
        return stages.map { stage in
            let fill: Double = stage.routes.isEmpty
                ? 1
                : Double(stage.routes.filter(reached).count) / Double(stage.routes.count)
            return SetupBar(stage: stage, fill: fill)
        }
    }
}
