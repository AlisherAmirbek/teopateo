import SwiftUI
import UIKit

// Building blocks for the onboarding flow in OnboardingView: the answer inputs on
// question sheets and the full-screen "payoff" pages between them.

// MARK: - Shared pieces

extension Font {
    /// Question titles on the sheet.
    static let onboardingQuestion = rounded(.title, weight: .heavy)
}

/// Fades a view up into place once, after `delay`. Static under Reduce Motion.
struct RiseIn: ViewModifier {
    var delay: Double = 0
    var distance: CGFloat = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : distance)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.5).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func riseIn(_ delay: Double = 0, distance: CGFloat = 14) -> some View {
        modifier(RiseIn(delay: delay, distance: distance))
    }
}

/// A primary pill drawn in the reverse colors, for cocoa pages.
struct InvertedPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var symbol = "arrow.right"

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        HStack(spacing: Spacing.sm) {
            configuration.label
                .font(.quitHeadline)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: symbol)
                .font(.system(size: IconSize.buttonGlyph, weight: .semibold))
                .accessibilityHidden(true)
        }
        .foregroundColor(QuitTheme.cocoa)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.smd)
        .frame(minHeight: 52)
        .background(QuitTheme.onCocoa, in: shape)
        .contentShape(shape)
        .opacity(isEnabled ? (configuration.isPressed ? 0.84 : 1) : 0.35)
        .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A selectable surface shared by every onboarding choice: paper when idle, cocoa when picked.
struct OnboardingChoiceStyle: ViewModifier {
    let isSelected: Bool
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .foregroundColor(isSelected ? QuitTheme.onCocoa : QuitTheme.ink)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isSelected ? QuitTheme.cocoa : QuitTheme.paper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? Color.clear : QuitTheme.line, lineWidth: 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

extension View {
    func onboardingChoice(_ isSelected: Bool, cornerRadius: CGFloat = 16) -> some View {
        modifier(OnboardingChoiceStyle(isSelected: isSelected, cornerRadius: cornerRadius))
    }

    /// Accessibility for a selectable onboarding control.
    func onboardingSelectable(_ label: String, isSelected: Bool, identifier: String) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.string(label))
            .accessibilityValue(L10n.selectedState(isSelected))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityIdentifier(identifier)
    }
}

/// Lays children left to right and wraps them onto new lines (iOS 15 friendly).
struct WrapStack<Item: Hashable, Cell: View>: View {
    let items: [Item]
    var spacing: CGFloat = 8
    @ViewBuilder let cell: (Item) -> Cell
    @State private var height: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            content(width: geo.size.width)
        }
        .frame(height: height)
    }

    private func content(width: CGFloat) -> some View {
        var x: CGFloat = 0
        var y: CGFloat = 0
        return ZStack(alignment: .topLeading) {
            ForEach(items, id: \.self) { item in
                cell(item)
                    .alignmentGuide(.leading) { d in
                        if x + d.width > width, x > 0 {
                            x = 0
                            y -= d.height + spacing
                        }
                        let result = -x
                        if item == items.last { x = 0 } else { x += d.width + spacing }
                        return result
                    }
                    .alignmentGuide(.top) { _ in
                        let result = y
                        if item == items.last { y = 0 }
                        return result
                    }
            }
        }
        .background(GeometryReader { inner in
            Color.clear.preference(key: WrapHeightKey.self, value: inner.size.height)
        })
        .onPreferenceChange(WrapHeightKey.self) { height = $0 }
    }
}

private struct WrapHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A number that counts toward its value when animated.
struct CountingText: View, Animatable {
    var value: Double
    let format: (Double) -> String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(value))
    }
}

/// Counts from zero up to `target` once on appear.
struct CountUp: View {
    let target: Double
    var delay: Double = 0.25
    var duration: Double = 1.7
    let format: (Double) -> String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current: Double = 0

    var body: some View {
        CountingText(value: reduceMotion ? target : current, format: format)
            .accessibilityLabel(format(target))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: duration).delay(delay)) { current = target }
            }
    }
}

// MARK: - Inputs

struct OnboardingStatusPath: View {
    let selection: QuitStatus?
    let onPick: (QuitStatus) -> Void

    private let stops: [(QuitStatus, String)] = [
        (.thinkingAboutIt, "Just exploring for now"),
        (.cuttingDown, "Smoking less already"),
        (.readyToQuit, "I want a quit day"),
        (.alreadyQuit, "Help me stay stopped")
    ]

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                let isOn = selection == stop.0
                Button { onPick(stop.0) } label: {
                    HStack(spacing: 14) {
                        Circle()
                            .strokeBorder(isOn ? QuitTheme.onCocoa : QuitTheme.faint, lineWidth: 3)
                            .background(Circle().fill(isOn ? QuitTheme.onCocoa : QuitTheme.background))
                            .frame(width: 22, height: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L10n.key(stop.0.title)).font(.quitHeadline)
                            Text(L10n.key(stop.1)).font(.quitCaptionRegular).opacity(0.72)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .frame(minHeight: 56)
                    .onboardingChoice(isOn)
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .onboardingSelectable(stop.0.title, isSelected: isOn, identifier: "onboarding-choice-\(stop.0.title)")
                .riseIn(0.12 + Double(index) * 0.045)
            }
        }
        .background(alignment: .leading) {
            // The dotted path joining the stops.
            Path { p in
                p.move(to: CGPoint(x: 26, y: 30))
                p.addLine(to: CGPoint(x: 26, y: 4 * 64 - 30))
            }
            .stroke(QuitTheme.faint, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 5]))
        }
    }
}

struct OnboardingAmountPicker: View {
    @Binding var value: Double

    private var count: Int { Int(value.rounded()) }

    private var word: String {
        switch count {
        case ...5: return "A few"
        case ...12: return "About half a pack"
        case ...17: return "Most of a pack"
        case ...22: return "About a pack"
        case ...35: return "More than a pack"
        default: return "Two packs or more"
        }
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(count)")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(QuitTheme.ink)
                Text("cigarettes a day")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityHidden(true)
            Text(L10n.key(word))
                .font(.quitSubheadBold)
                .foregroundColor(QuitTheme.muted)
                .accessibilityHidden(true)

            Slider(value: $value, in: 1...40, step: 1)
                .tint(QuitTheme.cocoa)
                .accessibilityLabel(L10n.string("Cigarettes a day"))
                .accessibilityValue("\(count)")
                .accessibilityIdentifier("onboarding-amount-slider")
                .onChange(of: count) { _ in Haptics.selection() }

            HStack(spacing: 10) {
                ForEach(0..<(count > 20 ? 2 : 1), id: \.self) { pack in
                    CigarettePack(lit: min(20, max(0, count - pack * 20)))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: count > 20)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .riseIn(0.12)
    }
}

/// An open flip-top pack seen from the front: filters poke out of the top, and
/// sticks slide down into the pack as the count drops.
private struct CigarettePack: View {
    let lit: Int

    private let width: CGFloat = 112
    private let bodyHeight: CGFloat = 136  // taller than wide, like a real pack
    private let stick: CGFloat = 8.6
    private let gap: CGFloat = 2
    private static let cork = Color(red: 0.88, green: 0.62, blue: 0.36)

    var body: some View {
        let ink = QuitTheme.cocoa
        ZStack(alignment: .top) {
            Ellipse()  // soft ground shadow
                .fill(Color.black.opacity(0.12))
                .frame(width: width * 0.9, height: 10)
                .offset(y: 50 + bodyHeight - 4)
            RoundedRectangle(cornerRadius: 7)  // the open lid, flipped back behind the sticks
                .fill(SceneColor.duskSun.opacity(0.75))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(ink, lineWidth: 2))
                .frame(width: width - 8, height: 70)
                .offset(y: 4)
            Rectangle()  // the dark opening of the pack
                .fill(ink.opacity(0.9))
                .frame(width: width - 10, height: 14)
                .offset(y: 40)
            sticks(row: 1, top: 2, height: 62, shift: (stick + gap) / 4)
            sticks(row: 0, top: 14, height: 56, shift: -(stick + gap) / 4)
            RoundedRectangle(cornerRadius: 9)
                .fill(SceneColor.duskSun)
                .overlay(LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.1)], startPoint: .leading, endPoint: .trailing))
                .overlay(
                    VStack(spacing: 8) {
                        Rectangle().fill(QuitTheme.paper).frame(height: 16)
                            .overlay(Rectangle().fill(ink).frame(height: 1.5), alignment: .top)
                            .overlay(Rectangle().fill(ink).frame(height: 1.5), alignment: .bottom)
                        Capsule().fill(QuitTheme.paper.opacity(0.55)).frame(width: 40, height: 5)
                        Spacer(minLength: 0)
                        Rectangle().fill(QuitTheme.paper.opacity(0.35)).frame(height: 6)
                            .padding(.bottom, 16)
                    }
                    .padding(.top, 20),
                    alignment: .top
                )
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(ink, lineWidth: 2.5))
                .frame(width: width, height: bodyHeight)
                .offset(y: 50)
        }
        .frame(width: width, height: 50 + bodyHeight + 8, alignment: .top)
        .compositingGroup()  // fade as one picture, so hidden sticks never show through
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: lit)
    }

    /// Rows fill alternately (front, back, front…) so a half pack looks evenly thinned.
    private func sticks(row: Int, top: CGFloat, height: CGFloat, shift: CGFloat) -> some View {
        HStack(spacing: gap) {
            ForEach(0..<10, id: \.self) { k in
                let i = k * 2 + row
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(LinearGradient(stops: [
                        .init(color: Self.cork, location: 0),
                        .init(color: Self.cork, location: 0.34),
                        .init(color: .white, location: 0.34)
                    ], startPoint: .top, endPoint: .bottom))
                    .overlay(Rectangle().fill(QuitTheme.cocoa.opacity(0.45)).frame(height: 1.5).offset(y: height * 0.34), alignment: .top)  // filter seam
                    .overlay(RoundedRectangle(cornerRadius: 2.5).strokeBorder(QuitTheme.cocoa, lineWidth: 1.5))
                    .frame(width: stick, height: height)
                    .offset(y: i < lit ? 0 : height)  // unlit sticks sit down inside the pack
            }
        }
        .offset(x: shift, y: top)
    }
}

struct OnboardingReasonTiles: View {
    let cards: [(label: String, text: String)]
    let selected: Set<String>
    let usingCustom: Bool
    let onPick: (String) -> Void
    let onCustom: () -> Void

    private let icons = ["heart", "person.2", "dollarsign.circle", "safari"]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.sm), GridItem(.flexible(), spacing: Spacing.sm)], spacing: Spacing.sm) {
            ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                let isOn = selected.contains(card.text)
                Button { onPick(card.text) } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: icons[index % icons.count])
                            .font(.system(size: 22, weight: .semibold))
                        Spacer(minLength: 0)
                        Text(L10n.key(card.label)).font(.quitHeadline).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
                    .padding(14)
                    .onboardingChoice(isOn)
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .onboardingSelectable(card.label, isSelected: isOn, identifier: "onboarding-choice-\(card.label)")
                .riseIn(0.12 + Double(index) * 0.045)
            }
        }
        Button(action: onCustom) {
            HStack(spacing: 12) {
                Image(systemName: "pencil").font(.system(size: 20, weight: .semibold))
                Text(L10n.key("Something else")).font(.quitHeadline)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 52)
            .onboardingChoice(usingCustom)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .onboardingSelectable("Something else", isSelected: usingCustom, identifier: "onboarding-choice-Something else")
        .riseIn(0.3)
    }
}

/// Craving times on a rail that runs from morning (sun) to night (cocoa).
struct OnboardingDayRail: View {
    let items: [String]
    @Binding var selected: Set<String>

    private let hints = ["Morning": "wake-up", "After coffee": "8 am", "After meals": "1 pm", "Work breaks": "3 pm", "Driving": "commute", "Evening": "7 pm", "Before bed": "11 pm"]

    var body: some View {
        VStack(spacing: 5) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let isOn = selected.contains(item)
                HStack(spacing: 14) {
                    Circle()
                        .strokeBorder(isOn ? QuitTheme.cocoa : QuitTheme.faint, lineWidth: 3)
                        .background(Circle().fill(isOn ? QuitTheme.cocoa : QuitTheme.background))
                        .frame(width: 13, height: 13)
                        .scaleEffect(isOn ? 1.15 : 1)
                    Button { toggle(item) } label: {
                        HStack(spacing: 10) {
                            Text(L10n.key(item)).font(.quitChoice)
                            Spacer(minLength: 0)
                            if let hint = hints[item] {
                                Text(L10n.key(hint)).font(.quitCaption).opacity(0.6)
                            }
                            checkmark(isOn)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 42)
                        .onboardingChoice(isOn, cornerRadius: 13)
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .onboardingSelectable(item, isSelected: isOn, identifier: "tag-\(item)")
                }
                .riseIn(0.12 + Double(index) * 0.04)
            }
        }
        .background(alignment: .leading) {
            LinearGradient(colors: [SceneColor.sun, QuitTheme.cocoa], startPoint: .top, endPoint: .bottom)
                .frame(width: 4)
                .clipShape(Capsule())
                .padding(.vertical, 18)
                .padding(.leading, 4.5)
        }
    }

    private func toggle(_ item: String) {
        Haptics.selection()
        if selected.contains(item) { selected.remove(item) } else { selected.insert(item) }
    }
}

func checkmark(_ isOn: Bool) -> some View {
    RoundedRectangle(cornerRadius: 7, style: .continuous)
        .strokeBorder(isOn ? QuitTheme.onCocoa : QuitTheme.faint, lineWidth: 2)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(isOn ? QuitTheme.onCocoa : Color.clear))
        .overlay(
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .heavy))
                .foregroundColor(QuitTheme.cocoa)
                .opacity(isOn ? 1 : 0)
        )
        .frame(width: 22, height: 22)
}

/// Places and people as a wrapping chip cloud; the plus turns into a cross when picked.
struct OnboardingChipCloud: View {
    let items: [String]
    @Binding var selected: Set<String>

    var body: some View {
        WrapStack(items: items, spacing: Spacing.sm) { item in
            let isOn = selected.contains(item)
            Button {
                Haptics.selection()
                if isOn { selected.remove(item) } else { selected.insert(item) }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .heavy))
                        .rotationEffect(.degrees(isOn ? 135 : 0))
                    Text(L10n.key(item)).font(.quitChoice)
                }
                .padding(.leading, 13)
                .padding(.trailing, 16)
                .frame(minHeight: 44)
                .onboardingChoice(isOn, cornerRadius: 22)
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isOn)
            .onboardingSelectable(item, isSelected: isOn, identifier: "tag-\(item)")
        }
        .riseIn(0.12)
    }
}

/// Feelings as bubbles of different sizes that swell when picked.
struct OnboardingFeelingBubbles: View {
    let items: [String]
    @Binding var selected: Set<String>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popped = false

    /// Hand-placed centers and diameters as fractions of the width, so the cloud looks loose
    /// without bubbles overlapping. shortcut: tuned for the six emotional triggers; extra items reuse slots.
    private static let slots: [(x: CGFloat, y: CGFloat, d: CGFloat)] = [
        (0.24, 0.23, 0.40), (0.66, 0.12, 0.22), (0.84, 0.40, 0.28),
        (0.53, 0.50, 0.30), (0.20, 0.77, 0.30), (0.70, 0.82, 0.30)
    ]
    private static let aspect: CGFloat = 0.92
    private static let tints: [String: Color] = [
        "Stress": SceneColor.moodPlum, "Anger": SceneColor.moodBrick, "Anxiety": SceneColor.moodSlate,
        "Loneliness": SceneColor.moodStorm, "Boredom": SceneColor.moodAsh, "Celebration": SceneColor.moodOchre
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ForEach(items.indices, id: \.self) { i in
                let slot = Self.slots[i % Self.slots.count]
                bubble(i, diameter: slot.d * w)
                    .position(x: slot.x * w, y: slot.y * w * Self.aspect + CGFloat(i / Self.slots.count) * w * Self.aspect)
            }
        }
        .aspectRatio(1 / (Self.aspect * CGFloat((items.count + Self.slots.count - 1) / Self.slots.count)), contentMode: .fit)
        .frame(maxWidth: 420)
        .padding(.vertical, 8)  // room for the bob and the selected scale-up
        .frame(maxWidth: .infinity)
        .onAppear {
            guard !reduceMotion else { popped = true; return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.15)) { popped = true }
        }
    }

    private func bubble(_ i: Int, diameter d: CGFloat) -> some View {
        let item = items[i]
        let isOn = selected.contains(item)
        return Button {
            Haptics.selection()
            if isOn { selected.remove(item) } else { selected.insert(item) }
        } label: {
            let tint = Self.tints[item] ?? SceneColor.moodStorm
            Text(L10n.key(item))
                .font(.quitHeadline)
                .foregroundColor(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(width: d, height: d)
                .background(
                    Circle()
                        .fill(tint)
                        .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center)))
                )
                .overlay(Circle().strokeBorder(isOn ? QuitTheme.ink : Color.white.opacity(0.2), lineWidth: isOn ? 4 : 1.5))
                .overlay(alignment: .topTrailing) {
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.heavy))
                            .foregroundColor(QuitTheme.paper)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(QuitTheme.ink))
                            .offset(x: -d * 0.1, y: d * 0.1)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .shadow(color: tint.opacity(0.4), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .scaleEffect(popped ? (isOn ? 1.07 : 1) : 0.4)
        .opacity(popped ? 1 : 0)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isOn)
        .modifier(BubbleFloat(index: i, enabled: !reduceMotion))
        .onboardingSelectable(item, isSelected: isOn, identifier: "tag-\(item)")
    }
}

/// A slow, out-of-phase bob so the bubbles drift like they're floating.
private struct BubbleFloat: ViewModifier {
    let index: Int
    let enabled: Bool
    @State private var up = false

    func body(content: Content) -> some View {
        let dy: CGFloat = index.isMultiple(of: 2) ? 4 : -4
        content
            .offset(x: up ? dy * 0.5 : 0, y: up ? dy : -dy)
            .onAppear {
                guard enabled else { return }
                withAnimation(.easeInOut(duration: 2.4 + Double(index % 4) * 0.45).repeatForever(autoreverses: true).delay(Double(index) * 0.17)) { up = true }
            }
    }
}

struct OnboardingSwapTiles: View {
    let items: [String]
    @Binding var selected: Set<String>

    static let icons: [String: String] = [
        "Drink water": "drop",
        "Walk": "figure.walk",
        "Breathing": "wind",
        "Chewing gum": "capsule",
        "Brush teeth": "sparkles",
        "Message someone": "message",
        "Journal": "book.closed",
        "Short task": "checkmark.square"
    ]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.sm), GridItem(.flexible(), spacing: Spacing.sm)], spacing: Spacing.sm) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let isOn = selected.contains(item)
                Button {
                    Haptics.selection()
                    if isOn { selected.remove(item) } else { selected.insert(item) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: Self.icons[item] ?? "circle")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 22)
                        Text(L10n.key(item))
                            .font(.quitSubheadBold)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .onboardingChoice(isOn)
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .onboardingSelectable(item, isSelected: isOn, identifier: "tag-\(item)")
                .riseIn(0.12 + Double(index) * 0.04)
            }
        }
    }
}

/// The next two weeks as a calendar grid (locale week start), plus a way to pick any other date.
struct OnboardingDayStrip: View {
    let selectedDate: Date?
    let onPick: (Date, Int) -> Void

    private let calendar = Calendar.current
    private var today: Date { calendar.startOfDay(for: Date()) }

    /// Days offset from today: from the start of tomorrow's week through two weeks ahead, padded to full rows.
    /// Starting at tomorrow's week (not today's) avoids a whole row of past days when today ends the week.
    private var offsets: [Int?] {
        let lead = (calendar.component(.weekday, from: day(1)) - calendar.firstWeekday + 7) % 7
        let days: [Int?] = Array((1 - lead)...14)
        return days + Array(repeating: nil, count: (7 - days.count % 7) % 7)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    private var monthTitle: String {
        let first = day(1).formatted(.dateTime.month(.wide))
        let last = day(14).formatted(.dateTime.month(.wide))
        return first == last ? first : "\(first) – \(last)"
    }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: today) ?? today
    }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        VStack(alignment: .leading, spacing: 10) {
            Text(monthTitle)
                .font(.quitSubheadBold)
                .foregroundColor(QuitTheme.ink)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.quitCaption)
                        .foregroundColor(QuitTheme.muted)
                        .frame(maxWidth: .infinity)
                }
                ForEach(Array(offsets.enumerated()), id: \.offset) { index, offset in
                    cell(offset)
                        .riseIn(0.12 + Double(index / 7) * 0.06)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(QuitTheme.paper))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(QuitTheme.line, lineWidth: 1.5))
    }

    @ViewBuilder
    private func cell(_ offset: Int?) -> some View {
        if let offset, offset >= 1 {
            let date = day(offset)
            let isOn = selectedDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
            Button { onPick(date, offset) } label: {
                Text(date.formatted(.dateTime.day()))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .foregroundColor(isOn ? QuitTheme.onCocoa : QuitTheme.ink)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(isOn ? QuitTheme.cocoa : Color.clear))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .onboardingSelectable(date.formatted(date: .complete, time: .omitted), isSelected: isOn, identifier: "onboarding-quit-day-\(offset)")
        } else if let offset {
            // today and the days before it: context only, not pickable
            Text(day(offset).formatted(.dateTime.day()))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(QuitTheme.faint)
                .frame(maxWidth: .infinity, minHeight: 42)
                .overlay(alignment: .bottom) {
                    if offset == 0 { Circle().fill(QuitTheme.faint).frame(width: 4, height: 4).padding(.bottom, 5) }
                }
                .accessibilityHidden(true)
        } else {
            Color.clear.frame(height: 42).accessibilityHidden(true)
        }
    }
}

/// Cold turkey vs taper, each with a small chart that draws itself.
struct OnboardingApproachCards: View {
    let selection: QuitApproachPreference?
    let onPick: (QuitApproachPreference) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            card(.coldTurkey, title: "Cold turkey", detail: "Stop completely on your quit day.", points: [(4, 8), (42, 8), (42, 44), (76, 44)])
            card(.taper, title: "Taper", detail: "Cut down step by step first.", points: [(4, 8), (20, 8), (20, 20), (38, 20), (38, 32), (56, 32), (56, 44), (76, 44)])
        }
        .onAppear {
            guard !reduceMotion else { drawn = 1; return }
            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.1).delay(0.4)) { drawn = 1 }
        }
    }

    private func card(_ value: QuitApproachPreference, title: String, detail: String, points: [(CGFloat, CGFloat)]) -> some View {
        let isOn = selection == value
        return Button { onPick(value) } label: {
            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { geo in
                    Path { p in
                        let sx = geo.size.width / 80, sy = geo.size.height / 50
                        p.move(to: CGPoint(x: points[0].0 * sx, y: points[0].1 * sy))
                        points.dropFirst().forEach { p.addLine(to: CGPoint(x: $0.0 * sx, y: $0.1 * sy)) }
                    }
                    .trim(from: 0, to: drawn)
                    .stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                }
                .frame(height: 64)
                .padding(.bottom, 6)
                Text(L10n.key(title)).font(.quitHeadline)
                Text(L10n.key(detail)).font(.quitCaptionRegular).opacity(0.72).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
            .onboardingChoice(isOn)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .onboardingSelectable(title, isSelected: isOn, identifier: "onboarding-choice-\(title)")
        .riseIn(value == .coldTurkey ? 0.12 : 0.18)
    }
}

/// Ten rising bars: tapping one fills everything up to it.
struct OnboardingConfidenceBars: View {
    let value: Int?
    let onPick: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    static func word(_ value: Int?) -> String {
        guard let value else { return "Tap a bar" }
        switch value {
        case ...2: return "Not yet"
        case ...4: return "A little"
        case ...6: return "Somewhat"
        case ...8: return "Pretty confident"
        default: return "Very confident"
        }
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            Text(L10n.key(Self.word(value)))
                .font(.rounded(.title3, weight: .heavy))
                .foregroundColor(QuitTheme.ink)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(1...10, id: \.self) { n in
                    let isOn = (value ?? 0) >= n
                    Button { onPick(n) } label: {
                        Text("\(n)")
                            .font(.quitCaption)
                            .frame(maxWidth: .infinity)
                            .frame(height: 132 * (0.22 + CGFloat(n - 1) * 0.086), alignment: .bottom)
                            .padding(.bottom, 6)
                            .onboardingChoice(isOn, cornerRadius: 10)
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .scaleEffect(x: 1, y: grown ? 1 : 0.01, anchor: .bottom)
                    .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.7).delay(0.15 + Double(n) * 0.04), value: grown)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.string("Confidence \(n) of 10"))
                    .accessibilityValue(L10n.selectedState(value == n))
                    .accessibilityAddTraits(value == n ? [.isButton, .isSelected] : .isButton)
                    .accessibilityIdentifier("onboarding-confidence-\(n)")
                }
            }
            .frame(height: 132, alignment: .bottom)
        }
        .onAppear { grown = true }
    }
}

// MARK: - Payoff pages

/// Full-screen page between questions: its own color field, scrolling content and a footer.
struct OnboardingPayoffLayout<Content: View, Footer: View>: View {
    let background: Color
    var foreground: Color = QuitTheme.ink
    var centered = false
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    content
                }
                .padding(.horizontal, 24)
                .padding(.top, 70)
                .padding(.bottom, 12)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            footer
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, 20)
        }
        .foregroundColor(foreground)
        .background(background.ignoresSafeArea())
    }
}

struct OnboardingContinueButton: View {
    var title = "Continue"
    var identifier = "onboarding-interlude-continue"
    var inverted = false
    var enabled = true
    let action: () -> Void

    var body: some View {
        Group {
            if inverted {
                Button(action: action) { Text(L10n.key(title)) }
                    .buttonStyle(InvertedPrimaryButtonStyle())
            } else {
                Button(action: action) { Text(L10n.key(title)) }
                    .buttonStyle(PrimaryActionButtonStyle())
            }
        }
        .disabled(!enabled)
        .accessibilityIdentifier(identifier)
        .frame(maxWidth: .infinity)
    }
}

/// Text that streams in word by word, holding its full size from the start so the layout never jumps.
private struct StreamingText: View {
    let text: String
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownLetters = 0

    var body: some View {
        let count = reduceMotion ? text.count : shownLetters
        // hidden tail keeps line breaks fixed while letters appear
        (Text(text.prefix(count)) + Text(text.dropFirst(count)).foregroundColor(.clear))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .task {
                guard !reduceMotion, shownLetters == 0 else { return }
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                for letter in 1...text.count {
                    shownLetters = letter
                    try? await Task.sleep(nanoseconds: 18_000_000)
                }
            }
    }
}

private struct Kicker: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.quitLabel)
            .textCase(.uppercase)
            .opacity(0.72)
    }
}

/// "Your year of smoking": the yearly cost counting up over one mark per pack.
struct OnboardingCostScreen: View {
    let name: String
    let cigarettesPerDay: Double
    let costPerPack: Double
    let cigarettesPerPack: Int
    let currency: (Double) -> String
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visiblePacks: Double = 0

    private var packs: Int { Int((cigarettesPerDay * 365 / Double(max(cigarettesPerPack, 1))).rounded()) }

    var body: some View {
        OnboardingPayoffLayout(background: QuitTheme.cocoa, foreground: QuitTheme.onCocoa) {
            Kicker(text: name.isEmpty ? L10n.string("Your year of smoking") : "\(L10n.string("Your year of smoking")), \(name)")
                .riseIn()
            VStack(alignment: .leading, spacing: 6) {
                CountUp(target: Double(packs) * costPerPack, format: currency)
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("a year on cigarettes*").font(.quitHeadline).opacity(0.82)
            }
            .riseIn(0.08)
            PackField(count: packs, visible: reduceMotion ? Double(packs) : visiblePacks)
                .frame(height: 230)
                .accessibilityLabel(L10n.string("\(packs) packs a year"))
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeOut(duration: 1.5).delay(0.3)) { visiblePacks = Double(packs) }
                }
            HStack(alignment: .top, spacing: 16) {
                ledger(value: Double(packs), label: "packs a year")
                Rectangle().fill(QuitTheme.onCocoa.opacity(0.3)).frame(width: 1.5)
                ledger(value: cigarettesPerDay.rounded(), label: "times a day a craving decides")
            }
            .padding(.top, 12)
            .overlay(alignment: .top) { Rectangle().fill(QuitTheme.onCocoa).frame(height: 1.5) }
            .riseIn(0.24)
        } footer: {
            VStack(spacing: 14) {
                Text("*Assuming \(currency(costPerPack)) for a pack of \(cigarettesPerPack). You can change it in your plan.")
                    .font(.quitCaptionRegular)
                    .opacity(0.6)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                OnboardingContinueButton(title: "Let's take them back", inverted: true, action: onContinue)
            }
        }
    }

    private func ledger(value: Double, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            CountUp(target: value) { Int($0.rounded()).formatted() }
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .monospacedDigit()
            Text(L10n.key(label)).font(.quitBody.weight(.semibold)).opacity(0.8).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One small mark per pack, filling in as `visible` grows.
private struct PackField: View, Animatable {
    let count: Int
    var visible: Double

    var animatableData: Double {
        get { visible }
        set { visible = newValue }
    }

    var body: some View {
        Canvas { context, size in
            // the biggest mark (1 : 1.45, like a pack) that still fits every pack in the box
            var w: CGFloat = 22, perRow = 1
            while w > 4 {
                perRow = max(1, Int((size.width + w * 0.3) / (w * 1.3)))
                let rows = (count + perRow - 1) / perRow
                if CGFloat(rows) * w * 1.75 - w * 0.3 <= size.height { break }
                w -= 0.5
            }
            let h = w * 1.45, gap = w * 0.3
            let shown = min(count, Int(visible.rounded(.down)))
            for i in 0..<shown {
                let x = CGFloat(i % perRow) * (w + gap)
                let y = CGFloat(i / perRow) * (h + gap)
                let rect = CGRect(x: x, y: y, width: w, height: h)
                context.fill(Path(roundedRect: rect, cornerRadius: max(2, w * 0.22)), with: .color(QuitTheme.onCocoa))
                context.fill(Path(CGRect(x: x, y: y, width: w, height: max(2, h * 0.2))), with: .color(Color.gray.opacity(0.45)))
            }
        }
    }
}

/// Before → after: the old habits get struck out one by one, then the plan rises in.
struct OnboardingShiftScreen: View {
    let name: String
    let reason: String
    let onContinue: () -> Void

    private let now = ["The day bends around the next cigarette", "Cravings decide for you", "A slip feels like starting over"]
    private let next = ["A plan for every risky moment", "10 minutes to let a craving pass", "A slip becomes something to learn from"]

    var body: some View {
        OnboardingPayoffLayout(background: QuitTheme.peach) {
          // tighter than the layout's 18pt so a long name plus a two-line reason still fits one screen
          VStack(alignment: .leading, spacing: 12) {
            Text(name.isEmpty ? L10n.string("Here's the shift we're going for") : "\(L10n.string("Here's the shift we're going for")), \(name)")
                .font(.quitDisplay)
                .lineLimit(3).minimumScaleFactor(0.6)  // long names shrink instead of pushing "Your why" off screen
                .fixedSize(horizontal: false, vertical: true)
                .riseIn()
            VStack(alignment: .leading, spacing: 4) {
                Kicker(text: L10n.string("Now")).padding(.bottom, 8)
                ForEach(Array(now.enumerated()), id: \.offset) { i, line in
                    StruckLine(text: line, delay: 0.7 + Double(i) * 0.38)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black.opacity(0.06)))
            .riseIn(0.08)
            VStack(alignment: .leading, spacing: 6) {
                Kicker(text: L10n.string("With your plan"))
                ForEach(next, id: \.self) { line in
                    Label { Text(L10n.key(line)) } icon: { Image(systemName: "checkmark") }
                        .font(.quitHeadline)
                }
            }
            .foregroundColor(QuitTheme.onCocoa)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(QuitTheme.cocoa))
            .riseIn(1.9, distance: 24)
            // the user's own reason, pinned like a note so it reads as the point of the plan
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "heart.fill")
                    .font(.title3)
                    .foregroundColor(SceneColor.duskSun)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(text: L10n.string("Your why"))
                    Text("“\(reason)”")
                        .font(.quitTitle)
                        .foregroundColor(QuitTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(QuitTheme.paper))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(SceneColor.duskSun, lineWidth: 2))
            .rotationEffect(.degrees(-1.5))
            .accessibilityElement(children: .combine)
            .riseIn(2.1)
            .padding(.bottom, 4)  // room for the tilt
          }
        } footer: {
            OnboardingContinueButton(action: onContinue)
        }
    }
}

/// A line that gets crossed out after `delay`, then fades back.
struct StruckLine: View {
    let text: String
    let delay: Double
    var font: Font = .quitHeadline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var struck = false

    var body: some View {
        // Native strikethrough so wrapped lines are each crossed out.
        Text(L10n.key(text))
            .strikethrough(struck)
            .font(font)
            .fixedSize(horizontal: false, vertical: true)
            .opacity(struck ? 0.55 : 1)
            // sleep, then animate: an animation with .delay holds the line's first layout frame too, so it starts out of place
            .task {
                if reduceMotion { struck = true; return }
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.45)) { struck = true }
            }
            .accessibilityLabel(L10n.string(text))
    }
}

/// A craving drawn as a wave, a dot riding it, and Teo lying at the calm end.
struct OnboardingWaveScreen: View {
    let onContinue: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0
    @State private var start = Date()

    var body: some View {
        OnboardingPayoffLayout(background: QuitTheme.sage) {
            Text("A craving is a wave, not a wall.")
                .font(.quitDisplay)
                .fixedSize(horizontal: false, vertical: true)
                .riseIn()
            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    wave(size, closed: true)  // soft area under the curve
                        .fill(QuitTheme.ink.opacity(0.08))
                        .opacity(Double(drawn))
                    Path { p in  // drop line from the peak to the time axis
                        p.move(to: point(130, 48, size)); p.addLine(to: point(130, 180, size))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
                    .opacity(0.4 * Double(drawn))
                    axes(size)
                        .stroke(style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    ForEach(Self.ticks.indices, id: \.self) { i in
                        let tick = Self.ticks[i]
                        Path { p in
                            p.move(to: point(tick.x, 180, size)); p.addLine(to: point(tick.x, 186, size))
                        }
                        .stroke(lineWidth: 2)
                        Text(tick.label)
                            .font(.quitCaption.weight(.bold))
                            .fixedSize()
                            .position(point(tick.x, 198, size))
                    }
                    Text(L10n.key("minutes"))
                        .font(.quitCaption.weight(.semibold))
                        .opacity(0.8)
                        .fixedSize()
                        .position(point(298, 198, size))
                    Text(L10n.key("Urge"))
                        .font(.quitCaption.weight(.semibold))
                        .opacity(0.8)
                        .fixedSize()
                        .rotationEffect(.degrees(-90))
                        .position(point(18, 100, size))
                    wave(size, closed: false)
                        .trim(from: 0, to: drawn)
                        .stroke(style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    if reduceMotion {
                        dot.position(point(130, 44, size))
                    } else {
                        TimelineView(.animation) { timeline in
                            let elapsed = timeline.date.timeIntervalSince(start) - 2.4
                            if elapsed > 0 && elapsed < 5.5 {
                                let f = CGFloat(min(elapsed / 5, 1))  // one ride along the wave, then fade out where the craving has faded
                                dot.position(wave(size, closed: false).trimmedPath(from: 0, to: max(0.001, f)).currentPoint ?? point(40, 174, size))
                                    .opacity(min(1, (5.5 - elapsed) / 0.5))
                            }
                        }
                    }
                    label("rises", 64, 104, size)
                    label("peaks", 130, 24, size)
                    label("fades", 236, 112, size)
                }
            }
            .aspectRatio(320 / 212, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.string("A craving rises, peaks and fades over about ten minutes"))
            // Teo's note: the explanation types itself out once the wave has drawn
            VStack(alignment: .leading, spacing: 8) {
                Label { Kicker(text: L10n.string("Teo's note")) } icon: {
                    Image(systemName: "pencil.line").font(.quitLabel).opacity(0.72)
                }
                StreamingText(text: L10n.string("Cravings usually rise, peak and fade. TeoPateo is built for those minutes: a timer, a breathing rhythm, and the swap you choose ahead of time."), delay: 0.9)
                    .font(.quitBody.weight(.medium))
            }
            .foregroundColor(QuitTheme.ink)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(QuitTheme.paper))
            .overlay(alignment: .topTrailing) {
                // a strip of tape holding the note on
                RoundedRectangle(cornerRadius: 3)
                    .fill(SceneColor.duskSun.opacity(0.55))
                    .frame(width: 54, height: 18)
                    .rotationEffect(.degrees(12))
                    .offset(x: -18, y: -8)
                    .accessibilityHidden(true)
            }
            .rotationEffect(.degrees(-1))
            .riseIn(0.3)
        } footer: {
            OnboardingContinueButton(action: onContinue)
        }
        .onAppear {
            start = Date()
            if reduceMotion { drawn = 1; return }
            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 2.2).delay(0.25)) { drawn = 1 }
        }
    }

    private var dot: some View {
        Circle()
            .fill(SceneColor.sun)
            .frame(width: 18, height: 18)
            .overlay(Circle().strokeBorder(QuitTheme.paper, lineWidth: 3))
    }

    /// Time ticks on the x-axis: 0, 5 and 10 minutes, 22 points per minute from x = 40.
    private static let ticks: [(x: CGFloat, label: String)] = [(40, "0"), (150, "5"), (260, "10")]

    private func point(_ x: CGFloat, _ y: CGFloat, _ size: CGSize) -> CGPoint {
        CGPoint(x: x / 320 * size.width, y: y / 212 * size.height)
    }

    /// Y-axis up the left, x-axis along the bottom, each ending in an arrowhead.
    private func axes(_ size: CGSize) -> Path {
        var p = Path()
        p.move(to: point(34, 12, size)); p.addLine(to: point(34, 180, size)); p.addLine(to: point(316, 180, size))
        p.move(to: point(28, 20, size)); p.addLine(to: point(34, 12, size)); p.addLine(to: point(40, 20, size))
        p.move(to: point(308, 174, size)); p.addLine(to: point(316, 180, size)); p.addLine(to: point(308, 186, size))
        return p
    }

    private func wave(_ size: CGSize, closed: Bool) -> Path {
        var p = Path()
        p.move(to: point(40, 176, size))
        p.addCurve(to: point(130, 44, size), control1: point(82, 174, size), control2: point(96, 46, size))
        p.addCurve(to: point(250, 172, size), control1: point(168, 42, size), control2: point(200, 160, size))
        p.addCurve(to: point(304, 176, size), control1: point(274, 180, size), control2: point(288, 176, size))
        if closed {
            p.addLine(to: point(304, 180, size)); p.addLine(to: point(40, 180, size)); p.closeSubpath()
        }
        return p
    }

    private func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGSize) -> some View {
        Text(L10n.key(text))
            .font(.quitHeadline)
            .fixedSize()
            .position(point(x, y, size))
    }
}

/// "Does this sound like you?": a deck of statements to swipe right (yes) or left (no), or answer with buttons.
struct OnboardingRelateScreen: View {
    let statements: [String]
    let onAnswer: (_ index: Int, _ yes: Bool) -> Void
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var drag: CGFloat = 0
    @State private var dealt = false
    @State private var decided: Bool?

    var body: some View {
        let remaining = statements.count - index
        OnboardingPayoffLayout(background: SceneColor.oat) {
            HStack {
                Kicker(text: L10n.string("Does this sound like you?"))
                Spacer()
                Text("\(min(index + 1, statements.count))/\(statements.count)")
                    .font(.quitLabel.monospacedDigit())
                    .foregroundColor(QuitTheme.muted)
                    .accessibilityLabel(Text("Statement \(min(index + 1, statements.count)) of \(statements.count)"))
            }
            ZStack {
                if remaining > 2 { card.rotationEffect(.degrees(5)).offset(y: 18).opacity(0.5) }
                if remaining > 1 { card.rotationEffect(.degrees(-4)).offset(y: 10).opacity(0.75) }
                if index < statements.count { topCard(statements[index]).id(index).transition(.scale(scale: 0.95).combined(with: .opacity)) }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: remaining)
            .frame(height: 300)
            .overlay(sticker(symbol: "cup.and.saucer.fill", tint: SceneColor.duskSun, size: 58, angle: 12, delay: 0.55).offset(x: 12, y: 22), alignment: .bottomTrailing)
            .padding(.top, 4)
        } footer: {
            HStack(spacing: 10) {
                Button { answer(false) } label: {
                    Text("Not really").font(.quitHeadline).padding(.horizontal, 24).frame(minHeight: 52)
                        .overlay(Capsule().strokeBorder(QuitTheme.ink, lineWidth: 2))
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .accessibilityIdentifier("onboarding-relate-no")
                Button { answer(true) } label: { Text("That's me") }
                    .buttonStyle(PrimaryActionButtonStyle(symbol: "checkmark"))
                    .accessibilityIdentifier("onboarding-relate-yes")
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            if reduceMotion { dealt = true; return }
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.55).delay(0.15)) { dealt = true }
        }
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(QuitTheme.paper)
            .shadow(color: .black.opacity(0.1), radius: 15, y: 12)
    }

    private func topCard(_ statement: String) -> some View {
        let lean: Bool? = drag > 40 ? true : (drag < -40 ? false : nil)
        let flyX: CGFloat = decided == nil ? drag : (decided == true ? 460 : -460)
        return ZStack(alignment: .topLeading) {
            card
            VStack(alignment: .leading, spacing: 0) {
                Text("“")
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                    .foregroundColor(SceneColor.sun)
                    .frame(height: 40, alignment: .top)
                    .padding(.bottom, 16)  // breathing room between the mark and the statement
                Text(L10n.key(statement))
                    .font(.rounded(.title, weight: .heavy))
                    .foregroundColor(QuitTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text("Swipe right if it's you, left if not")
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.faint)
            }
            .padding(24)
            stamp("That's me", color: SceneColor.leaf, angle: -10).opacity(lean == true || decided == true ? 1 : 0)
                .padding(20)
            stamp("Not really", color: QuitTheme.danger, angle: 10).opacity(lean == false || decided == false ? 1 : 0)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .offset(x: flyX, y: dealt ? 0 : 40)
        .rotationEffect(.degrees(Double(flyX) / 16))
        .opacity(dealt ? 1 : 0)
        .gesture(
            DragGesture()
                .onChanged { drag = $0.translation.width }
                .onEnded { value in
                    if value.translation.width > 90 { answer(true) } else if value.translation.width < -90 { answer(false) } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { drag = 0 }
                    }
                }
        )
        .accessibilityElement(children: .combine)
    }

    /// A die-cut sticker: solid color, white edge, slight tilt, popping in after the card lands.
    private func sticker(symbol: String, tint: Color, size: CGFloat, angle: Double, delay: Double) -> some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .bold))
            .frame(width: size, height: size)
            .background(Circle().fill(tint))
            .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
        .foregroundColor(.white)
        .shadow(color: .black.opacity(0.14), radius: 5, y: 3)
        .rotationEffect(.degrees(angle))
        .scaleEffect(dealt ? 1 : 0.3)
        .opacity(dealt ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.55).delay(delay), value: dealt)
        .accessibilityHidden(true)
    }

    private func stamp(_ text: String, color: Color, angle: Double) -> some View {
        Text(L10n.key(text))
            .font(.quitHeadline)
            .textCase(.uppercase)
            .foregroundColor(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(color, lineWidth: 3))
            .rotationEffect(.degrees(angle))
            .accessibilityHidden(true)
    }

    private func answer(_ yes: Bool) {
        guard decided == nil, index < statements.count else { return }
        Haptics.selection()
        withAnimation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.35)) { decided = yes }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.32)) {
            onAnswer(index, yes)
            if index + 1 >= statements.count { onFinished(); return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                index += 1
                drag = 0
                decided = nil
            }
        }
    }
}

/// Each trigger gets crossed out, then the swap that answers it rises in.
struct OnboardingCoveredScreen: View {
    let name: String
    let pairs: [(trigger: String, swap: String)]
    let onContinue: () -> Void

    var body: some View {
        OnboardingPayoffLayout(background: QuitTheme.sage) {
            Text(name.isEmpty ? L10n.string("I'll be ready for these") : "\(L10n.string("I'll be ready for these")), \(name)")
                .font(.quitDisplay)
                .fixedSize(horizontal: false, vertical: true)
                .riseIn()
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(pairs.enumerated()), id: \.offset) { i, pair in
                    let delay = 0.5 + Double(i) * 0.26
                    // trigger and icon share the top row so the swap gets the full card width right below
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 6) {
                            StruckLine(text: pair.trigger, delay: delay, font: .quitSubheadBold)
                                .foregroundColor(QuitTheme.muted)
                            Spacer(minLength: 0)
                            Image(systemName: OnboardingSwapTiles.icons[pair.swap] ?? "wind")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(QuitTheme.cocoa)
                                .riseIn(delay + 0.35)
                        }
                        Text(L10n.key(pair.swap))
                            .font(.quitHeadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .riseIn(delay + 0.35)
                    }
                    .foregroundColor(QuitTheme.ink)
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(QuitTheme.paper))
                    .accessibilityElement(children: .combine)
                }
            }
            Text("When one of these comes up, open TeoPateo and we'll get through the next 10 minutes together.")
                .font(.quitBody)
                .opacity(0.82)
                .fixedSize(horizontal: false, vertical: true)
                .riseIn(1.6)
        } footer: {
            OnboardingContinueButton(action: onContinue)
        }
    }
}

/// A ring fills around the percentage while a checklist ticks off. Calls `onFinished` after ~5 s.
struct OnboardingBuildingScreen: View {
    let name: String
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double = 0
    @State private var ticked = 0

    private let lines = ["Reading your reason", "Mapping your triggers", "Lining up your swaps", "Choosing your first-week goal"]

    var body: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 20)
            ZStack {
                Circle().stroke(Color.gray.opacity(0.2), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(QuitTheme.cocoa, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                CountingText(value: progress * 100) { "\(Int($0.rounded()))%" }
                    .font(.system(size: 56, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(QuitTheme.ink)
                    .accessibilityHidden(true)
            }
            .frame(width: 200, height: 200)
            .padding(.bottom, 12)
            Text(name.isEmpty ? L10n.string("Building your quit plan") : String(format: L10n.string("Building %@'s quit plan"), name))
                .font(.rounded(.title2, weight: .heavy))
                .foregroundColor(QuitTheme.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    let done = i < ticked
                    HStack(spacing: 10) {
                        Circle()
                            .strokeBorder(done ? QuitTheme.cocoa : QuitTheme.faint, lineWidth: 2)
                            .background(Circle().fill(done ? QuitTheme.cocoa : Color.clear))
                            .overlay(Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundColor(QuitTheme.onCocoa).opacity(done ? 1 : 0))
                            .frame(width: 20, height: 20)
                            .scaleEffect(done ? 1.1 : 1)
                        Text(L10n.key(line))
                            .font(.quitSubheadBold)
                            .foregroundColor(done ? QuitTheme.ink : QuitTheme.muted)
                    }
                }
            }
            .padding(.top, 4)
            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [SceneColor.morningSkyTop, SceneColor.morningSkyBottom], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .accessibilityIdentifier("onboarding-building")
        .task { await run() }
    }

    private func run() async {
        let duration = reduceMotion ? 0.6 : 4.5
        withAnimation(.linear(duration: duration)) { progress = 1 }
        for i in 1...lines.count {
            try? await Task.sleep(nanoseconds: UInt64(duration / Double(lines.count) * 0.95 * 1_000_000_000))
            if Task.isCancelled { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { ticked = i }
            Haptics.selection()
        }
        try? await Task.sleep(nanoseconds: 600_000_000)
        if Task.isCancelled { return }
        onFinished()
    }
}

struct OnboardingGauge: Identifiable {
    let label: String
    let value: String
    let fraction: Double
    var id: String { label }
}

/// The plan, led by three rings for the user's own inputs and a ticket.
struct OnboardingReadyScreen: View {
    let name: String
    let gauges: [OnboardingGauge]
    let goal: String
    let rows: [(label: String, value: String)]
    let onCreate: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filled = false

    var body: some View {
        OnboardingPayoffLayout(background: SceneColor.oat) {
            Text(name.isEmpty ? L10n.string("Your plan is ready.") : String(format: L10n.string("Your plan is ready, %@."), name))
                .font(.quitDisplay)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .riseIn()
            HStack(spacing: 8) {
                ForEach(gauges) { gauge in
                    VStack(spacing: 4) {
                        ZStack {
                            Circle().stroke(QuitTheme.line, lineWidth: 6)
                            Circle()
                                .trim(from: 0, to: filled || reduceMotion ? max(0.06, gauge.fraction) : 0)
                                .stroke(QuitTheme.cocoa, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text(gauge.value).font(.quitHeadline).monospacedDigit()
                        }
                        .frame(width: 60, height: 60)
                        Text(L10n.key(gauge.label))
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.muted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(QuitTheme.paper))
                    .accessibilityElement(children: .combine)
                }
            }
            .riseIn(0.08)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Kicker(text: L10n.string("First-week goal"))
                    Text(goal).font(.rounded(.title3, weight: .heavy)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundColor(QuitTheme.onCocoa)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuitTheme.cocoa)
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                        HStack(alignment: .top, spacing: 16) {
                            Text(L10n.key(row.label)).font(.quitSubheadBold).foregroundColor(QuitTheme.muted)
                            Spacer(minLength: 8)
                            Text(row.value.isEmpty ? L10n.string("Not set") : row.value)
                                .font(.quitSubheadBold)
                                .foregroundColor(QuitTheme.ink)
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 11)
                        .overlay(alignment: .bottom) {
                            if i < rows.count - 1 {
                                Rectangle().fill(QuitTheme.line).frame(height: 1)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 4)
            }
            .background(QuitTheme.paper)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .riseIn(0.16)
        } footer: {
            OnboardingContinueButton(title: "Create my plan", identifier: "onboarding-next-button", action: onCreate)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.timingCurve(0.3, 0.8, 0.3, 1, duration: 1.2).delay(0.5)) { filled = true }
        }
    }
}

/// Teo on the hill in front of a rising sun, with confetti. Calls `onFinished` after ~2.8 s.
struct OnboardingCheerScreen: View {
    let name: String
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popped = false
    @State private var start = Date()

    private let teoSize: CGFloat = 280

    var body: some View {
        GeometryReader { geo in
            // Same scaling as OnboardingSceneView: the near hill's crest at centre is 50 units above the bottom.
            let ground = geo.size.height - 50 * max(geo.size.width / 400, geo.size.height / 260)
            let teoTop = ground + 14 - teoSize
            ZStack(alignment: .top) {
                OnboardingSceneView(chapter: 3, progress: 1)
                if !reduceMotion {
                    TimelineView(.animation) { timeline in
                        Confetti(elapsed: timeline.date.timeIntervalSince(start))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                VStack(spacing: 8) {
                    Text(name.isEmpty ? L10n.string("This is a strong start.") : String(format: L10n.string("This is a strong start, %@."), name))
                        .font(.quitDisplay)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("Let's make it official.")
                        .font(.quitBody)
                        .opacity(0.8)
                }
                .foregroundColor(QuitTheme.ink)
                .padding(.horizontal, 24)
                .frame(width: geo.size.width, height: max(0, teoTop - geo.safeAreaInsets.top))
                .padding(.top, geo.safeAreaInsets.top)
                .riseIn(0.25)
                TeoClipView(clip: .relaxed)
                    .frame(width: teoSize, height: teoSize)
                    .background(alignment: .bottom) {
                        // ground shadow so Teo sits on the hill instead of floating
                        TeoGroundShadow(size: teoSize)
                            .offset(y: teoSize * 0.04)
                    }
                    .scaleEffect(popped || reduceMotion ? 1 : 0.6, anchor: .bottom)
                    .opacity(popped || reduceMotion ? 1 : 0)
                    .offset(y: teoTop)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            start = Date()
            Haptics.success()
            if !reduceMotion {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.55)) { popped = true }
            }
        }
        .task {
            try? await Task.sleep(nanoseconds: reduceMotion ? 1_500_000_000 : 2_800_000_000)
            if Task.isCancelled { return }
            onFinished()
        }
    }
}

/// Deterministic falling confetti drawn from elapsed time.
private struct Confetti: View {
    let elapsed: TimeInterval

    private static let pieces: [(x: Double, y: Double, vx: Double, vy: Double, w: Double, spin: Double, color: Int)] = {
        var rng = SystemRandomNumberGenerator()
        return (0..<110).map { _ in
            (Double.random(in: 0...1, using: &rng), Double.random(in: -0.6...0, using: &rng), Double.random(in: -60...60, using: &rng),
             Double.random(in: 120...300, using: &rng), Double.random(in: 6...12, using: &rng), Double.random(in: 0...6, using: &rng), Int.random(in: 0..<5, using: &rng))
        }
    }()

    var body: some View {
        Canvas { context, size in
            let colors = [QuitTheme.cocoa, QuitTheme.sage, SceneColor.sun, QuitTheme.paper, SceneColor.leaf]
            for piece in Self.pieces {
                let x = piece.x * size.width + piece.vx * elapsed
                let y = piece.y * size.height + piece.vy * elapsed
                guard y < size.height + 20 else { continue }
                var ctx = context
                ctx.translateBy(x: x, y: y)
                ctx.rotate(by: .radians(piece.spin + elapsed * 6))
                ctx.fill(Path(CGRect(x: -piece.w / 2, y: -2, width: piece.w, height: 4)), with: .color(colors[piece.color]))
            }
        }
    }
}

/// A numbered pact on a paper card, signed with a finger. Confirm unlocks after signing;
/// VoiceOver users can confirm without drawing.
struct OnboardingPactScreen: View {
    let lines: [String]
    let name: String
    let onConfirm: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @State private var strokes: [[CGPoint]] = []
    @State private var length: CGFloat = 0
    @State private var signed = false
    @State private var confirmed = false

    var body: some View {
        OnboardingPayoffLayout(background: QuitTheme.cocoa, foreground: QuitTheme.onCocoa) {
            Text("Let's make a pact.")
                .font(.quitDisplay)
                .accessibilityAddTraits(.isHeader)
                .riseIn()
            VStack(alignment: .leading, spacing: 12) {
                VStack(spacing: 0) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(i + 1)")
                                .font(.quitCaption)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(QuitTheme.peach))
                            Text(line).font(.quitSubheadBold).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 9)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(QuitTheme.line).frame(height: 1)
                        }
                    }
                }
                signaturePad
            }
            .foregroundColor(QuitTheme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(QuitTheme.paper).shadow(color: .black.opacity(0.28), radius: 17, y: 16))
            .rotationEffect(.degrees(-1.2))
            .riseIn(0.08, distance: 24)
            Text("Your signature isn't saved anywhere.")
                .font(.quitCaption)
                .opacity(0.65)
        } footer: {
            OnboardingContinueButton(title: "Confirm", identifier: "onboarding-pledge-commit", inverted: true, enabled: (signed || voiceOverEnabled) && !confirmed) {
                guard !confirmed else { return }
                confirmed = true
                Haptics.success()
                onConfirm()
            }
        }
    }

    private var signaturePad: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(SceneColor.oat.opacity(0.45))
            Rectangle().fill(QuitTheme.faint).frame(height: 2).padding(.horizontal, 16)
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 30)
            Text(name.isEmpty ? L10n.string("Sign here") : "\(L10n.string("Sign here")), \(name)")
                .font(.quitCaption)
                .foregroundColor(QuitTheme.faint)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.leading, 16).padding(.bottom, 8)
            Canvas { context, _ in
                for stroke in strokes where stroke.count > 1 {
                    var path = Path()
                    path.addLines(stroke)
                    context.stroke(path, with: .color(QuitTheme.ink), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
            }
            HStack {
                Spacer()
                Button("Clear") { clear() }
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.muted)
                    .padding(8)
            }
            Stamp()
                .opacity(signed ? 0.92 : 0)
                .scaleEffect(signed ? 1 : 1.8)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: signed)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 14).padding(.top, 8)
                .allowsHitTesting(false)
        }
        .frame(height: 118)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if value.translation == .zero || strokes.isEmpty || strokes[strokes.count - 1].isEmpty {
                        if value.translation == .zero { strokes.append([]) }
                    }
                    if strokes.isEmpty { strokes.append([]) }
                    if let last = strokes[strokes.count - 1].last {
                        length += hypot(value.location.x - last.x, value.location.y - last.y)
                    }
                    strokes[strokes.count - 1].append(value.location)
                }
                .onEnded { _ in
                    strokes.append([])
                    if length > 120 && !signed {
                        signed = true
                        Haptics.impact(.medium)
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.string("Signature pad"))
        .accessibilityValue(signed ? L10n.string("Signed") : L10n.string("Not signed"))
        .accessibilityAction(named: L10n.string("Sign")) { signed = true }
        .accessibilityIdentifier("onboarding-signature-pad")
    }

    private func clear() {
        strokes = []
        length = 0
        signed = false
    }
}

private struct Stamp: View {
    var body: some View {
        Text("I CAN\nDO\nTHIS")
            .font(.system(size: 13, weight: .heavy, design: .rounded))
            .multilineTextAlignment(.center)
            .foregroundColor(QuitTheme.danger)
            .frame(width: 88, height: 88)
            .overlay(Circle().strokeBorder(QuitTheme.danger, lineWidth: 3))
            .rotationEffect(.degrees(-12))
            .accessibilityHidden(true)
    }
}
