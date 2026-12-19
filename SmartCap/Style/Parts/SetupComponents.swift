import AchooDesignSystem
import SwiftUI

// SmartCap design-system parts, moved out of the screen files on 2026-12-17
// so the sketch lab and the screens share one copy.

// From Screens/Setup/SetupParts.swift
/// A row in a grouped list with a checkmark when chosen.
struct ChoiceRow: View {
    let title: String
    var detail: String?
    let isSelected: Bool
    var isDisabled = false
    var showsDivider = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(isDisabled ? DS.Colour.inkTertiary : DS.Colour.ink)
                    if let detail {
                        Text(detail).secondaryStyle()
                    }
                }
                Spacer(minLength: BrandSpace.tight)
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(BrandColor.accent)
                    .scaleEffect(isSelected ? 1 : 0.6)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Space.cardPadding)
            .frame(minHeight: detail == nil ? DS.Space.rowHeightCompact : DS.Space.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, DS.Space.cardPadding)
            }
        }
        .animation(DS.Motion.springSnappy, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// From Screens/Setup/SetupParts.swift
/// A heading over a grouped list inside a step.
struct GroupLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .achooTypography(BrandType.fieldValue)
            .foregroundStyle(DS.Colour.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// From Screens/Setup/SetupParts.swift
/// "From your label", under an answer the label scan filled in.
struct FromLabelCaption: View {
    var body: some View {
        Text("From your label")
            .captionStyle()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// From Screens/Setup/SetupParts.swift
/// A slot for an illustration that is supplied as an image, not drawn in code.
/// Add an image set with this name to `Assets.xcassets` and it appears here;
/// until then the slot shows a quiet placeholder.
struct ArtSlot: View {
    /// The image set's name: "art.medication.search".
    let name: String
    var size: CGFloat = 56

    var body: some View {
        Group {
            if UIImage(named: name) != nil {
                Image(name)
                    .resizable()
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .fill(BrandColor.quiet)
                    .overlay {
                        RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                            .strokeBorder(DS.Colour.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// From Screens/Setup/CapFrame.swift
/// The full-width light button on the dark cap screens.
struct CapButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            Text(title)
                .achooTypography(BrandType.action)
                .foregroundStyle(BrandColor.ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
                .background(DS.Colour.inverse, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

// From Screens/Setup/CapFrame.swift
/// The circle over a faded illustration, with a check badge once it's done.
struct CheckCircle: View {
    let symbol: String
    let isDone: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .strokeBorder(DS.Colour.ink, lineWidth: 2)
            .frame(width: 120, height: 120)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(DS.Colour.ink)
            }
            .overlay(alignment: .bottomTrailing) {
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(DS.Colour.inverse)
                        .frame(width: 40, height: 40)
                        .background(DS.Colour.ink, in: Circle())
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .animation(DS.Motion.springSnappy, value: isDone)
            .accessibilityHidden(true)
    }
}

// From Screens/Setup/CapFrame.swift
/// A quiet underlined link, centred above the bottom edge.
struct QuietLink: View {
    let title: String
    var onDark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .achooTypography(BrandType.action)
                .underline()
                .foregroundStyle(onDark ? DS.Colour.inverse : DS.Colour.ink)
                .frame(minHeight: BrandSize.touch)
                .padding(.horizontal, BrandSpace.small)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// From Screens/Setup/CapFrame.swift
/// A thin rotating ring.
struct ThinSpinner: View {
    var size: CGFloat = 120
    var lineWidth: CGFloat = 1.5
    var colour: Color = DS.Colour.inverse

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTurning = false

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.72)
            .stroke(colour, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(isTurning ? 360 : 0))
            .opacity(reduceMotion ? 0.6 : 1)
            .animation(reduceMotion ? nil : .linear(duration: 1.1).repeatForever(autoreverses: false), value: isTurning)
            .onAppear { isTurning = true }
            .accessibilityLabel("Working")
    }
}

// From Screens/Setup/CapFrame.swift
/// A large slot for an illustration supplied as an image. Until an image set
/// with this name is added to `Assets.xcassets`, it shows the name it expects.
struct ArtPanel: View {
    let name: String
    var onDark = false

    var body: some View {
        Group {
            if UIImage(named: name) != nil {
                Image(name).resizable().scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .strokeBorder(
                        (onDark ? DS.Colour.inverse : DS.Colour.inkTertiary).opacity(0.6),
                        style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                    )
                    .overlay {
                        Text(name)
                            .achooTypography(BrandType.footnote)
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .padding(BrandSpace.micro)
                            .foregroundStyle((onDark ? DS.Colour.inverse : DS.Colour.inkSecondary).opacity(0.8))
                    }
                    .padding(8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}

// From Screens/Setup/MedicationChip.swift
/// The medication as a row: inverted, so it stands out in the routine.
struct MedicationChip: View {
    let name: String
    /// The words on the right: "Your dose", or the anchor time.
    var trailing: String? = "Your dose"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pills")
                .font(.system(size: 18))
                .frame(width: 25, height: 25)
                .accessibilityHidden(true)
            Text(name).achooTypography(BrandType.fieldValue)
            Spacer(minLength: BrandSpace.tight)
            if let trailing {
                Text(trailing)
                    .achooTypography(BrandType.footnote)
                    .contentTransition(.numericText())
            }
        }
        .foregroundStyle(DS.Colour.inverse)
        .padding(.leading, 15)
        .padding(.trailing, 14)
        .frame(minHeight: 50)
        .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
    }
}

// From Screens/Setup/RoutineScreens.swift
/// One routine row: its icon, name and room, and a handle for reordering.
struct RoutineEntryRow: View {
    let entry: RoutineEntry
    let room: String
    var showsHandle = true
    /// A value on the right instead of the handle: the anchor time.
    var trailing: String?
    /// While the list is being edited: a remove button instead of the handle.
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 9) {
            RoutineIconTile(symbol: entry.icon)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.name)
                    .achooTypography(BrandType.fieldValue)
                    .foregroundStyle(DS.Colour.ink)
                Text(room)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
            }
            Spacer(minLength: BrandSpace.tight)
            if let trailing {
                Text(trailing)
                    .achooTypography(BrandType.fieldValue)
                    .foregroundStyle(DS.Colour.ink)
                    .contentTransition(.numericText())
            } else if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.72, green: 0.11, blue: 0.11))
                        .frame(width: 32, height: 32)
                        .background(Color(red: 0.99, green: 0.91, blue: 0.9), in: Circle())
                        .frame(width: BrandSize.touch, height: BrandSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(entry.name)")
            } else if showsHandle {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 17))
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .padding(.trailing, 4)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 12)
        .frame(minHeight: 78)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.name), \(room)")
    }
}

// From Screens/Setup/RoutineScreens.swift
struct RoutineIconTile: View {
    let symbol: String
    var isHighlighted = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 20))
            .foregroundStyle(DS.Colour.ink)
            .frame(width: 53, height: 53)
            .background(
                isHighlighted ? BrandColor.accent.opacity(0.55) : BrandColor.quiet,
                in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .strokeBorder(isHighlighted ? Color.clear : DS.Colour.line)
            }
            .accessibilityHidden(true)
    }
}

// From Screens/Setup/RoutineScreens.swift
/// The medication, inside the card of the step it goes with.
struct RoutineMedicationBar: View {
    let name: String
    static let height: CGFloat = 44

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "pills")
                .font(.system(size: 17))
                .accessibilityHidden(true)
            Text("Take \(name)")
                .achooTypography(BrandType.fieldValue)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 15, weight: .semibold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(BrandColor.accentDeep)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height)
        .background(BrandColor.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Take \(name)")
        .accessibilityHint("Drag into another step")
    }
}

// From Screens/Setup/RoutineScreens.swift
/// One step of the routine: its number outside on the left, then a card
/// with a purple tile, the name and a handle. When the medication goes with
/// this step, it sits inside the card, under the name.
struct RoutineStepCard: View {
    let entry: RoutineEntry
    let order: Int
    /// The medication's name, when it goes with this step.
    var medication: String?
    /// The medication is being dragged: its place shows as an empty outline.
    var medicationIsLifted = false
    /// The lifted medication would drop into this card.
    var isTarget = false
    /// The medication is still in its tray: show where it can go.
    var showsSlot = false
    var onSlotTap: (() -> Void)?
    var onRemove: (() -> Void)?
    var medicationGesture: AnyGesture<Void>?
    /// Moves the card from its ≡ handle without holding first.
    var handleGesture: AnyGesture<Void>?

    static let column: CGFloat = 22
    private static let tile: CGFloat = 54
    private static let inset: CGFloat = 11

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Text("\(order)")
                .achooTypography(BrandType.footnote)
                .foregroundStyle(DS.Colour.inkSecondary)
                .frame(width: Self.column, height: Self.tile + Self.inset * 2, alignment: .leading)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: entry.icon)
                        .font(.system(size: 20))
                        .foregroundStyle(BrandColor.onBrand)
                        .frame(width: Self.tile, height: Self.tile)
                        .background(BrandColor.accent, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .accessibilityHidden(true)

                    Text(entry.name)
                        .achooTypography(BrandType.routineTitle)
                        .foregroundStyle(DS.Colour.ink)
                        .lineLimit(2)

                    Spacer(minLength: BrandSpace.tight)
                    trailing
                }

                if let medication {
                    medicationRow(medication)
                } else if showsSlot {
                    slot
                } else if isTarget {
                    // Where the medication will land.
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BrandColor.accent, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .frame(height: RoutineMedicationBar.height)
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                        .accessibilityHidden(true)
                }
            }
            .padding(Self.inset)
            .background(
                isTarget ? BrandColor.accentWash : DS.Colour.card,
                in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous)
                    .strokeBorder(isTarget ? BrandColor.accent : BrandColor.cardBorder, lineWidth: isTarget ? 2 : 1)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Step \(order): \(entry.name)\(medication.map { ", then take \($0)" } ?? "")")
    }

    @ViewBuilder
    private var trailing: some View {
        if let onRemove {
            Button(action: onRemove) {
                HL.close.view(size: 14)
                    .foregroundStyle(BrandColor.accentDeep)
                    .frame(width: 32, height: 32)
                    .background(BrandColor.accentWash, in: Circle())
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(entry.name)")
        } else {
            let handle = Image(systemName: "line.3.horizontal")
                .font(.system(size: 17))
                .foregroundStyle(DS.Colour.inkTertiary)
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Rectangle())
                .accessibilityHidden(true)
            if let handleGesture {
                handle.highPriorityGesture(handleGesture)
            } else {
                handle
            }
        }
    }

    /// "Drag your medication here": a dotted space; tapping it places it too.
    private var slot: some View {
        Button { onSlotTap?() } label: {
            HStack(spacing: 8) {
                Image(systemName: "pills")
                    .font(.system(size: 15))
                    .accessibilityHidden(true)
                Text("Drag your medication here")
                    .achooTypography(BrandType.footnote)
            }
            .foregroundStyle(isTarget ? BrandColor.accentDeep : DS.Colour.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: RoutineMedicationBar.height, maxHeight: RoutineMedicationBar.height)
            .background(isTarget ? BrandColor.accentSoft : Color.clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isTarget ? BrandColor.accent : DS.Colour.inkTertiary.opacity(0.6),
                                  style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Take it after \(entry.name)")
    }

    @ViewBuilder
    private func medicationRow(_ name: String) -> some View {
        let bar = RoutineMedicationBar(name: name)
            .opacity(medicationIsLifted ? 0 : 1)
            .background {
                if medicationIsLifted {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BrandColor.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                }
            }
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: CardFrameKey.self,
                        value: [RoutineListScreen.medicationFrameKey: proxy.frame(in: .named("routineList"))]
                    )
                }
            }
        if let medicationGesture {
            bar.highPriorityGesture(medicationGesture)
        } else {
            bar
        }
    }
}

// From Screens/Setup/RoutineScreens.swift
/// The small grey "edit" capsule over a list. Reads "done" while editing.
struct EditPill: View {
    var isEditing = false
    var editTitle = "edit"
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            HStack(spacing: 5) {
                if !isEditing {
                    Image(systemName: "pencil")
                        .font(.system(size: 9, weight: .bold))
                        .accessibilityHidden(true)
                }
                Text(isEditing ? "done" : editTitle)
                    .achooTypography(BrandType.smallAction)
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, 15)
            .frame(height: 28)
            .background(BrandColor.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            .frame(minHeight: BrandSize.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(isEditing ? "Done editing" : "Edit")
    }
}

// From Screens/Setup/LabelScanScreen.swift
/// #5. What the scan found, as a sheet: "This is it" / "Scan again". When
/// nothing was found: "Type it in" / "Try again". Like Target's scan result
/// and Apple Health's "No Results".
/// Klarna's small grey rows: a line icon, the option, a chevron.
struct ScanOptionRow: View {
    let symbol: String
    let title: String

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title).achooTypography(BrandType.metadata)
            Spacer(minLength: BrandSpace.tight)
            HL.chevronRight.view(size: 14)
        }
        .foregroundStyle(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.medium)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

// From Screens/Setup/AddCapScreen.swift
/// A spinner and a line, where the button would be, while the cap is busy.
struct CapWorkingRow: View {
    let text: String

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            ThinSpinner(size: 22, lineWidth: 2, colour: DS.Colour.ink)
            Text(text)
                .achooTypography(BrandType.action)
                .foregroundStyle(DS.Colour.ink)
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
        .accessibilityElement(children: .combine)
    }
}

// From Screens/Setup/AnchorTimeScreen.swift
/// The anchor and the dose, joined: the question is about the step right
/// next to the dose.
struct PairCard: View {
    let entry: RoutineEntry
    let room: String
    let time: String
    let doseTime: String
    var doseFirst = false
    var onTapAnchor: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if doseFirst {
                dose
                connector
                anchor
            } else {
                anchor
                connector
                dose
            }
        }
        .padding(20)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
        }
    }

    @ViewBuilder
    private var anchor: some View {
        let row = RoutineEntryRow(entry: entry, room: room, showsHandle: false, trailing: time)
        if let onTapAnchor {
            Button(action: onTapAnchor) { row }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityHint("Changes the time")
        } else {
            row
        }
    }

    private var dose: some View {
        MedicationChip(name: "Your dose", trailing: doseTime)
            .accessibilityElement(children: .combine)
    }

    private var connector: some View {
        Rectangle()
            .fill(DS.Colour.ink)
            .frame(width: 2, height: 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, BrandSpace.medium + 15)
            .accessibilityHidden(true)
    }
}

// From Screens/PairingScreen.swift
/// Styled like Oura's "My devices": the name on one line, details in grey under it.
struct DeviceCard: View {
    @Environment(\.palette) private var palette
    let cap: CapInfo

    var body: some View {
        HStack(spacing: 16) {
            CapArt(style: .capOnly, light: .steady)
                .frame(width: 52, height: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(cap.name)
                    .achooTypography(BrandType.action)
                Text("\(cap.pillCount) pills · Battery \(cap.batteryPercent)%")
                    .achooTypography(BrandType.body)
                    .foregroundStyle(palette.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.card))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(palette.hairline) }
        .accessibilityElement(children: .combine)
    }
}

// From Screens/RoutineScreen.swift
/// One tag: the activity on the left, the room it was matched to in grey on the
/// right, and a drag handle. The dose is inverted.
struct RoutineRow: View {
    @Environment(\.palette) private var palette
    let item: RoutineItem
    let onRoomChange: (RoomKind) -> Void

    var body: some View {
        HStack(spacing: 12) {
            if item.isDose {
                Image(systemName: "pills.fill")
                    .achooTypography(BrandType.body)
                    .accessibilityHidden(true)
            }

            Text(item.name)
                .achooTypography(BrandType.searchLabel)

            Spacer(minLength: 8)

            if !item.isDose {
                Menu {
                    ForEach(RoomKind.allCases) { room in
                        Button {
                            onRoomChange(room)
                        } label: {
                            if room == item.room {
                                Label(room.groupTitle, systemImage: "checkmark")
                            } else {
                                Text(room.groupTitle)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(item.room.groupTitle)
                        Image(systemName: "chevron.up.chevron.down")
                            .achooTypography(BrandType.progress)
                            .accessibilityHidden(true)
                    }
                    .achooTypography(BrandType.searchLabel)
                    .foregroundStyle(palette.secondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Room for \(item.name)")
                .accessibilityValue(item.room.groupTitle)
            }

            Image(systemName: "line.3.horizontal")
                .achooTypography(BrandType.searchLabel)
                .foregroundStyle(palette.secondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 58)
        .foregroundStyle(palette.ink)
        .background(
            item.isDose ? palette.selection : palette.card,
            in: RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                .strokeBorder(palette.ink, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityHint(item.isDose ? "Long-press and drag to reorder" : "Long-press and drag to reorder, swipe left to remove")
    }
}
