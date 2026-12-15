import AchooDesignSystem
import SwiftUI

/// Settings › Sound, from the user's "Alarm" design: the switch for the cap's
/// reminder sound, then a card with the ringtones, the maximum volume and
/// "Test sound". The switch is the reminder's "Cap sound" step; the ringtone
/// and volume are the cap's own settings.
struct AlarmSettingsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let settings = model.dose.state.settings
        let isOn = model.reminder.capSound

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: BrandSpace.micro) {
                    BackCircle { dismiss() }
                        .accessibilityIdentifier("pushed.back")
                    Text("Alarm")
                        .achooTypography(BrandType.hero)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.leading, -BrandSpace.micro)
                .padding(.top, BrandSpace.tight)

                Toggle(isOn: Binding(get: { isOn }, set: setAlarm)) {
                    Text("Alarm on").achooTypography(BrandType.fieldValue)
                }
                .tint(BrandColor.accent)
                .padding(.horizontal, BrandSpace.medium)
                .frame(height: 62)
                .settingsCard()
                .padding(.top, BrandSpace.page)
                .accessibilityIdentifier("alarm.toggle")

                Text("Play a sound when a reminder is due.")
                    .achooTypography(BrandType.footnote)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .padding(.horizontal, BrandSpace.small)
                    .padding(.top, BrandSpace.tight)

                soundCard(settings)
                    .padding(.top, BrandSpace.medium)
                    .opacity(isOn ? 1 : 0.45)
                    .disabled(!isOn)
                    .animation(DS.Motion.fadeQuick, value: isOn)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, BrandSpace.page)
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
    }

    // MARK: The card

    private func soundCard(_ settings: CapSettings) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Ringtone")
                .achooTypography(BrandType.fieldValue)
                .padding(.horizontal, BrandSpace.medium)
                .padding(.top, BrandSpace.medium)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: BrandSpace.tight) {
                    ForEach(CapSettings.Tone.allCases, id: \.self) { tone in
                        toneTile(tone, isSelected: tone == settings.tone, volume: settings.maxVolume)
                    }
                }
                .padding(.horizontal, BrandSpace.medium)
            }
            .padding(.top, BrandSpace.tight)

            Rectangle().fill(DS.Colour.line).frame(height: 1)
                .padding(.horizontal, BrandSpace.medium)
                .padding(.top, BrandSpace.medium)

            HStack {
                Text("Maximum volume").achooTypography(BrandType.fieldValue)
                Spacer()
                Text("\(Int((settings.maxVolume * 100).rounded()))%")
                    .achooTypography(BrandType.fieldValue)
                    .foregroundStyle(BrandColor.accent)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, BrandSpace.medium)
            .padding(.top, BrandSpace.medium)

            Slider(value: Binding(get: { settings.maxVolume }, set: setVolume), in: 0...1, step: 0.05)
                .tint(BrandColor.accent)
                .padding(.horizontal, BrandSpace.medium)
                .padding(.top, BrandSpace.tight)
                .accessibilityLabel("Maximum volume")

            Button {
                Haptics.play(.buttonPress)
                TonePlayer.shared.play(settings.tone, gain: Float(settings.maxVolume))
            } label: {
                Label {
                    Text("Test sound").achooTypography(BrandType.action)
                } icon: {
                    Image(systemName: "play.circle.fill").font(.system(size: 16))
                }
                .foregroundStyle(BrandColor.accentDeep)
                .padding(.horizontal, BrandSpace.small)
                .frame(height: 40)
                .background(BrandColor.accentWash, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(PressScaleButtonStyle())
            .padding(.horizontal, BrandSpace.medium)
            .padding(.top, BrandSpace.medium)
            .padding(.bottom, BrandSpace.medium)
            .accessibilityIdentifier("alarm.test")
        }
        .settingsCard()
    }

    /// A ringtone: purple with a tick when chosen, grey otherwise. Picking one plays it.
    private func toneTile(_ tone: CapSettings.Tone, isSelected: Bool, volume: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Button {
            Haptics.play(.select)
            model.dose.updateSettings { $0.tone = tone }
            TonePlayer.shared.play(tone, gain: Float(volume))
        } label: {
            Text(tone.title)
                .achooTypography(BrandType.body)
                .foregroundStyle(isSelected ? BrandColor.accentDeep : DS.Colour.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(BrandSpace.small)
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(BrandColor.accentDeep)
                            .padding(BrandSpace.small)
                    }
                }
                .frame(width: 116, height: 132)
                .background(isSelected ? BrandColor.accentWash : BrandColor.quiet, in: shape)
                .overlay { shape.strokeBorder(isSelected ? BrandColor.accent : DS.Colour.line, lineWidth: isSelected ? 2 : 1) }
                .contentShape(shape)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(tone.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Changes

    private func setAlarm(_ isOn: Bool) {
        Haptics.play(.select)
        var reminder = model.reminder
        reminder.capSound = isOn
        model.reminder = reminder
        model.planChanged(.reminder)
    }

    /// Keeps the three-step volume the rest of the app shows in step with the slider.
    private func setVolume(_ value: Double) {
        model.dose.updateSettings {
            $0.maxVolume = value
            $0.volume = value < 0.34 ? 0 : value < 0.67 ? 1 : 2
        }
    }
}
