import Observation
import SwiftUI

/// Carrying the pill bottle around the 3D space: picking it up, moving it live,
/// snapping onto surfaces, hovering over another room to move there, and putting
/// it down.
///
/// The bottle itself lives in the scene. This turns touches into where it should
/// go, keeps the snap, and tells the model where it ended up.
@MainActor
@Observable
final class BottleSession {
    private(set) var isCarrying = false
    /// The surface the carried bottle is snapped to.
    private(set) var snappedObjectID: String?
    /// The room the carried bottle is being held over, about to be opened.
    private(set) var hoverRoomID: String?
    /// A short correction after a tap or a drop that missed. It clears itself.
    private(set) var feedback: String?

    static let invalidPlacementMessage = "Choose an outlined table or shelf."

    /// The spot on the surface is aimed this far above the finger, and the bottle
    /// floats above that, so the finger never covers either.
    static let aimLift: CGFloat = 30
    /// How long the bottle has to be held over another room before the view moves there.
    static let roomHoverDelay: TimeInterval = 0.5

    @ObservationIgnored private let model: OnboardingModel
    @ObservationIgnored private let controller: SpaceSceneController
    @ObservationIgnored private var tracker = SnapTracker()
    @ObservationIgnored private var startedAt = Date()
    @ObservationIgnored private var startFinger = CGPoint.zero
    @ObservationIgnored private var lastFinger = CGPoint.zero
    /// From the finger to the aimed spot, at the moment the bottle was picked up.
    @ObservationIgnored private var grabOffset = CGSize.zero

    /// The other rooms' drop zones, as rectangles in the view.
    @ObservationIgnored private var dropZones: [String: CGRect] = [:]
    @ObservationIgnored private var hoverTask: Task<Void, Never>?
    @ObservationIgnored private var followTask: Task<Void, Never>?
    @ObservationIgnored private var feedbackTask: Task<Void, Never>?
    /// After a move to another room, the finger has to leave the drop zones before
    /// it can trigger another. A new room's zone can appear right under it.
    @ObservationIgnored private var mustLeaveZones = false
    /// The room this session is moving the view to, so the screen doesn't treat
    /// the change of room as a reason to put the bottle back.
    @ObservationIgnored private var pendingFocus: String?

    init(model: OnboardingModel, controller: SpaceSceneController) {
        self.model = model
        self.controller = controller
    }

    // MARK: What the screen says

    /// The surface the words describe: the one under the bottle while it is being
    /// carried over a target, otherwise where it was last put down.
    private var describedObject: SpaceObject? {
        guard let id = (isCarrying ? snappedObjectID : nil) ?? model.chosenSpotID else { return nil }
        return model.space?.object(id)
    }

    var title: String {
        guard let object = describedObject else { return "Find a spot for your bottle" }
        return "Keep it on the \(object.displayName)"
    }

    /// Heat and steam are information, never a block: it's the person's call.
    var note: String {
        if let warning = describedObject?.warning {
            return warning.note
        }
        return "Drag the bottle onto any table or shelf."
    }

    // MARK: Targets

    /// The surfaces the bottle can go on right now, as points in the view.
    func targets() -> [SnapTarget] {
        let camera = controller.camera
        return controller.targetObjects.map { object in
            SnapTarget(id: object.id, point: camera.project(object.topCentre))
        }
    }

    /// The catch radius around each target, for the debug overlay.
    var snapRadius: CGFloat {
        SnapTracker(scale: snapScale).enterRadius
    }

    /// Zoomed out, surfaces sit closer together on screen, so the catch area shrinks.
    private var snapScale: CGFloat {
        controller.camera.pointsPerMetre / 60
    }

    // MARK: Carrying

    /// A touch came down. Returns true if it picked up the bottle.
    func begin(at finger: CGPoint) -> Bool {
        guard !isCarrying, controller.isOnBottle(finger) else { return false }
        isCarrying = true
        startedAt = Date()
        startFinger = finger
        lastFinger = finger
        let ground = controller.bottleGroundPoint
        grabOffset = CGSize(width: ground.x - finger.x, height: ground.y - finger.y)
        tracker = SnapTracker(scale: snapScale)
        snappedObjectID = nil
        mustLeaveZones = false
        clearFeedback()

        Haptics.play(.lift)
        controller.setTargetsVisible(true)
        model.log.record("bottle_drag_start", ["from": model.chosenSpotID ?? "tray"])
        move(to: finger, announcesSnap: false)
        return true
    }

    func move(to finger: CGPoint) {
        move(to: finger, announcesSnap: true)
    }

    private func move(to finger: CGPoint, announcesSnap: Bool) {
        guard isCarrying else { return }
        lastFinger = finger

        // The bottle starts under the finger. As the finger travels, the aim eases
        // up to sit above it, so there is no jump at the moment of pick-up.
        let travelled = hypot(finger.x - startFinger.x, finger.y - startFinger.y)
        let ease = min(travelled / 70, 1)
        let aim = CGPoint(
            x: finger.x + grabOffset.width * (1 - ease),
            y: finger.y + grabOffset.height * (1 - ease) - Self.aimLift * ease
        )

        if tracker.update(bottle: aim, targets: targets()) {
            snappedObjectID = tracker.snappedID
            controller.setSnappedObject(snappedObjectID)
            if announcesSnap {
                Haptics.play(.snap)
            }
        }

        if let snappedObjectID {
            controller.holdBottle(over: snappedObjectID)
        } else {
            controller.carryBottle(above: controller.surface(under: aim))
        }

        updateRoomHover(finger: finger)
    }

    /// The finger lifted.
    func end() {
        guard isCarrying else { return }
        let seconds = String(format: "%.2f", Date().timeIntervalSince(startedAt))

        if let objectID = snappedObjectID {
            let moved = objectID != model.chosenSpotID
            model.setBottleSpot(objectID)
            controller.restBottle(on: objectID, animated: true)
            Haptics.play(.drop)
            model.log.record("bottle_drop", [
                "snapped": "true", "object": objectID, "moved": String(moved), "seconds": seconds,
            ])
            finish()
            if moved { announcePlacement(objectID) }
        } else {
            // Let go in mid-air: it goes back to where it was.
            returnBottle(animated: true)
            Haptics.play(.returnToTray)
            model.log.record("bottle_drop_failed", ["snapped": "false", "seconds": seconds])
            finish()
            showInvalidPlacement()
        }
    }

    /// Back to its last surface, or to the tray if it has never been put down.
    private func returnBottle(animated: Bool) {
        if let home = model.chosenSpot?.id {
            controller.restBottle(on: home, animated: animated)
        } else {
            controller.restBottleInTray(animated: animated)
        }
    }

    /// A tap on a surface sends the bottle there: the way to place it without
    /// dragging. A tap on anything else says what would have worked.
    @discardableResult
    func send(to objectID: String?) -> Bool {
        guard !isCarrying else { return false }
        // Tapping the surface the bottle is already on isn't a mistake.
        if let objectID, objectID == model.chosenSpotID { return false }
        guard let objectID, controller.targetObjects.contains(where: { $0.id == objectID }) else {
            showInvalidPlacement()
            return false
        }
        clearFeedback()
        model.setBottleSpot(objectID)
        controller.restBottle(on: objectID, animated: true)
        Haptics.play(.drop)
        model.log.record("bottle_tap_placed", ["object": objectID])
        announcePlacement(objectID)
        return true
    }

    /// A surface picked from the "Choose from a list" sheet. It opens the surface's
    /// room if another one is on screen, then places the bottle exactly as a tap does.
    func sendFromList(_ objectID: String) {
        guard !isCarrying, let object = model.space?.object(objectID), object.isBottleSafe else { return }
        if let focused = model.focusedRoomID, focused != object.roomId {
            controller.setFocus(roomID: object.roomId)
            model.focusRoom(object.roomId)
        }
        send(to: objectID)
    }

    private func announcePlacement(_ objectID: String) {
        guard let object = model.space?.object(objectID) else { return }
        let warning = object.warning.map { " \($0.label)." } ?? ""
        AccessibilityNotification.Announcement("Bottle on the \(object.displayName).\(warning)").post()
    }

    // MARK: Feedback

    /// "Choose an outlined table or shelf.", with those tables and shelves
    /// outlined while it shows.
    private func showInvalidPlacement() {
        feedbackTask?.cancel()
        feedback = Self.invalidPlacementMessage
        controller.setTargetsVisible(true)
        AccessibilityNotification.Announcement(Self.invalidPlacementMessage).post()
        feedbackTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2.6)) } catch { return }
            self?.clearFeedback()
        }
    }

    private func clearFeedback() {
        feedbackTask?.cancel()
        feedbackTask = nil
        guard feedback != nil else { return }
        feedback = nil
        if !isCarrying {
            controller.setTargetsVisible(false)
        }
    }

    private func finish() {
        isCarrying = false
        snappedObjectID = nil
        tracker.reset()
        cancelRoomHover()
        followTask?.cancel()
        followTask = nil
        mustLeaveZones = false
        controller.setSnappedObject(nil)
        controller.setTargetsVisible(false)
    }

    /// Leaving the screen, or the app, mid-carry: put the bottle back.
    func reset() {
        clearFeedback()
        guard isCarrying else { return }
        returnBottle(animated: false)
        finish()
    }

    // MARK: Moving to another room

    /// Where the other rooms' drop zones are in the view. They only exist while
    /// the bottle is being carried inside a room.
    func setDropZones(_ zones: [String: CGRect]) {
        dropZones = zones
    }

    /// The room on screen changed. If this session caused it, the carry goes on;
    /// anything else puts the bottle back first.
    func focusDidChange(to roomID: String?) {
        if isCarrying, pendingFocus == roomID {
            pendingFocus = nil
            return
        }
        pendingFocus = nil
        reset()
        controller.setFocus(roomID: roomID)
    }

    /// Holding the bottle over another room for half a second opens that room.
    /// A bottle that has snapped onto a surface never counts as hovering, so a
    /// surface near the edge can't be mistaken for a move.
    private func updateRoomHover(finger: CGPoint) {
        let zone = snappedObjectID == nil
            ? dropZones.first { $0.value.insetBy(dx: -10, dy: -5).contains(finger) }?.key
            : nil

        if mustLeaveZones {
            if zone == nil { mustLeaveZones = false }
            return
        }
        guard zone != hoverRoomID else { return }

        hoverTask?.cancel()
        hoverRoomID = zone
        guard let zone else { return }

        hoverTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(Self.roomHoverDelay)) } catch { return }
            self?.moveToRoom(zone)
        }
    }

    private func cancelRoomHover() {
        hoverTask?.cancel()
        hoverTask = nil
        hoverRoomID = nil
    }

    private func moveToRoom(_ roomID: String) {
        guard isCarrying, hoverRoomID == roomID, model.space?.room(roomID) != nil else { return }
        cancelRoomHover()
        mustLeaveZones = true

        // The old room's surfaces stop being targets, so let go of any snap.
        tracker.reset()
        snappedObjectID = nil
        controller.setSnappedObject(nil)

        pendingFocus = roomID
        controller.setFocus(roomID: roomID)
        model.focusRoom(roomID)
        Haptics.play(.roomTap)
        model.log.record("bottle_room_switch", ["room": roomID])
        if let name = model.space?.room(roomID)?.name {
            AccessibilityNotification.Announcement("Moved to the \(name.lowercased())").post()
        }
        followCamera()
    }

    /// While the camera travels to the new room, keep the bottle under a finger
    /// that may not be moving.
    private func followCamera() {
        followTask?.cancel()
        followTask = Task { [weak self] in
            for _ in 0..<50 {
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
                guard let self, self.isCarrying else { return }
                self.move(to: self.lastFinger, announcesSnap: true)
            }
        }
    }
}
