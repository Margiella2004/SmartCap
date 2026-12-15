import AchooDesignSystem
import SwiftUI

// Prototype only: a map of the whole app, opened from the state controller.
// Every box is a screen; tap one and the app goes there, with sample data
// filled in so the screen makes sense. Reopen the controller to come back.

/// A screen inside the tab shell that the map can open.
enum AppMapTarget: Equatable {
    case home, journal
    /// The Settings tab, or one of its pages.
    case settings(SettingsHomeScreen.Page?)
    case findBottle, confirmation, medicationDetails
    /// From the week strip and the Supply tile's menu.
    case moodCalendar, refillSettings
    /// From the shake card: the Supply screen, or straight to ordering.
    case supply, refillReview

    var tab: MainTab {
        switch self {
        case .journal: .journal
        case .settings: .settings
        default: .today
        }
    }
}

/// One box on the map.
private struct MapNode: Identifiable {
    let id: String
    let title: String
    let note: String
    /// Where the screen lives in code, for edit requests: a Route case or an
    /// AppMapTarget (RootView's RouteView and HomeScreen map these to views).
    let code: String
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
    /// Closes any sheet left open, so the next screen's picture is clean.
    fileprivate func openPharmacyConnect(done: Bool) {
        jump(toPlanned: .pharmacyResults)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            pharmacyConnectStartsDone = done
            connectingPharmacy = FakePharmacies.all.first { $0.connects }
        }
    }

    fileprivate func closeSheetsForMap() {
        checkInRequest = nil
        refillSheet = nil
        contactSheet = nil
        isContactSetupPresented = false
        connectingPharmacy = nil
        pharmacyConnectStartsDone = false
        isRefillSetupPresented = false
        isRoutineEditorPresented = false
        isAnchorQuestionPresented = false
        supplyPeekToken = nil
    }

    /// Opens a screen from the app map: closes the controller, sets up the
    /// sample person, and lands on the screen with the state it needs.
    fileprivate func openFromMap(_ title: String, _ body: (OnboardingModel) -> Void) {
        appMapLastOpened = title
        isDebugMenuPresented = false
        // A fresh tab shell: a page pushed from Home or Settings would
        // otherwise stay underneath the next screen.
        appMapTarget = nil
        appMapResetCount += 1
        body(self)
    }

    /// Home with a sheet over it.
    fileprivate func openOverHome(_ title: String, _ show: @escaping (OnboardingModel) -> Void) {
        openFromMap(title) { model in
            model.ensureSampleSetup()
            model.freshHome(then: show)
        }
    }

    /// Empties the navigation stack, then opens Home again. A page pushed from
    /// Home lives in the stack, not in Home, so only this clears it.
    fileprivate func freshHome(then next: @escaping (OnboardingModel) -> Void) {
        path = []
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            path = [.home]
            // Lets the tab shell appear before it is asked to switch.
            try? await Task.sleep(for: .milliseconds(450))
            next(self)
        }
    }

    fileprivate func openInTabs(_ target: AppMapTarget, title: String, prepare: ((OnboardingModel) -> Void)? = nil) {
        openFromMap(title) { model in
            model.ensureSampleSetup()
            prepare?(model)
            model.freshHome { $0.appMapTarget = target }
        }
    }
}

extension OnboardingModel {
    /// Opens every box on the app map in turn and photographs it, then comes
    /// back to the map. About two seconds a screen. Run by the map's camera
    /// button, or by itself with `-captureMap YES` (see scripts/capture-app-map.sh).
    func captureAppMap() async {
        guard !isCapturingScreens else { return }
        let nodes = AppMapScreen().groups.flatMap(\.nodes)
        isCapturingScreens = true
        MapShots.clearDone()
        for node in nodes {
            closeSheetsForMap()
            try? await Task.sleep(for: .milliseconds(400))
            node.open(self)
            try? await Task.sleep(for: MapShots.settle)
            MapShots.capture(node.id)
        }
        closeSheetsForMap()
        isCapturingScreens = false
        appMapLastOpened = nil
        MapShots.markDone(count: nodes.count)
        showsAppMapOnOpen = true
        isDebugMenuPresented = true
    }
}

struct AppMapScreen: View {
    @Environment(OnboardingModel.self) private var model

    fileprivate var groups: [MapGroup] {
        [
            MapGroup(
                id: "start", title: "Your medication", icon: .pill,
                summary: "Welcome, then scan or type the medication and check it.",
                isFlow: true,
                nodes: [
                    node("Welcome", "Begin setup", code: "Route.welcome") { $0.jump(to: .welcome) },
                ] + [Route.scanIntro, .labelScan, .scanCheck, .addMedication, .medicationType, .medicationStrength, .medicationReview].map(setupNode)
            ),
            MapGroup(
                id: "refills", title: "Refills and routine", icon: .list,
                summary: "How refills arrive, the pharmacy, and the routine the dose fits into.",
                isFlow: true,
                nodes: [Route.refillIntro, .refillMethod, .pharmacyResults].map(setupNode) + [
                    node("Walgreens → Authorize", "Connect your account", code: "PharmacyConnectFlow (ask)") {
                        $0.openPharmacyConnect(done: false)
                    },
                    node("Walgreens is connected", "What you get, next up", code: "PharmacyConnectFlow (connected)") {
                        $0.openPharmacyConnect(done: true)
                    },
                ] + [Route.contactIntro, .routineIntro, .routineList, .roomSpot].map(setupNode)
            ),
            MapGroup(
                id: "cap", title: "Your cap", icon: .bottle,
                summary: "Add the cap, screw it on, and learn how it opens. \"Go to Home\" ends setup.",
                isFlow: true,
                nodes: [Route.addCap, .screwOn, .capTutorial].map(setupNode)
            ),
            MapGroup(
                id: "today", title: "Today tab", icon: .today,
                summary: "Home: the status, the week strip and four tiles. Each tile leads somewhere.",
                isFlow: false,
                nodes: [
                    node("Home", "Status, week strip, four tiles", code: "AppMapTarget.home (HomeScreen)") {
                        $0.openInTabs(.home, title: "Home")
                    },
                    node("Week strip → Mood calendar", "Every day's mood and dose", code: "AppMapTarget.moodCalendar (MoodCalendarScreen)") {
                        $0.openInTabs(.moodCalendar, title: "Mood calendar") { $0.debugSeedMood(.twoWeeks) }
                    },
                    node("Bottle tile → Confirmation", "After the dose", code: "AppMapTarget.confirmation") {
                        $0.openInTabs(.confirmation, title: "Confirmation") { $0.dose.markTaken(at: $0.ladderNow()) }
                    },
                    node("Location tile → Find my bottle", "Where it is in your home", code: "AppMapTarget.findBottle") {
                        $0.openInTabs(.findBottle, title: "Find my bottle")
                    },
                    node("Supply tile → Supply", "Pills left and the refill tracker", code: "AppMapTarget.supply (SupplyScreen)") {
                        $0.openInTabs(.supply, title: "Supply")
                    },
                    node("Order a refill", "Review before it's sent", code: "AppMapTarget.refillReview (RefillReviewScreen)") {
                        $0.openInTabs(.refillReview, title: "Order a refill")
                    },
                    node("Refill settings", "From the Supply tile's menu", code: "AppMapTarget.refillSettings (RefillSettingsScreen)") {
                        $0.openInTabs(.refillSettings, title: "Refill settings")
                    },
                    node("Recount pills", "Your medication", code: "AppMapTarget.medicationDetails") {
                        $0.openInTabs(.medicationDetails, title: "Your medication")
                    },
                    node("Check-in tile → Check-in", "Mood, symptoms, notes", code: "Check-in sheet (CheckInScreen)") {
                        $0.openOverHome("Check-in") { $0.openCheckIn(source: "app_map") }
                    },
                ]
            ),
            MapGroup(
                id: "refillSheets", title: "Refill sheets", icon: .box,
                summary: "Slide up over Home as an order moves along.",
                isFlow: false,
                nodes: RefillSheet.allCases.map { sheet in
                    node(sheet.debugLabel, "Over Home", code: "RefillSheet.\(sheet.rawValue)") {
                        $0.openOverHome(sheet.debugLabel) { $0.refillSheet = sheet }
                    }
                } + [
                    node("Set up refills", "From the refill banner", code: "RefillSetupFlow") {
                        $0.openOverHome("Set up refills") { $0.isRefillSetupPresented = true }
                    },
                ]
            ),
            MapGroup(
                id: "contact", title: "Missed doses", icon: .message,
                summary: "The missed-dose sheets, then choosing a trusted contact.",
                isFlow: false,
                nodes: ContactSheet.allCases.map { sheet in
                    node(sheet.debugLabel, "Over Home", code: "ContactSheet.\(sheet.rawValue)") {
                        $0.openOverHome(sheet.debugLabel) { $0.contactSheet = sheet }
                    }
                } + [
                    node("Choose a trusted contact", "How it works", code: "ContactSetupFlow") {
                        $0.openOverHome("Trusted contact") { $0.isContactSetupPresented = true }
                    },
                ]
            ),
            MapGroup(
                id: "journal", title: "Journal tab", icon: .journal,
                summary: "Your week: mood bars, the week picker, then each day's log.",
                isFlow: false,
                nodes: [
                    node("Journal", "Week bars and logs", code: "AppMapTarget.journal (JournalScreen)") {
                        $0.openInTabs(.journal, title: "Journal") { $0.debugSeedMood(.twoWeeks) }
                    },
                ]
            ),
            MapGroup(
                id: "settings", title: "Settings tab", icon: .user,
                summary: "Profile, trusted contact, refills, the bottle's sound, light and room, and the history export.",
                isFlow: false,
                nodes: [
                    node("Settings", "The tab", code: "AppMapTarget.settings(nil) (SettingsHomeScreen)") {
                        $0.openInTabs(.settings(nil), title: "Settings")
                    },
                ] + settingsPages.map { page in
                    node(page.title, page.mapNote, code: "SettingsHomeScreen.Page.\(page)") {
                        $0.openInTabs(.settings(page), title: page.title)
                    }
                }
            ),
        ]
    }

    /// Each screen's picture, by box.
    @State private var shots: [String: UIImage] = [:]
    @State private var showsShots = true

    // Edit mode: pick screens and say what should change.
    @State private var isEditing = false
    @State private var picked: [String] = []
    @State private var request = ""
    @State private var sentNote: String?
    @FocusState private var requestFocused: Bool

    @State private var scale: CGFloat = 0.6
    @State private var lastScale: CGFloat = 0.6
    @State private var offset: CGSize = CGSize(width: 16, height: 16)
    @State private var lastOffset: CGSize = CGSize(width: 16, height: 16)

    private static let columnWidth: CGFloat = 240

    var body: some View {
        let all = groups
        // Setup's stretches are the flows; the tabs are the rest.
        let setup = all.filter(\.isFlow)
        let tabs = all.filter { !$0.isFlow && $0.id != "cut" }
        let cut = all.filter { $0.id == "cut" }

        GeometryReader { proxy in
            canvas(setup: setup, tabs: tabs, cut: cut)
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
        .overlay(alignment: .bottomTrailing) {
            // Out of the way while typing a request.
            if !requestFocused {
                zoomControls.padding(.bottom, isEditing ? 210 : 0)
            }
        }
        .overlay(alignment: .bottom) {
            if isEditing { editPanel.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .overlay(alignment: .bottom) {
            if let sentNote {
                Text(sentNote)
                    .achooTypography(BrandType.medium)
                    .foregroundStyle(BrandColor.onBrand)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, BrandSpace.medium)
                    .padding(.vertical, BrandSpace.small)
                    .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(BrandSpace.page)
                    .transition(.opacity)
            }
        }
        .navigationTitle("App map")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadShots() }
        // Dragging the canvas shouldn't pull the controller closed.
        .interactiveDismissDisabled()
    }

    // MARK: Canvas

    /// Onboarding runs left to right along the top, the skipped onboarding screens under it, then the tabs.
    private func canvas(setup: [MapGroup], tabs: [MapGroup], cut: [MapGroup]) -> some View {
        VStack(alignment: .leading, spacing: 72) {
            row(title: "Setup, in order", groups: setup, arrows: true)
            row(title: "Onboarding screens setup skips for now", groups: cut, arrows: false)
            row(title: "After setup: Today, its sheets, Journal and Settings", groups: tabs, arrows: false)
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
                // Setup's last step hands over to Home, in the row below.
                if arrows {
                    flowArrow
                    endOfSetup
                }
            }
        }
    }

    /// Where setup comes out: Home.
    private var endOfSetup: some View {
        HStack(spacing: 8) {
            HL.today.view(size: 18).foregroundStyle(BrandColor.accent)
            Text("Then Home")
                .achooTypography(BrandType.section)
                .foregroundStyle(DS.Colour.ink)
        }
        .padding(.horizontal, BrandSpace.medium)
        .frame(height: 56)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BrandColor.cardBorder) }
        .padding(.top, 14)
        .accessibilityLabel("Setup ends on Home")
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
            if isEditing {
                Circle().fill(BrandColor.accent).frame(width: 8, height: 8)
                Text(picked.isEmpty ? "Edit: tap the screens to change" : "Edit: \(picked.count) picked")
                    .achooTypography(BrandType.medium)
            } else if let last = model.appMapLastOpened {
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
            Button {
                withAnimation(DS.Motion.springStandard) {
                    isEditing.toggle()
                    if !isEditing { picked = []; requestFocused = false }
                }
            } label: {
                Image(systemName: isEditing ? "pencil.circle.fill" : "pencil")
                    .font(.system(size: isEditing ? 22 : 16, weight: .medium))
                    .foregroundStyle(isEditing ? BrandColor.accent : DS.Colour.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isEditing ? "Stop editing" : "Edit screens")
            Rectangle().fill(BrandColor.cardBorder).frame(width: 28, height: 1)
            zoomButton("plus", label: "Zoom in") { zoom(by: 1.3) }
            Rectangle().fill(BrandColor.cardBorder).frame(width: 28, height: 1)
            zoomButton("minus", label: "Zoom out") { zoom(by: 1 / 1.3) }
            Rectangle().fill(BrandColor.cardBorder).frame(width: 28, height: 1)
            zoomButton(showsShots ? "photo.fill" : "photo", label: showsShots ? "Hide screens" : "Show screens") {
                withAnimation(DS.Motion.springStandard) { showsShots.toggle() }
            }
            Rectangle().fill(BrandColor.cardBorder).frame(width: 28, height: 1)
            zoomButton("camera", label: "Capture every screen") { captureAll() }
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

    // MARK: Edit requests

    private var allNodes: [(group: MapGroup, node: MapNode)] {
        groups.flatMap { group in group.nodes.map { (group, $0) } }
    }

    private var editPanel: some View {
        let titles = picked.compactMap { id in allNodes.first { $0.node.id == id }?.node.title }
        let canSend = !picked.isEmpty && !request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: BrandSpace.small) {
            Text(titles.isEmpty ? "Pick one or more screens on the map." : titles.joined(separator: ", "))
                .achooTypography(BrandType.medium)
                .foregroundStyle(titles.isEmpty ? DS.Colour.inkSecondary : DS.Colour.ink)
                .lineLimit(2)
            TextField("What should change?", text: $request, axis: .vertical)
                .achooTypography(BrandType.body)
                .lineLimit(2...5)
                .focused($requestFocused)
                .padding(BrandSpace.small)
                .background(BrandColor.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            HStack {
                Button("Cancel") {
                    withAnimation(DS.Motion.springStandard) {
                        isEditing = false; picked = []; requestFocused = false
                    }
                }
                .achooTypography(BrandType.action)
                .foregroundStyle(DS.Colour.inkSecondary)
                Spacer()
                Button { send() } label: {
                    Text("Send to Claude")
                        .achooTypography(BrandType.action)
                        .foregroundStyle(BrandColor.onBrand)
                        .padding(.horizontal, BrandSpace.medium)
                        .frame(height: 40)
                        .background(BrandColor.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .opacity(canSend ? 1 : 0.4)
            }
        }
        .padding(BrandSpace.medium)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(BrandColor.cardBorder) }
        .shadow(color: .black.opacity(0.08), radius: 16, y: 4)
        .padding(.horizontal, BrandSpace.page)
        .padding(.bottom, BrandSpace.tight)
    }

    private func togglePick(_ id: String) {
        Haptics.play(.select)
        if let index = picked.firstIndex(of: id) { picked.remove(at: index) } else { picked.append(id) }
    }

    /// Saves the request for Claude and copies it to the clipboard.
    private func send() {
        let screens = picked.compactMap { id -> MapRequestScreen? in
            guard let entry = allNodes.first(where: { $0.node.id == id }) else { return nil }
            let picture = MapShots.load(id) == nil ? nil : MapShots.url(for: id).path()
            return MapRequestScreen(title: entry.node.title, note: entry.node.note,
                                    group: entry.group.title, code: entry.node.code, picture: picture)
        }
        MapRequests.send(request, screens: screens)
        withAnimation(DS.Motion.springStandard) {
            isEditing = false
            picked = []
            request = ""
            requestFocused = false
            sentNote = "Sent. Tell Claude \"check the map request\", or paste it in the chat."
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            withAnimation { sentNote = nil }
        }
    }

    // MARK: Screen pictures

    private func loadShots() {
        var loaded: [String: UIImage] = [:]
        for node in groups.flatMap(\.nodes) {
            loaded[node.id] = MapShots.load(node.id)
        }
        shots = loaded
    }

    private func captureAll() {
        let model = model
        Task { @MainActor in await model.captureAppMap() }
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
        let isPicked = picked.contains(node.id)
        return Button {
            if isEditing { togglePick(node.id); return }
            node.open(model)
            // Refresh this box's picture once the screen has settled.
            let model = model
            model.isCapturingScreens = true
            Task { @MainActor in
                try? await Task.sleep(for: MapShots.settle)
                MapShots.capture(node.id)
                model.isCapturingScreens = false
            }
        } label: {
            VStack(spacing: BrandSpace.small) {
                if showsShots {
                    MapShotFrame(image: shots[node.id], width: 160)
                        .overlay {
                            RoundedRectangle(cornerRadius: 160 * 0.09, style: .continuous)
                                .strokeBorder(BrandColor.accent, lineWidth: isPicked ? 4 : 2)
                                .opacity(isHere || isPicked ? 1 : 0)
                        }
                        .overlay(alignment: .topTrailing) {
                            if isEditing { pickMark(isPicked).padding(8) }
                        }
                }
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
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityHint(isEditing ? (isPicked ? "Picked. Tap to unpick" : "Tap to pick for editing") : "Opens this screen")
    }

    /// The tick in the corner of a screen while editing.
    private func pickMark(_ isPicked: Bool) -> some View {
        Circle()
            .fill(isPicked ? BrandColor.accent : BrandColor.card)
            .frame(width: 28, height: 28)
            .overlay {
                if isPicked {
                    HL.check.view(size: 16).foregroundStyle(BrandColor.onBrand)
                } else {
                    Circle().strokeBorder(BrandColor.cardBorder, lineWidth: 1.5)
                }
            }
            .shadow(color: .black.opacity(0.12), radius: 4, y: 1)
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

    private func node(_ title: String, _ note: String, code: String, open: @escaping (OnboardingModel) -> Void) -> MapNode {
        MapNode(id: title, title: title, note: note, code: code) { model in
            model.openFromMap(title) { open($0) }
        }
    }

    private func setupNode(_ route: Route) -> MapNode {
        let title = route.catalogued?.title ?? Self.uncatalogued[route] ?? route.rawValue
        return node(title, route.catalogued?.code ?? "", code: "Route.\(route.rawValue)") { $0.jump(toPlanned: route) }
    }

    private var settingsPages: [SettingsHomeScreen.Page] { [.profile, .refills, .sound, .light, .export] }

    /// Titles for setup screens that aren't in the planned-screen catalogue.
    private static let uncatalogued: [Route: String] = [
        .scanIntro: "Scan your pill bottle",
        .labelScan: "Scan label",
        .addMedication: "Type it in",
        .refillMethod: "How do you get refills?",
        .pharmacyResults: "Pharmacies near you",
        .scanCheck: "Check your label",
        .refillIntro: "Never run out",
        .contactIntro: "Someone to check in",
        .routineIntro: "Fit it into your day",
        .roomSpot: "Keep it on the nightstand",
    ]
}

private extension SettingsHomeScreen.Page {
    var mapNote: String {
        switch self {
        case .light: "Colour and pattern"
        case .refills: "How refills arrive"
        case .export: "Medication history PDF"
        default: "Not designed yet"
        }
    }
}
