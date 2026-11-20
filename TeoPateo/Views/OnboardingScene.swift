import AVFoundation
import SwiftUI
import UIKit

// MARK: - Teo clips

/// Generated Teo loops used only by onboarding. Each ships as an HEVC-with-alpha
/// movie in Resources plus a poster still in the asset catalog for Reduce Motion.
enum TeoClip: String {
    case relaxed
    case headTurn = "head-turn"

    var posterName: String {
        switch self {
        case .relaxed: "TeoClipRelaxed"
        case .headTurn: "TeoClipHeadTurn"
        }
    }

    var url: URL? {
        Bundle.main.url(forResource: "teo-\(rawValue)", withExtension: "mov")
    }
}

/// Plays a Teo clip on a seamless loop with a transparent background. Shows the
/// poster still under Reduce Motion or if the movie is missing.
struct TeoClipView: View {
    let clip: TeoClip
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion || clip.url == nil {
                Image(clip.posterName)
                    .resizable()
                    .scaledToFit()
            } else {
                LoopingClipPlayer(clip: clip)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct LoopingClipPlayer: UIViewRepresentable {
    let clip: TeoClip

    func makeUIView(context: Context) -> ClipPlayerView {
        ClipPlayerView(clip: clip)
    }

    func updateUIView(_ view: ClipPlayerView, context: Context) {
        view.load(clip)
    }

    static func dismantleUIView(_ view: ClipPlayerView, coordinator: ()) {
        view.stop()
    }
}

final class ClipPlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var current: TeoClip?
    private var observers: [NSObjectProtocol] = []

    private var playerLayer: AVPlayerLayer {
        // swiftlint:disable:next force_cast
        layer as! AVPlayerLayer
    }

    init(clip: TeoClip) {
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspect
        playerLayer.backgroundColor = UIColor.clear.cgColor
        // BGRA output keeps the HEVC alpha channel instead of compositing onto black.
        playerLayer.pixelBufferAttributes = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        load(clip)

        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                self?.player.pause()
            },
            center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.window != nil else { return }
                self.player.play()
            }
        ]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    func load(_ clip: TeoClip) {
        guard clip != current, let url = clip.url else { return }
        current = clip
        player.removeAllItems()
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        if window != nil { player.play() }
    }

    func stop() {
        player.pause()
        looper?.disableLooping()
        looper = nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            player.pause()
        } else {
            player.play()
        }
    }
}

// MARK: - Scene palette

/// Sky and landscape colors for the three onboarding scenes, light and dark.
enum SceneColor {
    static let morningSkyTop = dyn((255, 241, 222), (30, 36, 38))
    static let morningSkyBottom = dyn((248, 215, 170), (72, 54, 42))
    static let sun = dyn((243, 168, 96), (227, 148, 87))
    static let cloud = dyn((255, 252, 245), (82, 74, 66))
    static let morningFar = dyn((230, 204, 166), (50, 46, 38))
    static let morningNear = dyn((200, 210, 178), (38, 48, 37))

    static let duskSkyTop = dyn((150, 172, 160), (16, 22, 30))
    static let duskSkyBottom = dyn((246, 190, 142), (74, 46, 38))
    static let duskSun = dyn((232, 128, 78), (206, 108, 66))
    static let duskFar = dyn((128, 150, 126), (30, 38, 33))
    static let duskNear = dyn((104, 128, 100), (23, 29, 25))
    static let building = dyn((96, 112, 94), (36, 44, 39))
    static let window = dyn((255, 226, 150), (240, 186, 104))
    static let star = dyn((255, 255, 255), (246, 242, 230))

    static let gardenSkyTop = dyn((252, 247, 232), (26, 32, 30))
    static let gardenSkyBottom = dyn((236, 222, 196), (48, 54, 44))
    static let gardenFar = dyn((204, 216, 184), (42, 56, 40))
    static let gardenNear = dyn((172, 194, 156), (33, 45, 32))
    static let leaf = dyn((104, 142, 92), (128, 168, 110))

    /// A warm oat field used by a few payoff screens.
    // storm tones for the feelings bubbles: muted, a little heavy
    static let moodPlum = dyn((118, 84, 108), (104, 72, 96))
    static let moodBrick = dyn((150, 86, 70), (136, 74, 60))
    static let moodSlate = dyn((84, 104, 128), (72, 92, 116))
    static let moodStorm = dyn((96, 106, 122), (82, 92, 108))
    static let moodAsh = dyn((122, 112, 100), (104, 96, 86))
    static let moodOchre = dyn((150, 116, 66), (134, 102, 56))
    static let oat = dyn((236, 222, 196), (52, 46, 38))

    private static func dyn(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
        Color(UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: v.0 / 255, green: v.1 / 255, blue: v.2 / 255, alpha: 1)
        })
    }
}

// MARK: - Scenes

/// One of three flat landscapes behind Teo: morning (about you), evening (cravings)
/// and the next morning in a garden (your plan). `progress` (0...1) moves the sun,
/// brings out stars and lights windows; `grown` sprouts appear in the garden.
/// Drawn in a 400 × 260 space, scaled to fill and anchored to the bottom edge.
struct OnboardingSceneView: View {
    let chapter: Int
    var progress: Double
    var grown: Int = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        GeometryReader { geo in
            let s = max(geo.size.width / 400, geo.size.height / 260)
            let t = CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: (geo.size.width - 400 * s) / 2, ty: geo.size.height - 260 * s)

            ZStack {
                switch chapter {
                case 0: morning(t, s)
                case 1: evening(t, s)
                case 3: sunrise(t, s, geo.size)
                default: garden(t, s)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .clipped()
        .accessibilityHidden(true)
        .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 1.3), value: progress)
        .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.55), value: grown)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    // MARK: Morning

    @ViewBuilder
    private func morning(_ t: CGAffineTransform, _ s: CGFloat) -> some View {
        LinearGradient(colors: [SceneColor.morningSkyTop, SceneColor.morningSkyBottom], startPoint: .top, endPoint: .bottom)
        ZStack {
            circle(304, 176, 36, t).fill(SceneColor.sun.opacity(0.22))
            circle(304, 176, 24, t).fill(SceneColor.sun)
        }
        .offset(y: (1 - progress) * 34 * s)
        ZStack {
            rounded(214, 92, 70, 18, t).fill(SceneColor.cloud.opacity(0.85))
            rounded(234, 83, 34, 18, t).fill(SceneColor.cloud.opacity(0.85))
        }
        .offset(x: drift ? 26 * s : 0)
        hill(start: (0, 198), (70, 162, 150, 168, 220, 188), (290, 208, 350, 170, 400, 178), t).fill(SceneColor.morningFar)
        hill(start: (0, 226), (110, 202, 290, 204, 400, 222), nil, t).fill(SceneColor.morningNear)
    }

    // MARK: Evening

    private static let stars: [(CGFloat, CGFloat)] = [(40, 92), (96, 80), (150, 104), (208, 86), (250, 112), (360, 90), (320, 120), (20, 124)]
    private static let buildings: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(250, 172, 22, 30), (276, 162, 18, 40), (298, 176, 26, 26), (330, 166, 16, 36)]

    @ViewBuilder
    private func evening(_ t: CGAffineTransform, _ s: CGFloat) -> some View {
        LinearGradient(colors: [SceneColor.duskSkyTop, SceneColor.duskSkyBottom], startPoint: .top, endPoint: .bottom)
        ZStack {
            ForEach(Self.stars.indices, id: \.self) { i in
                circle(Self.stars[i].0, Self.stars[i].1, 1.7, t).fill(SceneColor.star)
            }
        }
        .opacity(progress)
        circle(210, 190, 30, t).fill(SceneColor.duskSun)  // open sky between Teo and the town, under the bubble
            .offset(y: progress * 54 * s)
        hill(start: (0, 192), (90, 172, 170, 178, 250, 194), (330, 210, 360, 180, 400, 186), t).fill(SceneColor.duskFar)
        ZStack {
            ForEach(Self.buildings.indices, id: \.self) { b in
                let (x, y, w, h) = Self.buildings[b]
                rounded(x, y, w, h + 10, t, radius: 2).fill(SceneColor.building)
                ForEach(0..<Int(h / 10), id: \.self) { r in
                    rounded(x + w / 2 - 2, y + 5 + CGFloat(r) * 10, 4, 5, t, radius: 1)
                        .fill(SceneColor.window)
                        .opacity((b * 3 + r) % 7 < Int((progress * 7).rounded()) ? 1 : 0)
                }
            }
        }
        hill(start: (0, 224), (110, 206, 290, 206, 400, 220), nil, t).fill(SceneColor.duskNear)
    }

    // MARK: Garden

    @ViewBuilder
    private func garden(_ t: CGAffineTransform, _ s: CGFloat) -> some View {
        LinearGradient(colors: [SceneColor.gardenSkyTop, SceneColor.gardenSkyBottom], startPoint: .top, endPoint: .bottom)
        circle(326, 176, 34, t).fill(SceneColor.sun.opacity(0.22))
        circle(326, 176, 22, t).fill(SceneColor.sun)
        rounded(196, 90, 74, 18, t).fill(SceneColor.cloud.opacity(0.85))
            .offset(x: drift ? 20 * s : 0)
        hill(start: (0, 196), (80, 170, 170, 176, 240, 192), (310, 208, 360, 176, 400, 182), t).fill(SceneColor.gardenFar)
        hill(start: (0, 226), (110, 204, 290, 206, 400, 222), nil, t).fill(SceneColor.gardenNear)
        // Right of Teo and under the bubble, so the sprouts stay in view.
        sprout(x: 214, y: 214, size: 1.1, index: 0, t: t, s: s)
        sprout(x: 252, y: 210, size: 0.9, index: 1, t: t, s: s)
        sprout(x: 288, y: 212, size: 1.2, index: 2, t: t, s: s)
    }

    // MARK: Sunrise (the cheer screen)

    /// A big sun rising behind the hills at centre, where Teo sits, with soft swaying rays.
    @ViewBuilder
    private func sunrise(_ t: CGAffineTransform, _ s: CGFloat, _ size: CGSize) -> some View {
        let sun = CGPoint(x: 200, y: 200).applying(t)
        let anchor = UnitPoint(x: sun.x / size.width, y: sun.y / size.height)
        LinearGradient(colors: [SceneColor.morningSkyTop, SceneColor.morningSkyBottom], startPoint: .top, endPoint: .bottom)
        rays(around: CGPoint(x: 200, y: 200), t)
            .fill(RadialGradient(colors: [SceneColor.cloud.opacity(0.7), SceneColor.cloud.opacity(0)], center: anchor, startRadius: 40 * s, endRadius: 190 * s))
            .rotationEffect(.degrees(drift ? 8 : -8), anchor: anchor)
        // pale gold rather than SceneColor.sun, so Teo's orange coat stands out against it
        circle(200, 200, 100, t).fill(SceneColor.window.opacity(0.18))
        circle(200, 200, 80, t).fill(SceneColor.window.opacity(0.3))
        circle(200, 200, 62, t).fill(SceneColor.window.opacity(0.85))
        hill(start: (0, 184), (70, 170, 150, 186, 200, 190), (260, 194, 340, 168, 400, 176), t).fill(SceneColor.gardenFar)
        hill(start: (0, 222), (110, 206, 290, 206, 400, 222), nil, t).fill(SceneColor.gardenNear)
    }

    private func rays(around c: CGPoint, _ t: CGAffineTransform) -> Path {
        var p = Path()
        for i in 0..<18 {
            let a0 = Double(i) * .pi / 9, a1 = a0 + .pi / 18
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + 600 * cos(a0), y: c.y + 600 * sin(a0)))
            p.addLine(to: CGPoint(x: c.x + 600 * cos(a1), y: c.y + 600 * sin(a1)))
            p.closeSubpath()
        }
        return p.applying(t)
    }

    private func sprout(x: CGFloat, y: CGFloat, size: CGFloat, index: Int, t: CGAffineTransform, s: CGFloat) -> some View {
        let k = size * s
        return ZStack(alignment: .bottom) {
            Rectangle().fill(SceneColor.leaf).frame(width: 3 * k, height: 24 * k).offset(y: 0)
            Ellipse().fill(SceneColor.leaf).frame(width: 15 * k, height: 7.2 * k).rotationEffect(.degrees(-28)).offset(x: -7 * k, y: -9.5 * k)
            Ellipse().fill(SceneColor.leaf).frame(width: 15 * k, height: 7.2 * k).rotationEffect(.degrees(28)).offset(x: 7 * k, y: -14.5 * k)
            Circle().fill(SceneColor.sun).frame(width: 10 * k, height: 10 * k).offset(y: -21 * k)
        }
        .frame(width: 30 * k, height: 32 * k, alignment: .bottom)
        .scaleEffect(index < grown ? 1 : 0.001, anchor: .bottom)
        .position(CGPoint(x: x, y: y).applying(t))
        .offset(y: -16 * k)
    }

    // MARK: Geometry helpers (viewBox coordinates)

    private func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ t: CGAffineTransform) -> Path {
        Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)).applying(t)
    }

    private func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ t: CGAffineTransform, radius: CGFloat? = nil) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius ?? h / 2).applying(t)
    }

    /// A hill filled to the bottom edge: a start point and one or two cubic segments (c1x, c1y, c2x, c2y, x, y).
    private func hill(
        start: (CGFloat, CGFloat),
        _ a: (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat),
        _ b: (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)?,
        _ t: CGAffineTransform
    ) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: start.0, y: start.1))
        p.addCurve(to: CGPoint(x: a.4, y: a.5), control1: CGPoint(x: a.0, y: a.1), control2: CGPoint(x: a.2, y: a.3))
        if let b {
            p.addCurve(to: CGPoint(x: b.4, y: b.5), control1: CGPoint(x: b.0, y: b.1), control2: CGPoint(x: b.2, y: b.3))
        }
        p.addLine(to: CGPoint(x: 400, y: 260))
        p.addLine(to: CGPoint(x: 0, y: 260))
        p.closeSubpath()
        return p.applying(t)
    }
}

// MARK: - Speech bubble

/// Teo's line on a question screen. Pops in each time the text changes.
struct OnboardingSpeechBubble: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        Text(text)
            .font(.quitSubheadBold)
            .foregroundColor(QuitTheme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(BubbleShape().fill(QuitTheme.paper).shadow(color: .black.opacity(0.1), radius: 8, y: 4))
            .scaleEffect(shown || reduceMotion ? 1 : 0.6, anchor: .bottomLeading)
            .opacity(shown || reduceMotion ? 1 : 0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.spring(response: 0.42, dampingFraction: 0.62).delay(0.15)) { shown = true }
            }
            .accessibilityAddTraits(.isStaticText)
    }
}

/// A rounded rectangle with a small tail at the bottom-left, pointing toward Teo, who sits to the left.
private struct BubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r: CGFloat = 18
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + 20, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX - 9, y: rect.maxY + 7), control: CGPoint(x: rect.minX + 4, y: rect.maxY + 2))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - 14), control: CGPoint(x: rect.minX, y: rect.maxY - 2))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

/// Rounds only the top corners; used for the sheet that slides over the scene.
struct TopRoundedShape: Shape {
    var radius: CGFloat = 28

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        p.addArc(center: CGPoint(x: rect.minX + radius, y: rect.minY + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        p.addArc(center: CGPoint(x: rect.maxX - radius, y: rect.minY + radius), radius: radius, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
