import Foundation

extension OnboardingModel {
    /// The flags about the bottle that live outside `SetupState` while the app
    /// runs are saved inside it.
    func stashBottleState() {
        setup.bottlePlacedPhysically = bottlePlacedPhysically
        setup.bottleReminderPending = bottleReminderPending
        setup.bottleSpotSource = bottleSpotSource
    }

    func unstashBottleState() {
        bottlePlacedPhysically = setup.bottlePlacedPhysically ?? false
        bottleReminderPending = setup.bottleReminderPending ?? false
        bottleSpotSource = setup.bottleSpotSource
    }
}
