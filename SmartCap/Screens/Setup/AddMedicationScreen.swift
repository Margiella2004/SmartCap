import AchooDesignSystem
import SwiftUI

/// M1 and M2. A nearly empty screen with the search bar pinned to the bottom;
/// typing grows the list of matches above it.
struct AddMedicationScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""
    @FocusState private var isSearching: Bool
    @State private var loggedMisses: Set<String> = []

    private var matches: [CatalogMedication] { MedicationCatalog.search(query) }
    private var term: String { query.trimmingCharacters(in: .whitespaces) }
    private var showsList: Bool { isSearching || !term.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if showsList {
                    list.transition(.opacity)
                } else {
                    intro.transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.fadeQuick, value: showsList)
        .safeAreaInset(edge: .bottom, spacing: 0) { searchBar }
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        // Reached from "I'll type it in": the field is ready to type into.
        .task {
            try? await Task.sleep(for: .seconds(0.45))
            isSearching = true
        }
        .onChange(of: term) { _, value in
            // A search that matches nothing is worth knowing about, once per term.
            guard value.count >= 3, matches.isEmpty, !loggedMisses.contains(value.lowercased()) else { return }
            loggedMisses.insert(value.lowercased())
            model.noteUnsupportedSearch(value)
        }
    }

    private var intro: some View {
        VStack(spacing: 0) {
            ArtSlot(name: ArtName.search)
                .padding(.bottom, 20)
            OnboardingTitle(
                title: "Type your medication",
                message: "Start with the name on your label."
            )
        }
        .frame(maxWidth: .infinity)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            GroupLabel(term.isEmpty ? "SSRIs" : "Possible matches")
            if matches.isEmpty {
                GroupedCard {
                    GroupedRow(title: "SmartCap works with SSRIs for now.", showsDivider: false)
                }
                Button { model.push(.labelScan) } label: {
                    Text("Not sure what yours is? Check your bottle's label.")
                        .secondaryStyle()
                        .underline()
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: BrandSize.touch, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                GroupedCard {
                    ForEach(matches) { medication in
                        Button {
                            Haptics.play(.select)
                            isSearching = false
                            model.selectMedication(medication)
                        } label: {
                            HStack(spacing: BrandSpace.small) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(medication.name)
                                        .achooTypography(BrandType.fieldValue)
                                        .foregroundStyle(DS.Colour.ink)
                                    Text(medication.brand).secondaryStyle()
                                }
                                Spacer(minLength: BrandSpace.tight)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(DS.Colour.inkTertiary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, DS.Space.cardPadding)
                            .frame(minHeight: DS.Space.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .overlay(alignment: .bottom) {
                            if medication != matches.last {
                                Rectangle().fill(DS.Colour.line).frame(height: 1)
                                    .padding(.leading, DS.Space.cardPadding)
                            }
                        }
                        .accessibilityLabel("\(medication.name), \(medication.brand)")
                    }
                }
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: BrandSpace.tight) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .accessibilityHidden(true)
                TextField("Type medication name", text: $query)
                    .achooTypography(BrandType.searchLabel)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .focused($isSearching)
                    .tint(DS.Colour.ink)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DS.Colour.inkSecondary)
                            .frame(width: BrandSize.touch, height: BrandSize.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, query.isEmpty ? 16 : 2)
            .frame(height: BrandSize.touch)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous).strokeBorder(isSearching ? BrandColor.accent : DS.Colour.line, lineWidth: isSearching ? 2 : 1) }

            Button {
                Haptics.play(.buttonPress)
                isSearching = false
                model.push(.labelScan)
            } label: {
                Image(systemName: "camera")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(DS.Colour.ink)
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .background(DS.Colour.card, in: Circle())
                    .overlay { Circle().strokeBorder(DS.Colour.line) }
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Scan the label")
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(BrandColor.paper)
    }
}
