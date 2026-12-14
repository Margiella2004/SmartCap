import AchooDesignSystem
import SwiftUI

// Prototype only: a map of the whole app, opened from the state controller.
// Every box is a screen; tap one and the app goes there, with sample data
// filled in so the screen makes sense. Reopen the controller to come back.

/// A screen inside the tab shell that the map can open.
enum AppMapTarget: Equatable {
    case home, journal, help
    case settings(SettingsScreen.Section)
    case control, findBottle, notTaken, confirmation, medicationDetails

    var tab: MainTab {
        switch self {
        case .journal: .journal
        default: .today
        }
    }
}

/// One box on the map.
private struct MapNode: Identifiable {
    let id: String
    let title: String
    let note: String
    let open: (OnboardingModel) -> Void
}

/// A group of boxes: a tab, or a stretch of onboarding.
private struct MapGroup: Identifiable {
    let id: String
    let title: String
    let icon: HL
    let summary: String
    /// Drawn as a chain with arrows (a flow) or as branches off the first box.
    let isFlow: Bool
    let nodes: [MapNode]
}

extension OnboardingModel {
    /// Opens a screen from the app map: closes the controller, sets up the
    /// sample person, and lands on the screen with the state it needs.
    fileprivate func openFromMap(_ title: String, _ body: (OnboardingModel) -> Void) {
        appMapLastOpened = title
        isDebugMenuPresented = false
        isScanPresented = false
        body(self)
    }

    fileprivate func openInTabs(_ target: AppMapTarget, title: String, prepare: ((OnboardingModel) -> Void)? = nil) {
        openFromMap(title) { model in
            model.ensureSampleSetup()
            prepare?(model)
            model.path = [.home]
            model.appMapTarget = nil
            Task { @MainActor in
                // Lets the tab shell appear before it is asked to switch.
                try? await Task.sleep(for: .milliseconds(350))
                model.appMapTarget = target
            }
        }
    }
}

struct AppMapScreen: View {
    @Environment(OnboardingModel.self) private var model

    private var groups: [MapGroup] {
        [
            MapGroup(
                id: "start", title: "First launch", icon: .box,
                summary: "Welcome, then add your medication step by step.",
                isFlow: true,
                nodes: [
                    node("Welcome", "Begin setup") { $0.jump(to: .welcome) },
                ] + Route.setupFlow.prefix(8).map(setupNode)
            ),
            MapGroup(
                id: "routine", title: "Your reason and routine", icon: .list,
                summary: "Why you take it, where you live, your day, and where the dose fits.",
                isFlow: true,
                nodes: Route.setupFlow.dropFirst(8).prefix(5).map(setupNode)
            ),
            MapGroup(
                id: "cap", title: "Your cap", icon: .bottle,
                summary: "Pair the cap, screw it on, learn how it opens, add a trusted contact.",
                isFlow: true,
                nodes: Route.setupFlow.dropFirst(13).map(setupNode)
            ),
            MapGroup(
                id: "space", title: "Scan your space", icon: .scan,
                summary: "Scan your rooms, see them in 3D, and pick the bottle's spot.",
                isFlow: true,
                nodes: [
                    node("Get ready to scan", "H1") { $0.jump(to: .scanReady) },
                    node("Hold it like this", "H2") { $0.jump(to: .scanHold) },
                    node("Scan complete", "H5") { $0.jump(to: .scanComplete) },
                    node("Your 3D space", "J") { $0.jump(to: .space) },
                    node("Recommended spot", "L1") { $0.jump(to: .spotReveal) },
                    node("Put it there now", "L3") { $0.jump(to: .placeBottle) },
                ]
            ),
            MapGroup(
                id: "today", title: "Today tab", icon: .today,
                summary: "Home: the dose in big figures and four tiles. Each tile leads somewhere.",
                isFlow: false,
                nodes: [
                    node("Home", "Status, week strip, four tiles") { $0.openInTabs(.home, title: "Home") },
                    node("Bottle tile → Control", "Find, Light, Sound and the device") {
                        $0.openInTabs(.control, title: "Control")
                    },
                    node("Bottle tile → Not taken yet", "Backup when the bottle missed it") {
                        $0.openInTabs(.notTaken, title: "Not taken yet") { $0.dose.setPhase(.missed, at: $0.ladderNow()) }
                    },
                    node("Bottle tile → Confirmation", "After the dose") {
                        $0.openInTabs(.confirmation, title: "Confirmation") { $0.dose.markTaken(at: $0.ladderNow()) }
                    },
                    node("Check-in tile → Check-in", "Mood, symptoms, notes") {
                        $0.openFromMap("Check-in") { model in
                            model.ensureSampleSetup()
                            model.path = [.home]
                            model.openCheckIn(source: "app_map")
                        }
                    },
                    node("Location tile → Find my bottle", "Where it is in your home") {
                        $0.openInTabs(.findBottle, title: "Find my bottle")
                    },
                    node("Your medication", "Name, pills left, refill") {
                        $0.openInTabs(.medicationDetails, title: "Your medication")
                    },
                ]
            ),
            MapGroup(
                id: "journal", title: "Journal tab", icon: .journal,
                summary: "Your week: mood bars, then each day's log. Opens the check-in first if today has none.",
                isFlow: false,
                nodes: [
                    node("Journal", "Week bars and logs") {
                        $0.openInTabs(.journal, title: "Journal") { $0.debugSeedMood(.twoWeeks) }
                    },
                    node("Day detail", "One day, swipe between days") { $0.jump(toPlanned: .dayDetail) },
                    node("Your first 6 weeks", "Summary for your prescriber") { $0.jump(toPlanned: .prescriberSummary) },
                ]
            ),
            MapGroup(
                id: "help", title: "Help (from Home)", icon: .help,
                summary: "Crisis lines and the people you trust. Test mode never really calls.",
                isFlow: false,
                nodes: [
                    node("Need help now?", "988, 741741, 911 (test mode)") { $0.openInTabs(.help, title: "Help") },
                ]
            ),
            MapGroup(
                id: "settings", title: "Settings (from Home)", icon: .user,
                summary: "Four rows: Profile, Alarm, Light, Your space.",
                isFlow: false,
                nodes: [
                    node("Settings", "The four rows") { $0.openInTabs(.settings(.profile), title: "Settings") { _ in } },
                    node("Profile", "Medication, about you, privacy, device") {
                        $0.openInTabs(.settings(.profile), title: "Profile")
                    },
                    node("Alarm", "Sound, reminders, check-ins") { $0.openInTabs(.settings(.alarm), title: "Alarm") },
                    node("Light", "Pattern and brightness") { $0.openInTabs(.settings(.light), title: "Light") },
                    node("Your space", "Spot, routine, rooms, rescan") { $0.openInTabs(.settings(.space), title: "Your space") },
                ]
            ),
        ]
    }

    @State private var scale: CGFloat = 0.6
    @State private var lastScale: CGFloat = 0.6
    @State private var offset: CGSize = CGSize(width: 16, height: 16)
    @State private var lastOffset: CGSize = CGSize(width: 16, height: 16)

    private static let columnWidth: CGFloat = 240

    var body: some View {
        let all = groups
        let setup = Array(all.prefix(4))
        let tabs = Array(all.dropFirst(4))

        GeometryReader { proxy in
            canvas(setup: setup, tabs: tabs)
                .fixedSize()
                .scaleEffect(scale, anchor: .topLeading)
                .offset(offset)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .contentShape(Rectangle())
                .gesture(
                    SimultaneousGesture(
                        MagnifyGesture()
                            .onChanged { value in scale = min(max(lastScale * value.magnification, 0.25), 2.5) }
                            .onEnded { _ in lastScale = scale },
                        DragGesture(minimumDistance: 6)
                            .onChanged { value in
                                offset = CGSize(width: lastOffset.width + value.translation.width,
                                                height: lastOffset.height + value.translation.height)
                            }
                            .onEnded { _ in lastOffset = offset }
                    )
                )
                .clipped()
        }
        .background(dotGrid)
        .overlay(alignment: .top) { hint }
        .overlay(alignment: .bottomTrailing) { zoomControls }
        .navigationTitle("App map")
        .navigationBarTitleDisplayMode(.inline)
        // Dragging the canvas shouldn't pull the controller closed.
        .interactiveDismissDisabled()
    }

    // MARK: Canvas

    /// Onboarding runs left to right along the top; the four tabs sit under it.
    private func canvas(setup: [MapGroup], tabs: [MapGroup]) -> some View {
        VStack(alignment: .leading, spacing: 72) {
            row(title: "Setup, in order", groups: setup, arrows: true)
            row(title: "After setup: Today, Journal, Help and Settings", groups: tabs, arrows: false)
        }
        .padding(48)
    }

    private func row(title: String, groups: [MapGroup], arrows: Bool) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            Text(title)
                .achooTypography(BrandType.hero)
                .foregroundStyle(DS.Colour.ink)
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    if index > 0 {
                        if arrows { flowArrow } else { Spacer().frame(width: 56) }
                    }
                    groupView(group)
                        .frame(width: Self.columnWidth, alignment: .topLeading)
                        .padding(BrandSpace.medium)
                        .background(BrandColor.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(BrandColor.cardBorder)
                        }
                }
            }
        }
    }

    /// The arrow from one stretch of setup to the next.
    private var flowArrow: some View {
        HStack(spacing: 0) {
            Rectangle().fill(BrandColor.accentSoft).frame(width: 36, height: 3)
            Image(systemName: "arrowtriangle.right.fill")
                .font(.system(size: 12))
                .foregroundStyle(BrandColor.accentSoft)
        }
        .frame(width: 56)
        .padding(.top, 40)
        .accessibilityHidden(true)
    }

    private var dotGrid: some View {
        Canvas { context, size in
            let step: CGFloat = 22
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(BrandColor.unvisited))
                    x += step
                }
                y += step
            }
        }
        .background(BrandColor.card)
        .ignoresSafeArea()
    }

    private var hint: some View {
        HStack(spacing: 6) {
            if let last = model.appMapLastOpened {
                Circle().fill(BrandColor.accent).frame(width: 8, height: 8)
                Text("You're on: \(last)").achooTypography(BrandType.medium)
            } else {
                Text("Pinch to zoom, drag to move, tap a screen to open it").achooTypography(BrandType.footnote)
            }
        }
        .padding(.horizontal, BrandSpace.small)
        .frame(height: 32)
        .background(BrandColor.card, in: Capsule())
        .overlay { Capsule().strokeBorder(BrandColor.cardBorder) }
        .padding(.top, BrandSpace.tight)
    }

    private var zoomControls: some View {
        VStack(spacing: 0) {
            zoomButton("plus", label: "Zoom in") { zoom(by: 1.3) }
            Rectangle().fill(BrandColor.cardBorder).frame(width: 28, height: 1)
            zoomButton("minus", label: "Zoom out") { zoom(by: 1 / 1.3) }
            Rectangle().fill(BrandColor.cardBorder).frame(width: 28, height: 1)
            zoomButton("arrow.up.left.and.arrow.down.right", label: "Show all") {
                withAnimation(DS.Motion.springStandard) {
                    scale = 0.35; lastScale = 0.35
                    offset = CGSize(width: 16, height: 16); lastOffset = offset
                }
            }
        }
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(BrandColor.cardBorder) }
        .padding(BrandSpace.page)
    }

    private func zoomButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(DS.Colour.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func zoom(by factor: CGFloat) {
        withAnimation(DS.Motion.springStandard) {
            scale = min(max(scale * factor, 0.25), 2.5)
            lastScale = scale
        }
    }

    // MARK: Drawing

    private func groupView(_ group: MapGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: BrandSpace.small) {
                group.icon.view(size: 20)
                    .foregroundStyle(BrandColor.accentDeep)
                    .frame(width: 40, height: 40)
                    .background(BrandColor.accentWash, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.title).achooTypography(BrandType.section)
                    Text(group.summary).captionStyle().fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, BrandSpace.small)

            ForEach(Array(group.nodes.enumerated()), id: \.element.id) { index, node in
                if group.isFlow {
                    if index > 0 { connector }
                    nodeCard(node, isRoot: false)
                } else if index == 0 {
                    nodeCard(node, isRoot: true)
                } else {
                    HStack(alignment: .center, spacing: 0) {
                        branchLine(isLast: index == group.nodes.count - 1)
                        nodeCard(node, isRoot: false)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func nodeCard(_ node: MapNode, isRoot: Bool) -> some View {
        let isHere = model.appMapLastOpened == node.title
            || model.appMapLastOpened.map { node.title.hasSuffix("→ \($0)") } == true
        return Button { node.open(model) } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(node.title)
                        .achooTypography(isRoot ? BrandType.fieldValue : BrandType.medium)
                        .foregroundStyle(isRoot ? BrandColor.onBrand : DS.Colour.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(node.note)
                        .achooTypography(BrandType.footnote)
                        .foregroundStyle(isRoot ? BrandColor.onBrandSecondary : DS.Colour.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isHere {
                    Text("Here")
                        .achooTypography(BrandType.badge)
                        .foregroundStyle(BrandColor.accentDeep)
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background(BrandColor.accentWash, in: Capsule())
                }
                HL.arrowRight.view(size: 16)
                    .foregroundStyle(isRoot ? BrandColor.onBrand : BrandColor.accent)
            }
            .padding(.horizontal, BrandSpace.medium)
            .padding(.vertical, BrandSpace.small)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(isRoot ? BrandColor.accent : BrandColor.card,
                        in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous)
                    .strokeBorder(isHere ? BrandColor.accent : isRoot ? Color.clear : BrandColor.cardBorder,
                                  lineWidth: isHere ? 2 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityHint("Opens this screen")
    }

    /// The down arrow between two steps of a flow.
    private var connector: some View {
        VStack(spacing: 0) {
            Rectangle().fill(BrandColor.accentSoft).frame(width: 2, height: 10)
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(BrandColor.accentSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
        .accessibilityHidden(true)
    }

    /// The elbow from a branch's root to one of its screens.
    private func branchLine(isLast: Bool) -> some View {
        GeometryReader { proxy in
            Path { path in
                let x: CGFloat = 12
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: isLast ? proxy.size.height / 2 : proxy.size.height))
                path.move(to: CGPoint(x: x, y: proxy.size.height / 2))
                path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height / 2))
            }
            .stroke(BrandColor.accentSoft, lineWidth: 2)
        }
        .frame(width: 28)
        .padding(.vertical, -4)
        .accessibilityHidden(true)
    }

    // MARK: Building nodes

    private func node(_ title: String, _ note: String, open: @escaping (OnboardingModel) -> Void) -> MapNode {
        MapNode(id: title, title: title, note: note) { model in
            model.openFromMap(title) { open($0) }
        }
    }

    private func setupNode(_ route: Route) -> MapNode {
        let title = route.catalogued?.title ?? route.rawValue
        return node(title, route.catalogued?.code ?? "") { $0.jump(toPlanned: route) }
    }
}
