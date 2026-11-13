import SwiftUI
import UIKit

enum QuitTheme {
    static let background = adaptive(light: (0.969, 0.957, 0.929), dark: (0.149, 0.122, 0.102))
    static let paper = adaptive(light: (1.0, 0.996, 0.976), dark: (0.204, 0.173, 0.149))
    static let ink = adaptive(light: (0.239, 0.165, 0.122), dark: (0.965, 0.948, 0.902))
    static let muted = adaptive(light: (0.486, 0.400, 0.337), dark: (0.769, 0.722, 0.647))
    static let faint = adaptive(light: (0.620, 0.573, 0.522), dark: (0.604, 0.557, 0.506))
    static let cocoa = adaptive(light: (0.247, 0.157, 0.106), dark: (0.890, 0.582, 0.341))
    static let onCocoa = adaptive(light: (1.0, 1.0, 1.0), dark: (0.149, 0.122, 0.102))
    static let peach = adaptive(light: (0.973, 0.843, 0.667), dark: (0.298, 0.216, 0.157))
    static let sage = adaptive(light: (0.698, 0.769, 0.643), dark: (0.376, 0.529, 0.318))
    static let onSage = adaptive(light: (0.239, 0.165, 0.122), dark: (1.0, 1.0, 1.0))
    static let danger = adaptive(light: (0.690, 0.259, 0.184), dark: (0.842, 0.385, 0.306))
    static let line = adaptive(light: (0.357, 0.231, 0.161), dark: (0.965, 0.948, 0.902)).opacity(0.16)

    /// Quiet button fill and large peach controls.
    static let peachFill = peach.opacity(0.85)
    /// Icon discs, tags, chips and soft highlights; also the quiet button's pressed state.
    static let peachSoft = peach.opacity(0.62)

    private static func adaptive(light: RGB, dark: RGB) -> Color {
        Color(UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat(value.red),
                green: CGFloat(value.green),
                blue: CGFloat(value.blue),
                alpha: 1
            )
        })
    }
}

private typealias RGB = (red: Double, green: Double, blue: Double)

enum L10n {
    static func string(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }

    static func key(_ value: String) -> LocalizedStringKey {
        LocalizedStringKey(value)
    }

    static func selectedState(_ isSelected: Bool) -> String {
        string(isSelected ? "Selected" : "Not selected")
    }

    static func scoreValue(_ value: Int, maximum: Int = 10) -> String {
        String(format: string("%d out of %d"), value, maximum)
    }
}

extension Font {
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded).weight(weight)
    }

    // MARK: Type scale — every text style in the app. Use these, not ad-hoc `rounded(...)`.

    /// ~34 heavy. One hero title per screen; timer digits.
    static let quitDisplay = rounded(.largeTitle, weight: .heavy)
    /// ~22 bold. Teo's prompts, sheet titles, large readouts.
    static let quitTitle = rounded(.title2, weight: .bold)
    /// ~20 bold. Section and card titles, the rescue capsule.
    static let quitSection = rounded(.title3, weight: .bold)
    /// ~17 bold. Buttons, card headings, values.
    static let quitHeadline = rounded(.headline, weight: .bold)
    /// ~17 semibold. Onboarding choice cards.
    static let quitChoice = rounded(.body, weight: .semibold)
    /// ~17 regular. Text fields and editors.
    static let quitInput = rounded(.body)
    /// ~16 regular. Primary reading copy.
    static let quitBody = rounded(.callout)
    /// ~15 regular. Card detail copy, coach messages.
    static let quitSubhead = rounded(.subheadline)
    /// ~15 bold. Row titles and emphasized detail.
    static let quitSubheadBold = rounded(.subheadline, weight: .bold)
    /// ~13 semibold. Eyebrows and metadata.
    static let quitLabel = rounded(.footnote, weight: .semibold)
    /// ~12 bold. Tags, banners, badges, inline text buttons.
    static let quitCaption = rounded(.caption, weight: .bold)
    /// ~12 regular. Fine print.
    static let quitCaptionRegular = rounded(.caption)
}

// MARK: - Corner radii (three steps plus Capsule)

enum Radius {
    /// 8 — badges, chips, heat-map cells.
    static let small: CGFloat = 8
    /// 12 — buttons, fields, banners, chat bubbles, square icon tiles.
    static let control: CGFloat = 12
    /// 18 — cards, choice cards, tags, speech bubbles.
    static let card: CGFloat = 18
}

// MARK: - Icon discs (two sizes)

enum IconSize {
    /// 44 — standalone circular buttons (close, back, header actions); the minimum tap target.
    static let button: CGFloat = 44
    static let buttonGlyph: CGFloat = 17
    /// 34 — icon discs leading a row, and in-row icon actions.
    static let disc: CGFloat = 34
    static let discGlyph: CGFloat = 15
}

// MARK: - Spacing scale (8pt system)
//
// Big gaps between sections (lg / xl), tight gaps within a group (xs / sm / smd).
// Replaces ad-hoc magic numbers so every screen breathes on the same rhythm.

enum Spacing {
    /// 4 — hairline gap inside a tight pair.
    static let xs: CGFloat = 4
    /// 8 — within a group (title ↔ body).
    static let sm: CGFloat = 8
    /// 12 — comfortable within-group gap.
    static let smd: CGFloat = 12
    /// 16 — default block / card padding.
    static let md: CGFloat = 16
    /// 24 — between distinct sections.
    static let lg: CGFloat = 24
    /// 32 — major separation / hero breathing room.
    static let xl: CGFloat = 32
}

// MARK: - Type scale (four roles)
//
// Hierarchy comes from type, weight, and colour — not borders or extra accents.
// Four roles with deliberate jumps: Display (one per screen) ≫ Section ≫ Body ≫ Label.
// Body defaults to `ink` (not `muted`) for contrast; `muted` is reserved for
// genuinely secondary copy via `typeBodySecondary`.

extension View {
    /// One hero title per screen. Heavy, ink. ~34.
    func typeDisplay() -> some View {
        self
            .font(.quitDisplay)
            .foregroundColor(QuitTheme.ink)
            .lineSpacing(2)
    }

    /// Section / card titles. Clearly larger than body. ~20 bold.
    func typeSection() -> some View {
        self
            .font(.quitSection)
            .foregroundColor(QuitTheme.ink)
    }

    /// Primary body copy. Regular weight, ink. ~16.
    func typeBody() -> some View {
        self
            .font(.quitBody)
            .foregroundColor(QuitTheme.ink)
            .lineSpacing(3)
    }

    /// Secondary / supporting copy. Muted, reserved for genuinely secondary text. ~16.
    func typeBodySecondary() -> some View {
        self
            .font(.quitBody)
            .foregroundColor(QuitTheme.muted)
            .lineSpacing(3)
    }

    /// Eyebrows, captions, metadata. Faint, small, semibold. ~13.
    func typeLabel() -> some View {
        self
            .font(.quitLabel)
            .foregroundColor(QuitTheme.faint)
    }
}

// MARK: - Surfaces (single canonical card)
//
// One committed surface: a `paper` fill, a `line` hairline, and a continuous
// corner. No shadows or elevation — the hairline is what makes a card read as a
// deliberate surface instead of a near-invisible "half-card".

extension View {
    func quietCard(cornerRadius: CGFloat = Radius.card, padding: CGFloat = Spacing.md) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuitSurface(cornerRadius: cornerRadius))
    }
}

struct QuitSurface: View {
    var cornerRadius: CGFloat = Radius.card

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(QuitTheme.paper)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(QuitTheme.line, lineWidth: 1)
            )
    }
}

// MARK: - Themed text inputs
//
// One field/editor treatment so stock `.roundedBorder` controls never break the
// aesthetic. A recessed `background` fill with the same hairline as cards.

struct QuietFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(.quitInput)
            .foregroundColor(QuitTheme.ink)
            .tint(QuitTheme.cocoa)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(QuitFieldSurface())
    }
}

struct QuitFieldSurface: View {
    var cornerRadius: CGFloat = Radius.control

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(QuitTheme.background)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(QuitTheme.line, lineWidth: 1)
            )
    }
}

extension View {
    /// Themed container for `TextEditor` so it matches `QuietFieldStyle`.
    func quietEditor(minHeight: CGFloat = 96) -> some View {
        self
            .font(.quitInput)
            .foregroundColor(QuitTheme.ink)
            .tint(QuitTheme.cocoa)
            .scrollContentBackgroundHiddenIfAvailable()
            .frame(minHeight: minHeight)
            .padding(10)
            .background(QuitFieldSurface())
    }

    @ViewBuilder
    func scrollContentBackgroundHiddenIfAvailable() -> some View {
        if #available(iOS 16.0, *) {
            self.scrollContentBackground(.hidden)
        } else {
            self
        }
    }
}

// MARK: - Haptics
//
// Quiet feedback, not loud celebration. Subtle, earned acknowledgements at the
// moments that carry emotional weight: rescue start, outcome, save, selection.

enum Haptics {
    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    static func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
}

// Feedback for controls that already own their shape and color.
struct PressFeedbackButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.84 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.15, dampingFraction: 1), value: configuration.isPressed)
    }
}

struct QuietRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? QuitTheme.peachSoft : Color.clear)
    }
}


// Primary actions are a compact filled pill sized to the label, so the whole visible shape is the button.
struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var symbol = "arrow.right"
    /// A softer peach version for secondary moments, like editing a saved check-in.
    var quiet = false

    func makeBody(configuration: Configuration) -> some View {
        // Radius is half the min height: a capsule on one line that stays a soft rectangle when the label wraps.
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        HStack(spacing: Spacing.sm) {
            configuration.label
                .labelStyle(.titleOnly)
                .font(.quitHeadline)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: symbol)
                .font(.system(size: IconSize.buttonGlyph, weight: .semibold))
                .accessibilityHidden(true)
        }
        .foregroundColor(quiet ? QuitTheme.ink : QuitTheme.onCocoa)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.smd)
        .frame(minHeight: 52)
        .background(quiet ? QuitTheme.peachSoft : QuitTheme.cocoa, in: shape)
        .contentShape(shape)
        .opacity(isEnabled ? (configuration.isPressed ? 0.84 : 1) : 0.4)
        .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.quitSubheadBold)
            .foregroundColor(configuration.role == .destructive ? QuitTheme.danger : QuitTheme.cocoa)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, Spacing.xs)
            .overlay(alignment: .bottom) {
                Rectangle().fill(QuitTheme.cocoa.opacity(0.3)).frame(height: 1)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.vertical, Spacing.xs)
            .contentShape(Rectangle())
            .opacity(!isEnabled ? 0.4 : (configuration.isPressed ? 0.6 : 1))
    }
}
