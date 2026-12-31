import SwiftUI

extension Color {
    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        func ui(_ h: UInt32) -> UIColor {
            UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }

    static let page = pair(0xF0EFF5, 0x1A1626)
    static let surface = pair(0xFFFFFF, 0x251F35)
    static let ink = pair(0x251F35, 0xF1EEF8)
    static let soft = pair(0x665F78, 0xAAA2BF)
    static let rule = pair(0xDCD8E6, 0x3B3350)
    static let both = pair(0xECDFF2, 0x3C2A4A)
    static let warning = pair(0xA92C2C, 0xFF9A9A)

    /// Each person keeps one color everywhere.
    static func person(_ slot: Int) -> Color { slot == 0 ? pair(0xF0714F, 0xFF8A6A) : pair(0x5B7FE8, 0x82A0FF) }
    static func tint(_ slot: Int) -> Color { slot == 0 ? pair(0xFDE6DF, 0x43282A) : pair(0xE1E8FC, 0x28304F) }
}

struct MainButton: ButtonStyle {
    var quiet = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 16)
            .foregroundStyle(quiet ? Color.ink : Color.page)
            .background(quiet ? Color.clear : Color.ink, in: .rect(cornerRadius: 16))
            .overlay { if quiet { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.rule, lineWidth: 1.5) } }
            .contentShape(.rect(cornerRadius: 16))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.5)
    }
}

extension ButtonStyle where Self == MainButton {
    static var main: MainButton { MainButton() }
    static var quiet: MainButton { MainButton(quiet: true) }
}

/// Two circles, one per person. Outlined until that person shares, overlapping once they've been brought together.
struct Pair: View {
    var near: Double
    var on: [Bool] = [true, true]
    var size: CGFloat = 88
    var busy = false
    @State private var drift = false
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .leading) {
            circle(0)
            circle(1)
                .offset(x: size * (1.3 - 0.86 * (busy && drift ? 0.95 : near)))
                .blendMode(scheme == .dark ? .screen : .multiply)
        }
        .frame(width: size * 2.3, height: size, alignment: .leading)
        .compositingGroup()
        .animation(still ? nil : .spring(duration: 0.9), value: near)
        .animation(busy && !still ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true) : .default, value: drift)
        .onAppear { drift = busy && !still }
        .onChange(of: busy) { drift = busy && !still }
        .accessibilityHidden(true)
    }

    private func circle(_ slot: Int) -> some View {
        Group {
            if on[slot] { Circle().fill(Color.person(slot)) } else { Circle().strokeBorder(Color.soft.opacity(0.5), lineWidth: 2) }
        }
        .frame(width: size, height: size)
    }
}

extension Pair {
    init(moment m: Moment, slot: Int, size: CGFloat = 88) {
        let mine = [.waiting, .building, .read].contains(m.step)
        let theirs = m.partner.approved || m.step == .read
        let on = slot == 0 ? [mine, theirs] : [theirs, mine]
        self.init(near: m.step == .read ? 1 : mine && theirs ? 0.5 : mine || theirs ? 0.15 : 0, on: on, size: size,
                  busy: m.step == .reflecting || m.step == .building)
    }
}

/// The shared page shape: one scrolling column on the page color.
struct Page<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) { content }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.page)
        .foregroundStyle(Color.ink)
    }
}

extension View {
    func panel(_ color: Color = .surface) -> some View {
        padding(20).frame(maxWidth: .infinity, alignment: .leading).background(color, in: .rect(cornerRadius: 20))
    }
}

struct Passage: View {
    var title: String
    var text: String

    init(_ title: String, _ text: String) {
        self.title = title
        self.text = text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text(text).textSelection(.enabled)
        }
    }
}

/// A labeled text box that grows as you type.
struct Field: View {
    var label: String
    var hint: String?
    @Binding var text: String
    var lines: ClosedRange<Int> = 1...1

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.headline).accessibilityHidden(true)
            if let hint { Text(hint).font(.subheadline).foregroundStyle(Color.soft) }
            TextField("", text: $text, axis: lines.upperBound > 1 ? .vertical : .horizontal)
                .lineLimit(lines)
                .padding(14)
                .background(Color.surface, in: .rect(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.rule, lineWidth: 1.5) }
                .padding(.top, 4)
                .accessibilityLabel(label)
                .accessibilityIdentifier(label)
        }
    }
}

struct ErrorText: View {
    var message: String?
    var body: some View {
        if let message { Text(message).fontWeight(.medium).foregroundStyle(Color.warning) }
    }
}
