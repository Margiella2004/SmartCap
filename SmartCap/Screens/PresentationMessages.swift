import SwiftUI

// The text messages at the end of the Afterlight presentation: the person who
// said yes asks how they are. It looks like the phone's own Messages, because
// it isn't part of SmartCap. Every line comes from the game's control panel.
//
// Their messages arrive by themselves. Each reply is typed out and waits for
// the send button, so the presenter sets the pace.

struct PresentationMessages: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let scene: GameLink.Scene
    /// Who is on the other end, and the invite that started it.
    let name: String
    let invite: String
    let onEnd: () -> Void

    private struct Bubble: Identifiable, Equatable {
        let id: Int
        var mine: Bool
        var text: String
        /// "2:31 PM", written above it when some time has gone by.
        var time: String?
    }

    @State private var bubbles: [Bubble] = []
    @State private var isTyping = false
    @State private var draft = ""
    @State private var isReady = false
    @State private var chat: Task<Void, Never>?

    private let theirs = Color(.systemGray5)

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(bubbles) { bubble in
                        row(bubble)
                    }
                    if isTyping { TypingDots().padding(.top, 8).transition(pop(.bottomLeading)) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .defaultScrollAnchor(.bottom)
            .scrollIndicators(.hidden)
            field
        }
        .background(Color.white.ignoresSafeArea())
        .foregroundStyle(.black)
        .onAppear { chat = Task { await play() } }
        .onDisappear { chat?.cancel() }
        .onChange(of: scene.kind) { _, kind in
            if kind == .outside { arrive() }
        }
    }

    // MARK: The conversation

    private func play() async {
        add(invite, mine: true)
        guard scene.kind == .texts else {
            arrive()
            return
        }
        for message in scene.texts {
            do {
                if message.mine {
                    try await reply(message.text)
                } else {
                    try await Task.sleep(for: .seconds(0.9))
                    withAnimation(move) { isTyping = true }
                    try await Task.sleep(for: .seconds(1 + 0.03 * Double(message.text.count)))
                    withAnimation(move) {
                        isTyping = false
                        add(message.text, mine: false)
                    }
                }
            } catch { return }
        }
        // Long enough to read the last one.
        try? await Task.sleep(for: .seconds(2.5))
        if !Task.isCancelled { onEnd() }
    }

    private func reply(_ text: String) async throws {
        try await Task.sleep(for: .seconds(1.2))
        for letter in text {
            draft.append(letter)
            try await Task.sleep(for: .milliseconds(45))
        }
        isReady = true
        while isReady { try await Task.sleep(for: .milliseconds(40)) }
    }

    private func send() {
        guard isReady else { return }
        withAnimation(move) { add(draft, mine: true) }
        draft = ""
        isReady = false
    }

    /// The last one, some time later: they're at the door.
    private func arrive() {
        chat?.cancel()
        draft = ""
        isReady = false
        withAnimation(move) {
            isTyping = false
            // Skipped past some of it: it has all been said by now.
            scene.texts.dropFirst(max(0, bubbles.count - 1)).forEach { add($0.text, mine: $0.mine) }
            guard !scene.line.isEmpty else { return }
            add(scene.line, mine: false, time: scene.title)
        }
    }

    private func add(_ text: String, mine: Bool, time: String? = nil) {
        bubbles.append(Bubble(id: bubbles.count, mine: mine, text: text, time: time))
    }

    private var move: Animation { reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0.15) }

    private func pop(_ corner: UnitPoint) -> AnyTransition {
        reduceMotion ? .opacity : .scale(scale: 0.8, anchor: corner).combined(with: .opacity)
    }

    // MARK: Its parts

    private var header: some View {
        VStack(spacing: 5) {
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(
                    LinearGradient(colors: [Color(.systemGray3), Color(.systemGray)], startPoint: .top, endPoint: .bottom),
                    in: Circle()
                )
            Text(name).font(.system(size: 13, weight: .medium))
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) {
            Image(systemName: "chevron.left")
                .font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Color(.systemGray5).frame(height: 1) }
    }

    private func row(_ bubble: Bubble) -> some View {
        let before = bubbles.first { $0.id == bubble.id - 1 }
        let isLastOfMine = bubble.mine && bubble.id == bubbles.last?.id
        let side: Alignment = bubble.mine ? .trailing : .leading
        return VStack(alignment: side.horizontal, spacing: 4) {
            if let time = bubble.time {
                Text(time)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(.systemGray))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            Text(bubble.text)
                .font(.system(size: 17))
                .foregroundStyle(bubble.mine ? .white : .black)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(bubble.mine ? Color.blue : theirs, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
                .padding(bubble.mine ? .leading : .trailing, 64)
            if isLastOfMine {
                Text("Delivered")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(.systemGray))
                    .padding(.trailing, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: side)
        .padding(.top, before?.mine == bubble.mine ? 3 : 10)
        .transition(pop(bubble.mine ? .bottomTrailing : .bottomLeading))
        .accessibilityElement(children: .combine)
    }

    private var field: some View {
        Button(action: send) {
            HStack(spacing: 8) {
                Text(draft.isEmpty ? "iMessage" : draft)
                    .font(.system(size: 17))
                    .foregroundStyle(draft.isEmpty ? Color(.systemGray2) : .black)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.blue, in: Circle())
                    .opacity(draft.isEmpty ? 0 : isReady ? 1 : 0.4)
            }
            .padding(.leading, 16)
            .padding(.trailing, 5)
            .frame(minHeight: 44)
            .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color(.systemGray4)) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isReady ? "Send: \(draft)" : "Message")
        .accessibilityIdentifier("presentation.send")
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

private struct TypingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { dot in
                    Circle()
                        .fill(Color(.systemGray))
                        .frame(width: 8, height: 8)
                        .opacity(reduceMotion ? 0.7 : 0.6 + 0.4 * sin(5 * time - 0.9 * Double(dot)))
                }
            }
        }
        .padding(.horizontal, 15)
        .frame(height: 38)
        .background(Color(.systemGray5), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Typing")
    }
}
