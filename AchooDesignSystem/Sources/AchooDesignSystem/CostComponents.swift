import Foundation
import SwiftUI

public enum AchooServiceKind: Sendable {
    case consultation, lab, followUp, prescription

    var icon: AchooIcon {
        switch self {
        case .consultation: .consultation
        case .lab: .lab
        case .followUp: .followUp
        case .prescription: .prescription
        }
    }

    var tint: Color {
        switch self {
        case .consultation: C.consultationSurface
        case .lab: C.labSurface
        case .followUp: C.followUpSurface
        case .prescription: C.prescriptionSurface
        }
    }

    var colors: [Color] {
        switch self {
        case .consultation: [C.chartLime, C.chartGreen]
        case .lab: [C.chartPeach, C.chartOrange]
        case .followUp: [C.followUpSurface, C.chartBlue]
        case .prescription: [C.prescriptionSurface, C.lavender]
        }
    }
}

public struct AchooServiceCost: Identifiable, Sendable {
    public let id: String
    public var name: String
    public var kind: AchooServiceKind
    public var amount: Decimal

    public init(id: String, name: String, kind: AchooServiceKind, amount: Decimal) {
        self.id = id
        self.name = name
        self.kind = kind
        self.amount = amount
    }
}

struct AchooEstimate {
    let services: [AchooServiceCost]
    var total: Decimal { services.reduce(0) { $0 + max(0, $1.amount) } }

    func share(_ service: AchooServiceCost) -> Double {
        guard total > 0 else { return 0 }
        return NSDecimalNumber(decimal: max(0, service.amount) / total).doubleValue
    }

    struct Arc: Identifiable {
        let service: AchooServiceCost
        let start: Double
        let end: Double
        var id: String { service.id }
    }

    var arcs: [Arc] {
        var start: Double = 0
        return services.compactMap { service in
            let fraction = share(service)
            guard fraction > 0 else { return nil }
            defer { start += fraction }
            return Arc(service: service, start: start, end: min(1, start + fraction))
        }
    }
}

func money(_ value: Decimal, currencyCode: String) -> String {
    value.formatted(.currency(code: currencyCode).precision(.fractionLength(0...2)))
}

public struct AchooEstimateRing: View {
    private let estimate: AchooEstimate
    private let currencyCode: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reveal: Double = 0

    public init(services: [AchooServiceCost], currencyCode: String = "USD") {
        estimate = AchooEstimate(services: services)
        self.currencyCode = currencyCode
    }

    public var body: some View {
        let total = money(estimate.total, currencyCode: currencyCode)
        ZStack {
            GeometryReader { geometry in
                let diameter = min(geometry.size.width, geometry.size.height)
                let stroke = diameter * 0.08125
                let inset = diameter * 0.0719
                let radius = (diameter - 2 * inset - stroke) / 2
                let primaryCenter = estimate.arcs.max {
                    ($0.end - $0.start) < ($1.end - $1.start)
                }.map { ($0.start + $0.end) / 2 } ?? 0
                Circle().strokeBorder(C.track, lineWidth: stroke).padding(inset)
                ForEach(estimate.arcs) { arc in
                    let multiple = estimate.arcs.count > 1
                    let gap = multiple ? min(0.017, (arc.end - arc.start) / 4) : 0
                    let start = arc.start + gap
                    let end = max(start, min(reveal, arc.end - gap))
                    let angle = ((arc.start + arc.end) / 2 - primaryCenter) * .pi * 2 - .pi / 2
                    Circle().trim(from: start, to: end)
                        .stroke(LinearGradient(colors: arc.service.kind.colors, startPoint: .leading, endPoint: .trailing),
                                style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                        .rotationEffect(.degrees(-90 - primaryCenter * 360))
                        .padding(inset + stroke / 2)
                    if (arc.end - arc.start) >= 0.07 {
                        arc.service.kind.icon.view(size: diameter * 0.085)
                            .padding(diameter * 0.045)
                            .background(arc.service.kind.tint, in: Circle())
                            .overlay { Circle().strokeBorder(arc.service.kind.colors[1]) }
                            .position(x: diameter / 2 + radius * cos(angle), y: diameter / 2 + radius * sin(angle))
                            .opacity(reveal >= arc.end ? 1 : 0)
                    }
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
            VStack(spacing: S.tight) {
                AchooText("You may pay", T.footnote, color: C.supporting)
                AchooText("~" + total, T.money)
                AchooText("Estimated total", T.progress, color: C.supporting)
            }
            .padding(.horizontal, S.page)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: D.estimateRing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estimated total")
        .accessibilityValue(total)
        .task(id: estimate.arcs.map { "\($0.id):\($0.end)" }.joined(separator: ",")) {
            reveal = reduceMotion ? 1 : 0
            guard !reduceMotion else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.65)) { reveal = 1 }
        }
    }
}

public struct AchooEstimateCard<Selector: View>: View {
    private let services: [AchooServiceCost]
    private let currencyCode: String
    private let selector: Selector

    public init(services: [AchooServiceCost], currencyCode: String = "USD", @ViewBuilder selector: () -> Selector) {
        self.services = services
        self.currencyCode = currencyCode
        self.selector = selector()
    }

    public var body: some View {
        VStack(alignment: .trailing, spacing: S.segment) {
            selector
            AchooEstimateRing(services: services, currencyCode: currencyCode)
                .frame(maxWidth: .infinity)
                .padding(.top, Selector.self == EmptyView.self ? 31 : 0)
        }
        .padding(S.small)
        .frame(minHeight: D.estimateHeight, alignment: .topTrailing)
        .frame(maxWidth: D.estimateCard, alignment: .topTrailing)
        .background(C.card, in: RoundedRectangle(cornerRadius: R.card))
    }
}

public extension AchooEstimateCard where Selector == EmptyView {
    init(services: [AchooServiceCost], currencyCode: String = "USD") {
        self.init(services: services, currencyCode: currencyCode) { EmptyView() }
    }
}

public struct AchooCostBreakdown: View {
    @Binding private var included: Set<String>
    private let services: [AchooServiceCost]
    private let currencyCode: String
    private let onDetails: (AchooServiceCost) -> Void
    @State private var editing = false

    public init(services: [AchooServiceCost], included: Binding<Set<String>>,
                currencyCode: String = "USD", onDetails: @escaping (AchooServiceCost) -> Void) {
        self.services = services
        _included = included
        self.currencyCode = currencyCode
        self.onDetails = onDetails
    }

    public var body: some View {
        let chosen = services.filter { included.contains($0.id) }
        let available = services.filter { !included.contains($0.id) }
        let estimate = AchooEstimate(services: chosen)
        VStack(alignment: .leading, spacing: S.section) {
            VStack(alignment: .leading, spacing: S.small) {
                HStack {
                    AchooText("Breakdown", T.sectionRelaxed).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if !chosen.isEmpty { utility(editing ? "Done" : "Edit") { editing.toggle() } }
                }
                AchooCard(inset: S.providerInset) {
                    if chosen.isEmpty {
                        AchooText("No costs added", T.section)
                            .frame(maxWidth: .infinity, minHeight: 75)
                    } else {
                        VStack(spacing: S.small) {
                            ForEach(chosen) { service in
                                if service.id != chosen.first?.id { divider }
                                includedRow(service, share: estimate.share(service))
                            }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: S.small) {
                AchooText(available.isEmpty ? "No additional costs remaining" : "Additional costs", T.financeHeading)
                    .accessibilityAddTraits(.isHeader)
                if !available.isEmpty {
                    AchooCard(inset: S.providerInset) {
                        VStack(spacing: S.tight) {
                            ForEach(available) { service in
                                if service.id != available.first?.id { divider }
                                HStack(spacing: S.tight) {
                                    serviceTitle(service, detail: "Speculative cost ~" + cost(service))
                                    Spacer(minLength: S.micro)
                                    utility("+ Add") { included.insert(service.id) }
                                        .accessibilityLabel("Add " + service.name)
                                }
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: chosen.isEmpty) { _, empty in if empty { editing = false } }
    }

    private var divider: some View {
        Rectangle().fill(C.cardBorder).frame(height: 1).accessibilityHidden(true)
    }

    private func includedRow(_ service: AchooServiceCost, share: Double) -> some View {
        HStack(alignment: .top, spacing: S.tight) {
            if editing {
                Button {
                    included.remove(service.id)
                } label: {
                    Image(systemName: "minus").foregroundStyle(C.danger)
                        .frame(width: 28, height: 28).background(C.dangerSurface, in: Circle())
                        .frame(width: D.touch, height: D.touch).contentShape(Rectangle())
                }
                .buttonStyle(AchooPressStyle())
                .accessibilityLabel("Remove " + service.name)
            }
            Button { onDetails(service) } label: {
                VStack(alignment: .leading, spacing: S.small) {
                    HStack(spacing: S.tight) {
                        serviceTitle(service, detail: "Based on visit")
                        Spacer(minLength: S.micro)
                        AchooText(cost(service), T.strong)
                        AchooIcon.chevron.view(size: 18)
                    }
                    HStack(spacing: S.tight) {
                        GeometryReader { proxy in
                            Rectangle().fill(C.track).overlay(alignment: .leading) {
                                Rectangle().fill(LinearGradient(colors: service.kind.colors, startPoint: .leading, endPoint: .trailing))
                                    .frame(width: proxy.size.width * share)
                            }
                        }
                        .frame(width: 96, height: 10)
                        .accessibilityHidden(true)
                        AchooText(share.formatted(.percent.precision(.fractionLength(0))), T.progress, color: C.supporting)
                    }
                    .padding(.leading, D.costIcon + S.tight)
                }
                .frame(minHeight: D.touch).contentShape(Rectangle())
            }
            .buttonStyle(AchooPressStyle())
        }
    }

    private func cost(_ service: AchooServiceCost) -> String {
        money(max(0, service.amount), currencyCode: currencyCode)
    }

    private func serviceTitle(_ service: AchooServiceCost, detail: String) -> some View {
        HStack(spacing: S.tight) {
            service.kind.icon.view(size: 22)
                .frame(width: D.costIcon, height: D.costIcon)
                .background(service.kind.tint, in: RoundedRectangle(cornerRadius: R.bar))
            VStack(alignment: .leading, spacing: 0) {
                AchooText(service.name, T.strong)
                AchooText(detail, T.metadata, color: C.supporting)
            }
        }
    }

    private func utility(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            AchooText(label, T.smallAction)
                .padding(.horizontal, S.small)
                .frame(minWidth: 63, minHeight: 28)
                .background(C.quiet, in: Rectangle())
                .frame(minHeight: D.touch).contentShape(Rectangle())
        }
        .buttonStyle(AchooPressStyle())
    }
}

public struct AchooPlanSpending: Sendable {
    public enum Phase: String, Sendable {
        case deductible = "Deductible"
        case coinsurance = "Coinsurance"
        case covered = "Fully covered"
    }

    public let spent: Decimal
    public let deductible: Decimal
    public let maximum: Decimal
    public let contribution: Decimal
    public let currencyCode: String

    public init(spent: Decimal, deductible: Decimal, maximum: Decimal, contribution: Decimal = 0,
                currencyCode: String = "USD") {
        self.spent = max(0, spent)
        self.deductible = max(0, deductible)
        self.maximum = max(self.deductible, maximum)
        self.contribution = max(0, contribution)
        self.currencyCode = currencyCode
    }

    public var phase: Phase {
        if spent >= maximum { return .covered }
        if spent >= deductible { return .coinsurance }
        return .deductible
    }

    public var projected: Decimal { spent + contribution }

    func fill(_ amount: Decimal, in slot: Int) -> CGFloat {
        let lower = slot == 1 ? deductible : 0
        let upper = slot == 1 ? maximum : deductible
        if slot == 2 { return amount >= maximum ? 1 : 0 }
        guard upper > lower else { return 0 }
        return CGFloat(NSDecimalNumber(decimal: min(1, max(0, (amount - lower) / (upper - lower)))).doubleValue)
    }

    func currency(_ amount: Decimal) -> String { money(amount, currencyCode: currencyCode) }
}

public struct AchooSpendingCard<Selector: View>: View {
    private let plan: AchooPlanSpending
    private let selector: Selector

    public init(plan: AchooPlanSpending, @ViewBuilder selector: () -> Selector) {
        self.plan = plan
        self.selector = selector()
    }

    public var body: some View {
        AchooCard {
            VStack(alignment: .leading, spacing: S.medium) {
                HStack { Spacer(); selector }
                VStack(alignment: .leading, spacing: S.micro) {
                    AchooText("Spent toward your plan", T.metadata, color: C.supporting)
                    AchooText(plan.currency(plan.spent), T.money)
                }
                VStack(alignment: .leading, spacing: S.tight) {
                    if plan.contribution > 0 {
                        AchooText("~" + plan.currency(plan.contribution) + " estimate", T.footnote, color: C.supporting)
                    }
                    AchooPlanTracks(plan: plan, projection: true)
                    HStack {
                        AchooText(plan.currency(0), T.progress, color: C.supporting)
                        Spacer()
                        AchooText(plan.currency(plan.deductible) + " deductible", T.progress, color: C.supporting)
                    }
                }
                if plan.contribution > 0 {
                    VStack(spacing: S.small) {
                        line("Already spent", amount: plan.spent, swatch: C.lavender)
                        line("Potential calculator contribution", amount: plan.contribution, swatch: C.chartLime, approximate: true)
                        Rectangle().fill(C.cardBorder).frame(height: 1)
                        line("Projected total", amount: plan.projected, swatch: nil, approximate: true)
                    }
                }
            }
        }
    }

    private func line(_ title: String, amount: Decimal, swatch: Color?, approximate: Bool = false) -> some View {
        HStack(spacing: S.tight) {
            if let swatch {
                RoundedRectangle(cornerRadius: 0).fill(swatch).frame(width: 10, height: 10).accessibilityHidden(true)
            }
            AchooText(title, T.footnote)
            Spacer(minLength: S.micro)
            AchooText((approximate ? "~" : "") + plan.currency(amount), T.strong)
        }
    }
}

public extension AchooSpendingCard where Selector == EmptyView {
    init(plan: AchooPlanSpending) { self.init(plan: plan) { EmptyView() } }
}

struct AchooPlanTracks: View {
    let plan: AchooPlanSpending
    let projection: Bool
    var body: some View {
        HStack(spacing: S.segment) {
            ForEach(0..<3) { slot in
                GeometryReader { proxy in
                    let mask = RoundedRectangle(cornerRadius: R.bar)
                    mask.fill(C.track).overlay(alignment: .leading) {
                        if projection {
                            Rectangle().fill(C.chartLime)
                                .frame(width: proxy.size.width * plan.fill(plan.projected, in: slot))
                        }
                        Rectangle().fill(slot == 1 ? C.chartBlue : slot == 2 ? C.success : C.lavender)
                            .frame(width: proxy.size.width * plan.fill(plan.spent, in: slot))
                    }.clipShape(mask)
                }
            }
        }
        .frame(height: projection ? D.projectionBar : D.progress)
        .accessibilityHidden(true)
    }
}

public struct AchooCoverageCard<Selector: View>: View {
    private let title: String
    private let plan: AchooPlanSpending
    private let explanation: String
    private let onLearn: () -> Void
    private let selector: Selector

    public init(_ title: String, plan: AchooPlanSpending, explanation: String,
                onLearn: @escaping () -> Void, @ViewBuilder selector: () -> Selector) {
        self.title = title
        self.plan = plan
        self.explanation = explanation
        self.onLearn = onLearn
        self.selector = selector()
    }

    public var body: some View {
        AchooCard {
            VStack(alignment: .leading, spacing: S.medium) {
                HStack { AchooText(title, T.strong); Spacer(minLength: 0); selector }
                AchooText(plan.currency(plan.spent), T.moneySecondary)
                AchooBadge(plan.phase.rawValue, tone: plan.phase == .covered ? .positive : .neutral)
                HStack(alignment: .top, spacing: S.segment) {
                    threshold(0, title: "Deductible")
                    threshold(plan.deductible, title: "Coinsurance")
                    threshold(plan.maximum, title: "Fully covered")
                }
                AchooPlanTracks(plan: plan, projection: false)
                AchooText(explanation, T.guidance, color: C.supporting)
                AchooAction("Learn more", style: .dark, compact: true, fullWidth: false, action: onLearn)
            }
        }
    }

    private func threshold(_ amount: Decimal, title: String) -> some View {
        VStack(alignment: .leading, spacing: S.micro) {
            AchooText(plan.currency(amount), T.threshold)
            AchooText(title, T.financePhase, color: C.supporting)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public extension AchooCoverageCard where Selector == EmptyView {
    init(_ title: String, plan: AchooPlanSpending, explanation: String, onLearn: @escaping () -> Void) {
        self.init(title, plan: plan, explanation: explanation, onLearn: onLearn) { EmptyView() }
    }
}
