import SwiftUI

/// The whole window in lab mode: the last screen the lab sent, drawn with the
/// real components. A pop-up frame (SheetLayout) is shown the way the app
/// shows it: as a fitted sheet over a dimmed page.
struct LabCanvas: View {
    @State private var link = LabLink.shared

    var body: some View {
        Group {
            if let screen = link.screen {
                LabScreenView(screen: screen)
                    .id(screen.id)
            } else {
                VStack(spacing: BrandSpace.small) {
                    ThinSpinner()
                    Text(link.isConnected ? "Waiting for a sketch" : "Looking for the lab on port \(LabLink.port)")
                        .achooTypography(BrandType.body)
                        .foregroundStyle(BrandColor.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(BrandColor.paper)
            }
        }
        .task { link.start(port: LabLink.port) }
    }
}

private struct LabScreenView: View {
    let screen: LabScreen

    var body: some View {
        content
            .task {
                // Let fonts, sheets and first animations settle, then tell
                // the lab the screen is ready for its screenshot.
                // A pop-up slides up, then resizes to fit: give it longer.
                let isSheet = screen.frame.component == "SheetLayout"
                try? await Task.sleep(for: .milliseconds(isSheet ? 1600 : 900))
                LabLink.shared.drawn(id: screen.id)
            }
    }

    @ViewBuilder private var content: some View {
        if screen.frame.component == "SheetLayout" {
            BrandColor.paper
                .ignoresSafeArea()
                .sheet(isPresented: .constant(true)) {
                    LabNodeView(node: screen.frame)
                        .fittedSheet()
                        .interactiveDismissDisabled()
                }
        } else {
            LabNodeView(node: screen.frame)
        }
    }
}

/// One node, drawn by the generated factory (LabFactory.generated.swift).
struct LabNodeView: View {
    let node: LabNode

    var body: some View { LabFactory.view(for: node) }
}

/// The parts in one slot, one after another. The parent component decides
/// the layout, exactly as it does for the real screens.
struct LabSlot: View {
    let nodes: [LabNode]

    init(_ nodes: [LabNode]) { self.nodes = nodes }

    var body: some View {
        ForEach(nodes) { LabNodeView(node: $0) }
    }
}

/// A frame's content: the parts one under another with SmartCap's gap
/// between sections, the way the screens stack their own content.
struct LabStack: View {
    let nodes: [LabNode]
    var top: CGFloat = 0

    init(_ nodes: [LabNode], top: CGFloat = 0) {
        self.nodes = nodes
        self.top = top
    }

    var body: some View {
        if !nodes.isEmpty {
            VStack(alignment: .leading, spacing: BrandSpace.medium) { LabSlot(nodes) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, top)
        }
    }
}

/// A whole-page frame, laid out the way the app lays that kind of screen out.
/// Tab screens (Settings, Home, Journal) have a big left-aligned title and the
/// tab bar; setup steps have the back circle and progress line in the bar
/// above a centred title.
struct LabScreenFrame: View {
    let node: LabNode

    private var title: String { node.text("title") ?? "Title" }

    var body: some View {
        if ["settings", "home", "journal"].contains(node.props["_screen_type"] ?? "") {
            tabPage
        } else {
            step
        }
    }

    private var step: some View {
        VStack(spacing: 0) {
            let top = node.slot("top")
            if !top.isEmpty {
                HStack(spacing: BrandSpace.tight) { LabSlot(top) }
                    .padding(.leading, BrandSpace.small)
                    .padding(.trailing, BrandSpace.page)
                    .frame(height: BrandSize.touch)
            }
            Screen(title: title, message: node.text("message")) {
                LabStack(node.slot("content"))
            } footer: {
                LabSlot(node.slot("footer"))
            }
        }
    }

    private var tabPage: some View {
        let parts = node.slot("top") + node.slot("content")
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .achooTypography(BrandType.hero)
                    .foregroundStyle(DS.Colour.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.medium)
                ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                    let afterLabel = index > 0 && parts[index - 1].component == "GroupLabel"
                    LabNodeView(node: part)
                        .padding(.top, afterLabel ? BrandSpace.small : BrandSpace.page)
                }
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.bottom, BrandSpace.page)
        }
        .background(BrandColor.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) { LabSlot(node.slot("footer")) }
    }
}

/// Parts the sketch put side by side. Not a SmartCap component: only how the
/// lab keeps a drawn row together.
struct LabRow: View {
    let node: LabNode

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            LabSlot(node.slot("content"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A lone element (no screen around it) on a plain page, centred, with the
/// app's page margin. It tells the lab where it sits so the shot can be cropped.
struct LabElement: View {
    let node: LabNode

    var body: some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            LabSlot(node.slot("content"))
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            LabLink.shared.elementBounds = $0
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrandColor.paper)
    }
}

/// A part the factory can't draw: a dashed box with its name, so a gap in the
/// render is never silent.
struct LabMissing: View {
    let name: String

    var body: some View {
        Text(name)
            .achooTypography(BrandType.metadata)
            .foregroundStyle(BrandColor.muted)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay(RoundedRectangle(cornerRadius: BrandRadius.tile).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4])))
    }
}
