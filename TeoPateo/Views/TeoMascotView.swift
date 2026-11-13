import SwiftUI
import UIKit

enum TeoExpression: String {
    case calm, walking, listening, curious, resting, happy

    var accessibilityMood: String {
        switch self {
        case .walking: return "Teo is walking alongside you."
        case .resting: return "Teo is resting beside you."
        case .happy: return "Teo is celebrating with you."
        case .calm, .listening, .curious: return "Teo is here with you."
        }
    }
}

struct AnimatedMascotView: View {
    let size: CGFloat
    let onTap: () -> Void
    @State private var reactionToken = 0

    var body: some View {
        Button {
            Haptics.selection()
            reactionToken += 1
            onTap()
        } label: {
            TeoMascotView(expression: .calm, reactionToken: reactionToken)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
                .accessibilityHidden(true)
        }
        .buttonStyle(TeoPressStyle())
        .accessibilityLabel(L10n.string("Teo"))
        .accessibilityHint(L10n.string("Double-tap for a little encouragement."))
        .accessibilityIdentifier("teo-mascot")
    }
}

/// The one ground shadow under Teo, shared by Home and onboarding so they match.
/// Shifted right because his paws sit right of centre; callers place it vertically.
struct TeoGroundShadow: View {
    let size: CGFloat
    /// Height as a share of `size`; Home's smaller Teo on a light floor needs a flatter one.
    var flatness: CGFloat = 0.2

    var body: some View {
        Ellipse()
            .fill(QuitTheme.ink.opacity(0.38))
            .frame(width: size * 0.85, height: size * flatness)
            .blur(radius: 3)
            .offset(x: size * 0.06)
            .accessibilityHidden(true)
    }
}

/// Teo stays fully opaque while pressed (the plain style fades him); he squishes a little from his paws instead.
private struct TeoPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(x: 1, y: configuration.isPressed && !reduceMotion ? 0.95 : 1, anchor: .bottom)
            .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct TeoMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var visible = false

    var expression: TeoExpression = .calm
    var isAnimating = true
    var reactionToken = 0
    var breathingProgress: Double?
    var wrapsAtScreenEdges = false

    var body: some View {
        TeoRigRepresentable(
            expression: expression,
            isActive: visible && scenePhase == .active && isAnimating && !reduceMotion,
            reactionToken: reactionToken,
            breathingProgress: reduceMotion ? nil : breathingProgress,
            wrapsAtScreenEdges: wrapsAtScreenEdges
        )
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(expression.accessibilityMood)
        .accessibilityIdentifier("teo-mascot")
    }
}

private struct TeoRigRepresentable: UIViewRepresentable {
    let expression: TeoExpression
    let isActive: Bool
    let reactionToken: Int
    let breathingProgress: Double?
    let wrapsAtScreenEdges: Bool

    func makeUIView(context: Context) -> TeoRigView { TeoRigView() }

    func updateUIView(_ view: TeoRigView, context: Context) {
        view.configure(expression: expression, isActive: isActive,
                       reactionToken: reactionToken, breathingProgress: breathingProgress,
                       wrapsAtScreenEdges: wrapsAtScreenEdges)
    }

    static func dismantleUIView(_ view: TeoRigView, coordinator: ()) { view.stop() }
}

/// All motion runs on the compositor; only the rescue guide supplies a live breath value.
final class TeoRigView: UIView, CAAnimationDelegate {
    private let viewport = CALayer()
    private let stage = CALayer()
    private let groundShadow = CAShapeLayer()
    private let puppet = CALayer()
    private let body = CALayer()
    private let head = CALayer()
    private let tail = CALayer()
    private let eyes = [CALayer(), CALayer()]
    private let lids = [CAShapeLayer(), CAShapeLayer()]
    private let walkingSprite = CALayer()
    private var artwork = TeoRigArtwork.seated
    private var expression: TeoExpression = .calm
    private var wantsMotion = false
    private var running = false
    private var lastToken: Int?
    private var guidedBreathing = false
    private var walkFinished = false
    private var motionGeneration = 0
    private var pendingWalkPhase: String?
    private var wrapsAtScreenEdges = false

    private var movingLayers: [CALayer] { [puppet, body, head, tail, walkingSprite] + eyes + lids }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        clipsToBounds = true
        isUserInteractionEnabled = false
        viewport.name = "walk-viewport"
        viewport.masksToBounds = true
        layer.addSublayer(viewport)
        viewport.addSublayer(stage)
        stage.name = "stage"
        stage.bounds = TeoRigArtwork.canvas
        groundShadow.path = UIBezierPath(ovalIn: CGRect(x: 115, y: 504, width: 420, height: 19)).cgPath
        groundShadow.fillColor = UIColor.black.withAlphaComponent(0.07).cgColor
        stage.addSublayer(groundShadow)
        puppet.frame = TeoRigArtwork.canvas
        stage.addSublayer(puppet)
        walkingSprite.name = "walking-sprite"
        walkingSprite.bounds = TeoRigArtwork.canvas
        walkingSprite.anchorPoint = CGPoint(x: 0.5, y: 0.8)
        walkingSprite.position = CGPoint(x: 320, y: 512)
        walkingSprite.isHidden = true
        stage.addSublayer(walkingSprite)
        for (part, name) in [(tail, "tail"), (body, "body"), (head, "head")] {
            part.name = name
            puppet.addSublayer(part)
        }
        for index in eyes.indices {
            head.addSublayer(eyes[index])
            let lid = lids[index]
            lid.frame = TeoRigArtwork.canvas
            lid.fillColor = UIColor.clear.cgColor
            lid.strokeColor = UIColor(red: 0.64, green: 0.41, blue: 0.18, alpha: 1).cgColor
            lid.lineWidth = 3.5
            lid.lineCap = .round
            lid.opacity = 0
            head.addSublayer(lid)
        }
        installArtwork()
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        let screen = window.map { convert($0.bounds, from: $0) } ?? bounds
        let viewportFrame = wrapsWalk ? CGRect(x: screen.minX, y: 0, width: screen.width, height: bounds.height) : bounds
        if running && expression == .walking && viewport.bounds.size != viewportFrame.size { stop() }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        clipsToBounds = !wrapsWalk
        viewport.frame = viewportFrame
        stage.position.y = bounds.midY
        if stage.animation(forKey: "stroll") == nil {
            stage.position = CGPoint(x: expression == .walking && running ? walkEndX : restingX, y: bounds.midY)
        }
        let scale = characterScale
        stage.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
        CATransaction.commit()
        synchronizeMotion()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
        layoutIfNeeded()
        synchronizeMotion()
    }

    func configure(expression: TeoExpression, isActive: Bool, reactionToken: Int, breathingProgress: Double?,
                   wrapsAtScreenEdges: Bool = false) {
        let changed = self.expression != expression || guidedBreathing != (breathingProgress != nil) || self.wrapsAtScreenEdges != wrapsAtScreenEdges
        let shouldReact = lastToken.map { $0 != reactionToken } ?? false
        if changed { stop() }
        self.expression = expression
        self.wrapsAtScreenEdges = wrapsAtScreenEdges
        wantsMotion = isActive
        guidedBreathing = breathingProgress != nil
        lastToken = reactionToken
        updateArtwork()
        setNeedsLayout()
        layoutIfNeeded()
        synchronizeMotion()

        if let progress = breathingProgress {
            let amount = progress.isFinite ? min(1, max(0, progress)) : 0
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            body.setAffineTransform(CGAffineTransform(scaleX: 1 + 0.012 * amount, y: 1 + 0.026 * amount))
            head.setAffineTransform(CGAffineTransform(translationX: 0, y: -6 * amount))
            CATransaction.commit()
        }
        if running && shouldReact { react() }
    }

    func stop() {
        running = false
        walkFinished = false
        motionGeneration += 1
        pendingWalkPhase = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.removeAnimation(forKey: "stroll")
        stage.position = CGPoint(x: restingX, y: bounds.midY)
        for part in movingLayers {
            part.removeAllAnimations()
            part.transform = CATransform3DIdentity
        }
        CATransaction.commit()
    }

    private var characterScale: CGFloat {
        let roomForWalking: CGFloat = expression == .walking && bounds.width < bounds.height * 1.4 ? 0.8 : 1
        return min(bounds.width, bounds.height) / 640 * roomForWalking
    }

    private var walkingDistance: CGFloat {
        wrapsWalk ? viewport.bounds.width + 640 * characterScale : max(0, min(640 * characterScale * 0.55, bounds.width - 640 * characterScale * 0.92 - 12))
    }

    private var wrapsWalk: Bool { wrapsAtScreenEdges && expression == .walking }
    private var restingX: CGFloat {
        wrapsWalk ? bounds.maxX - viewport.frame.minX - 320 * characterScale : bounds.midX
    }
    private var walkStartX: CGFloat { wrapsWalk ? restingX : bounds.midX + walkingDistance / 2 }
    private var walkEndX: CGFloat { wrapsWalk ? restingX : walkStartX - walkingDistance }

    private func updateArtwork() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        groundShadow.isHidden = expression != .walking && expression != .resting
        // The lying-down rig's belly sits higher than the walking sprite's paws, so its shadow moves up to touch it.
        // The lying pose is also wider, so its shadow spans the whole body.
        let shadowRect = expression == .resting
            // Centred on the artwork's paw line (~y 468 in canvas units) so the body overlaps it with no gap.
            ? CGRect(x: 40, y: 436, width: 580, height: 60)
            : CGRect(x: 115, y: 504, width: 420, height: 19)
        groundShadow.path = UIBezierPath(ovalIn: shadowRect).cgPath
        walkingSprite.isHidden = expression != .walking
        puppet.isHidden = expression == .walking
        if expression == .walking {
            if !running || walkFinished || !wantsMotion {
                walkingSprite.contents = walkFinished || !wantsMotion ? TeoPoseAtlas.lying.last : TeoPoseAtlas.lying.first
            }
            return
        }
        let next: TeoRigArtwork
        switch expression {
        case .resting: next = .resting
        case .listening: next = .listening
        case .curious: next = .curious
        default: next = .seated
        }
        if artwork !== next {
            artwork = next
            installArtwork()
        }
    }

    private func synchronizeMotion() {
        guard wantsMotion && window != nil else { stop(); updateArtwork(); return }
        guard bounds.width > 0 && bounds.height > 0 else { return }
        guard !running else { return }
        running = true
        updateArtwork()

        if expression == .walking {
            startStroll()
            return
        }
        startBlinking(period: 6.8)
        guard !guidedBreathing else { return }
        if expression == .resting {
            startResting()
            return
        }
        animate(body, "transform.scale.y", [1, 1.018, 1], duration: 4.8)
        animate(head, "transform.translation.y", [0, -3.5, 0], duration: 4.8)
        if expression == .listening {
            animate(head, "transform.rotation.z", [0, -0.025, 0], duration: 5.2)
            animate(head, "transform.translation.y", [0, 0, 3.5, 0, 2, 0, 0],
                    times: [0, 0.40, 0.47, 0.54, 0.61, 0.68, 1], duration: 6.4, key: "nod")
        } else {
            let tilt = expression == .curious ? 0.085 : 0.035
            animate(head, "transform.rotation.z", [0, -tilt, -tilt, tilt * 0.65, 0],
                    times: [0, 0.22, 0.42, 0.72, 1], duration: expression == .curious ? 7.2 : 8.6)
        }
        animate(tail, "transform.rotation.z", [0, 0.14, -0.1, 0.14, -0.07, 0, 0],
                times: [0, 0.08, 0.16, 0.24, 0.32, 0.4, 1], duration: expression == .happy ? 2.2 : 7.4)
        if expression == .happy { react() }
    }

    private func startStroll() {
        guard TeoPoseAtlas.lying.count == 16 else { return }
        let gait = TeoWalkingGait(distance: walkingDistance / characterScale, cruises: wrapsWalk)
        var times = gait.sampleTimes
        var poses = TeoWalkArtwork.frames(gait: gait)
        guard !poses.isEmpty else { return }
        var positions = times.map { walkStartX + gait.bodyX(at: $0) * characterScale }
        var duration = gait.duration
        if wrapsWalk, let exit = positions.firstIndex(where: { $0 <= -320 * characterScale }) {
            // Hold fully outside the left edge, then move offscreen to the right before resuming.
            let returnTime = times[exit] + 3
            for index in times.indices where index > exit {
                times[index] += 3
                positions[index] += walkingDistance
            }
            positions[exit] = -320 * characterScale
            positions.insert(viewport.bounds.width + 320 * characterScale, at: exit + 1)
            poses.insert(poses[exit], at: exit + 1)
            times.insert(returnTime, at: exit + 1)
            duration += 3
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        walkingSprite.contents = TeoPoseAtlas.lying.first
        let walk = CAKeyframeAnimation(keyPath: "contents")
        walk.values = poses
        walk.keyTimes = times.map { NSNumber(value: $0 / duration) }
        walk.duration = duration
        walk.calculationMode = .discrete
        walkingSprite.add(walk, forKey: "walk-poses")
        stage.position = CGPoint(x: walkEndX, y: bounds.midY)
        let travel = CAKeyframeAnimation(keyPath: "position.x")
        travel.values = positions
        travel.keyTimes = walk.keyTimes
        travel.duration = duration
        // Match the pose cadence so a planted paw cannot slide between texture updates.
        travel.calculationMode = .discrete
        finish(travel, as: "stroll", on: stage)
        CATransaction.commit()
    }

    func animationDidStop(_ anim: CAAnimation, finished flag: Bool) {
        guard flag, anim.value(forKey: "generation") as? Int == motionGeneration,
              let phase = anim.value(forKey: "phase") as? String, phase == pendingWalkPhase,
              running, wantsMotion, window != nil, expression == .walking else { return }
        pendingWalkPhase = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if phase == "stroll" {
            walkingSprite.removeAnimation(forKey: "walk-poses")
            walkingSprite.contents = TeoPoseAtlas.lying.last
            let settle = CAKeyframeAnimation(keyPath: "contents")
            settle.values = TeoPoseAtlas.lying
            settle.duration = 1.35
            settle.calculationMode = .discrete
            finish(settle, as: "settle-poses", on: walkingSprite)
        } else {
            walkFinished = true
            walkingSprite.contents = TeoPoseAtlas.lying.last
            animate(walkingSprite, "transform.scale.y", [1, 1.012, 1], duration: 5.6)
        }
        CATransaction.commit()
    }

    private func finish(_ animation: CAAnimation, as phase: String, on layer: CALayer) {
        animation.delegate = self
        pendingWalkPhase = phase
        animation.setValue(motionGeneration, forKey: "generation")
        animation.setValue(phase, forKey: "phase")
        layer.add(animation, forKey: phase)
    }

    private func startResting() {
        startBlinking(period: 9.2)
        animate(body, "transform.scale.y", [1, 1.022, 1], duration: 5.6)
        animate(head, "transform.translation.y", [0, -2, 0], duration: 5.6)
        animate(head, "transform.translation.y", [-13, -3, 0], duration: 0.9, repeats: false, key: "settle")
        animate(head, "transform.rotation.z", [-0.04, 0], duration: 0.9, repeats: false, key: "settle-turn")
    }

    private func startBlinking(period: Double) {
        let times: [NSNumber] = [0, 0.24, 0.26, 0.28, 0.30, 0.77, 0.79, 0.81, 0.83, 1]
        for index in artwork.eyes.indices {
            animate(eyes[index], "transform.scale.y", [1, 1, 0.01, 0.01, 1, 1, 0.01, 0.01, 1, 1], times: times, duration: period)
            animate(lids[index], "opacity", [0, 0, 1, 1, 0, 0, 1, 1, 0, 0], times: times, duration: period)
        }
    }

    private func react() {
        if expression == .listening {
            animate(head, "transform.translation.y", [0, 5, -2, 0], duration: 0.7, repeats: false, key: "reaction")
        } else {
            animate(head, "transform.rotation.z", [0, -0.09, 0.045, -0.025, 0], duration: 1.1, repeats: false, key: "reaction")
        }
        animate(tail, "transform.rotation.z", [0, 0.22, -0.15, 0.22, -0.15, 0.12, 0], duration: 1.1, repeats: false, key: "reaction")
    }

    private func installArtwork() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        set(body, image: artwork.body, pivot: artwork.bodyPivot)
        set(head, image: artwork.head, pivot: artwork.headPivot)
        set(tail, image: artwork.tail, pivot: artwork.tailPivot)
        for index in eyes.indices {
            let hasEye = artwork.eyes.indices.contains(index)
            let eye = hasEye ? artwork.eyeRects[index] : .zero
            set(eyes[index], image: hasEye ? artwork.eyes[index] : nil,
                pivot: CGPoint(x: eye.midX / 640, y: eye.midY / 640))
            let path = UIBezierPath()
            path.move(to: CGPoint(x: eye.minX + 5, y: eye.midY))
            path.addQuadCurve(to: CGPoint(x: eye.maxX - 5, y: eye.midY),
                              controlPoint: CGPoint(x: eye.midX, y: eye.midY + 10))
            lids[index].path = path.cgPath
            lids[index].isHidden = !hasEye
        }
        CATransaction.commit()
    }

    private func set(_ part: CALayer, image: CGImage?, pivot: CGPoint) {
        part.bounds = TeoRigArtwork.canvas
        part.anchorPoint = pivot
        part.position = CGPoint(x: pivot.x * 640, y: pivot.y * 640)
        part.contents = image
        part.isHidden = image == nil
    }

    private func animate(_ part: CALayer, _ property: String, _ values: [Double],
                         times: [NSNumber]? = nil, duration: Double, repeats: Bool = true, key: String? = nil,
                         timing: CAMediaTimingFunctionName = .easeInEaseOut) {
        let animation = CAKeyframeAnimation(keyPath: property)
        animation.values = values
        animation.keyTimes = times ?? values.indices.map { NSNumber(value: Double($0) / Double(values.count - 1)) }
        animation.timingFunctions = Array(repeating: CAMediaTimingFunction(name: timing), count: values.count - 1)
        animation.duration = duration
        animation.repeatCount = repeats ? .infinity : 0
        animation.isAdditive = key == "reaction" || key == "nod" || key == "settle" || key == "settle-turn"
        if !repeats && !animation.isAdditive { part.setValue(values.last!, forKeyPath: property) }
        part.add(animation, forKey: key ?? property)
    }
}

private enum TeoPoseAtlas {
    static let lying = frames("TeoLieDown", floors: [276, 276, 277, 277, 281, 281, 284, 288, 288, 289, 291, 291, 292, 292, 292, 293])

    private static func frames(_ asset: String, floors: [CGFloat]) -> [CGImage] {
        guard let sheet = UIImage(named: asset)?.cgImage else { return [] }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 0.5
        return (0..<16).compactMap { index in
            let x = index % 4, y = index / 4
            let left = x * sheet.width / 4, top = y * sheet.height / 4
            let width = (x + 1) * sheet.width / 4 - left
            let height = (y + 1) * sheet.height / 4 - top
            guard let cell = sheet.cropping(to: CGRect(x: left, y: top, width: width, height: height)) else { return nil }
            // Register every drawn pose to the same floor without resizing the character between frames.
            return UIGraphicsImageRenderer(bounds: TeoRigArtwork.canvas, format: format).image { _ in
                UIImage(cgImage: cell).draw(in: CGRect(x: 0, y: 512 - floors[index] * 640 / CGFloat(height), width: 640, height: 640))
            }.cgImage
        }
    }
}

/// Feet are held in world space between steps, including while the body accelerates and stops.
struct TeoWalkingGait: Equatable {
    let distance: CGFloat
    let cruises: Bool
    private let cycles: Int
    let duration: Double
    private let cycle = 0.72
    private let swing = 0.25
    // Far fore, far hind, near hind, near fore: a four-beat walk, not a diagonal trot.
    private let offsets = [0.54, 0.36, 0.0, 0.18]

    init(distance: CGFloat, cruises: Bool = false) {
        self.distance = max(0, distance)
        self.cruises = cruises
        cycles = max(1, Int((distance / 120).rounded()))
        duration = Double(cycles - 1) * 0.72 + 0.54 + 0.25
    }

    func bodyX(at time: Double) -> CGFloat {
        if cruises {
            let t = min(duration, max(0, time))
            let ramp = min(0.36, duration / 2)
            let speed = Double(distance) / (duration - ramp)
            if t < ramp { return -CGFloat(speed * t * t / (2 * ramp)) }
            if t > duration - ramp { return -distance + CGFloat(speed * pow(duration - t, 2) / (2 * ramp)) }
            return -CGFloat(speed * (t - ramp / 2))
        }
        let t = min(1, max(0, time / duration))
        return -distance * CGFloat(t * t * (3 - 2 * t))
    }

    var sampleTimes: [Double] {
        if cruises {
            // Thirty frames per stride allow the long crossing to reuse its cruise textures.
            return Array(stride(from: 0, to: duration, by: cycle / 30)) + [duration]
        }
        let count = Int(ceil(duration * 40)) + 1
        return (0..<count).map { duration * Double($0) / Double(count - 1) }
    }

    func foot(at time: Double, leg: Int) -> CGPoint {
        var plantedX: CGFloat = 0
        for step in 0..<cycles {
            let lift = Double(step) * cycle + offsets[leg]
            let land = lift + swing
            let target = step == cycles - 1 ? -distance : bodyX(at: land + (cycle - swing) / 2)
            if time < lift { break }
            if time < land {
                let t = (time - lift) / swing
                let ease = t * t * (3 - 2 * t)
                return CGPoint(x: plantedX + (target - plantedX) * CGFloat(ease) - bodyX(at: time),
                               y: -42 * pow(sin(.pi * t), 2))
            }
            plantedX = target
        }
        return CGPoint(x: plantedX - bodyX(at: time), y: 0)
    }
}

private enum TeoWalkArtwork {
    private static var cachedGait: TeoWalkingGait?
    private static var cachedFrames: [CGImage] = []

    static func frames(gait: TeoWalkingGait) -> [CGImage] {
        if cachedGait == gait { return cachedFrames }
        guard let sheet = UIImage(named: "TeoLieDown")?.cgImage,
              let cell = sheet.cropping(to: CGRect(x: 0, y: 0, width: sheet.width / 4, height: sheet.height / 4)) else { return [] }
        let source = UIImage(cgImage: cell)
        let sourceBounds = CGRect(x: 0, y: 0, width: 313, height: 313)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        func path(_ points: [(CGFloat, CGFloat)]) -> UIBezierPath {
            let result = UIBezierPath()
            for (index, p) in points.enumerated() {
                if index == 0 { result.move(to: CGPoint(x: p.0, y: p.1)) }
                else { result.addLine(to: CGPoint(x: p.0, y: p.1)) }
            }
            result.close()
            return result
        }
        let outlines: [[(CGFloat, CGFloat)]] = [
            [(80.0, 198.0), (120, 198), (121, 244), (114, 278), (76, 278), (78, 248)],
            [(186, 211), (224, 211), (228, 250), (220, 278), (170, 278), (170, 250)],
            [(216, 188), (252, 188), (270, 219), (278, 278), (224, 278), (221, 244), (207, 222)],
            [(113, 198), (163, 198), (175, 230), (162, 245), (161, 278), (109, 278), (113, 244)]
        ]
        let legs = outlines.map { points in
            UIGraphicsImageRenderer(bounds: sourceBounds, format: format).image { _ in
                path(points).addClip()
                source.draw(in: sourceBounds)
            }
        }
        let torso = UIGraphicsImageRenderer(bounds: sourceBounds, format: format).image { context in
            source.draw(in: sourceBounds)
            context.cgContext.setBlendMode(.clear)
            path([(0, 220), (83, 220), (113, 216), (163, 222), (178, 234),
                  (211, 232), (226, 215), (270, 216), (313, 216), (313, 313), (0, 313)]).fill()
        }
        let hips: [CGFloat] = [203, 216, 202, 206]
        let ankles: [CGFloat] = [258, 258, 259, 259]
        let canvasScale: CGFloat = 640 / 313
        format.scale = 0.5
        var cruiseFrames: [Int: CGImage] = [:]
        let frames = gait.sampleTimes.enumerated().compactMap { index, time -> CGImage? in
            let cruiseFrame = gait.cruises && time >= 1.44 && time < gait.duration - 1.44 ? index % 30 : nil
            if let key = cruiseFrame, let cached = cruiseFrames[key] { return cached }
            let envelope = gait.cruises ? min(1, time / 0.72, (gait.duration - time) / 0.72) : sin(.pi * time / gait.duration)
            let bob = -1.3 * pow(sin(.pi * time / 0.36), 2) * envelope
            let frame = UIGraphicsImageRenderer(bounds: TeoRigArtwork.canvas, format: format).image { output in
                let context = output.cgContext
                context.setShouldAntialias(false)
                context.scaleBy(x: canvasScale, y: canvasScale)
                context.translateBy(x: 0, y: 512 / canvasScale - 276)
                func drawLeg(_ leg: Int) {
                    let foot = gait.foot(at: time, leg: leg)
                    func offset(_ y: CGFloat) -> CGPoint {
                        let weight = min(1, max(0, (y - hips[leg]) / (ankles[leg] - hips[leg])))
                        let bend: CGFloat = leg == 0 || leg == 3 ? 0.22 : -0.28
                        return CGPoint(x: foot.x / canvasScale * weight + bend * -foot.y / canvasScale * sin(.pi * weight),
                                       y: CGFloat(bob) * (1 - weight) + foot.y / canvasScale * weight)
                    }
                    // Shear narrow textured strips through the joints; the entire paw moves rigidly.
                    let rows = Array(stride(from: CGFloat(188), to: ankles[leg], by: 5)) + [ankles[leg], 280]
                    for (y, end) in zip(rows, rows.dropFirst()) {
                        let height = end - y
                        let top = offset(y), bottom = offset(end)
                        let shear = (bottom.x - top.x) / height
                        let scaleY = 1 + (bottom.y - top.y) / height
                        context.saveGState()
                        context.concatenate(CGAffineTransform(a: 1, b: 0, c: shear, d: scaleY,
                                                              tx: top.x - shear * y, ty: top.y + (1 - scaleY) * y))
                        context.clip(to: CGRect(x: 0, y: y, width: 313, height: height))
                        legs[leg].draw(in: sourceBounds)
                        context.restoreGState()
                    }
                }
                drawLeg(0)
                drawLeg(1)
                torso.draw(in: sourceBounds.offsetBy(dx: 0, dy: bob))
                drawLeg(2)
                drawLeg(3)
            }.cgImage
            if let key = cruiseFrame, let frame { cruiseFrames[key] = frame }
            return frame
        }
        cachedGait = gait
        cachedFrames = frames
        return frames
    }
}

private final class TeoRigArtwork {
    static let canvas = CGRect(x: 0, y: 0, width: 640, height: 640)
    let body: CGImage?
    let head: CGImage?
    let tail: CGImage?
    let eyes: [CGImage?]
    let eyeRects: [CGRect]
    let headPivot: CGPoint
    let bodyPivot: CGPoint
    let tailPivot: CGPoint

    static let seated = TeoRigArtwork(
        asset: "TeoStanding", drawingRect: canvas,
        headOutline: [(0, 0), (1, 0), (1, 0.495), (0, 0.495)],
        tailOutline: [(0.726, 0.69), (0.75, 0.65), (0.75, 0.60), (0.83, 0.60),
                      (0.84, 0.79), (0.73, 0.79), (0.726, 0.76)],
        headJoint: (0.48, 0.485), bodyJoint: (0.50, 0.835), tailJoint: (0.737, 0.758),
        eyeBoxes: [(0.379, 0.328, 0.069, 0.084), (0.526, 0.324, 0.064, 0.082)],
        furBox: (0.455, 0.30, 0.06, 0.08),
        underlaps: [(0.35, 0.455, 0.27, 0.08), (0.711, 0.702, 0.047, 0.074)]
    )

    static let resting = TeoRigArtwork(
        asset: "TeoLaying", drawingRect: CGRect(x: -45, y: -35, width: 730, height: 730),
        headOutline: [(0, 0), (0.52, 0), (0.52, 0.333), (0.59, 0.405), (0.63, 0.47),
                      (0.67, 0.55), (0.67, 0.59), (0.61, 0.615), (0.55, 0.585),
                      (0.47, 0.62), (0.37, 0.635), (0.24, 0.579), (0, 0.62)],
        headJoint: (0.40, 0.605), bodyJoint: (0.59, 0.69),
        eyeBoxes: [(0.281, 0.469, 0.063, 0.079), (0.424, 0.461, 0.063, 0.079)],
        furBox: (0.351, 0.43, 0.06, 0.06),
        underlaps: [(0.26, 0.51, 0.34, 0.17), (0.48, 0.33, 0.15, 0.18),
                    (0.50, 0.42, 0.17, 0.19), (0.54, 0.55, 0.13, 0.09)]
    )

    static let listening = TeoRigArtwork(
        asset: "TeoPlaying", drawingRect: canvas,
        headOutline: [(0, 0), (0.73, 0), (0.73, 0.37), (0.67, 0.42), (0.66, 0.45),
                      (0.605, 0.48), (0.56, 0.50), (0.40, 0.54), (0.34, 0.52), (0, 0.52)],
        tailOutline: [(0.71, 0.43), (0.735, 0.37), (0.88, 0.37),
                      (0.88, 0.61), (0.79, 0.635), (0.72, 0.585)],
        headJoint: (0.47, 0.515), bodyJoint: (0.53, 0.85), tailJoint: (0.758, 0.561),
        eyeBoxes: [(0.3509, 0.3469, 0.0678, 0.0821), (0.4936, 0.3158, 0.0686, 0.0821)],
        furBox: (0.44, 0.25, 0.06, 0.06),
        underlaps: [(0.35, 0.48, 0.24, 0.10), (0.47, 0.465, 0.18, 0.095),
                    (0.70, 0.50, 0.13, 0.13)]
    )

    static let curious = TeoRigArtwork(
        asset: "TeoWaiting", drawingRect: CGRect(x: -78, y: 35, width: 750, height: 562.5),
        headOutline: [(0, 0), (0.70, 0), (0.70, 0.43), (0.63, 0.47), (0.615, 0.49),
                      (0.605, 0.535), (0.58, 0.57), (0.55, 0.60), (0.44, 0.645),
                      (0.34, 0.65), (0.27, 0.62), (0, 0.64)],
        tailOutline: [(0.814, 0.598), (0.826, 0.55), (0.849, 0.511), (0.88, 0.52),
                      (0.906, 0.575), (0.901, 0.676), (0.83, 0.69)],
        headJoint: (0.435, 0.625), bodyJoint: (0.65, 0.807), tailJoint: (0.83, 0.649),
        eyeBoxes: [(0.3094, 0.4309, 0.0587, 0.0921), (0.4434, 0.4042, 0.0601, 0.0939)],
        furBox: (0.38, 0.36, 0.06, 0.06),
        underlaps: [(0.30, 0.59, 0.28, 0.10), (0.47, 0.47, 0.18, 0.20),
                    (0.80, 0.59, 0.06, 0.09)]
    )

    private init(asset: String, drawingRect: CGRect,
                 headOutline: [(Double, Double)], tailOutline: [(Double, Double)] = [],
                 headJoint: (Double, Double), bodyJoint: (Double, Double), tailJoint: (Double, Double) = (0, 0),
                 eyeBoxes: [(Double, Double, Double, Double)], furBox: (Double, Double, Double, Double),
                 underlaps: [(Double, Double, Double, Double)]) {
        let original = UIImage(named: asset)
        func point(_ p: (Double, Double)) -> CGPoint {
            CGPoint(x: drawingRect.minX + p.0 * drawingRect.width, y: drawingRect.minY + p.1 * drawingRect.height)
        }
        func pivot(_ p: (Double, Double)) -> CGPoint {
            let p = point(p)
            return CGPoint(x: p.x / 640, y: p.y / 640)
        }
        func box(_ r: (Double, Double, Double, Double)) -> CGRect {
            CGRect(origin: point((r.0, r.1)), size: CGSize(width: r.2 * drawingRect.width, height: r.3 * drawingRect.height))
        }
        func path(_ points: [(Double, Double)]) -> UIBezierPath {
            let path = UIBezierPath()
            for (index, p) in points.enumerated() {
                if index == 0 { path.move(to: point(p)) } else { path.addLine(to: point(p)) }
            }
            path.close()
            return path
        }
        func render(_ drawing: (CGContext) -> Void) -> CGImage? {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(bounds: Self.canvas, format: format).image { drawing($0.cgContext) }.cgImage
        }
        let headShape = path(headOutline)
        let tailShape = path(tailOutline)
        let eyeRects = eyeBoxes.map(box)
        let fur = original?.cgImage.flatMap { source -> UIImage? in
            let crop = CGRect(x: furBox.0 * Double(source.width), y: furBox.1 * Double(source.height),
                              width: furBox.2 * Double(source.width), height: furBox.3 * Double(source.height))
            return source.cropping(to: crop).map { UIImage(cgImage: $0) }
        }
        headPivot = pivot(headJoint)
        bodyPivot = pivot(bodyJoint)
        tailPivot = pivot(tailJoint)
        self.eyeRects = eyeRects
        tail = tailOutline.isEmpty ? nil : render { _ in tailShape.addClip(); original?.draw(in: drawingRect) }
        body = render { context in
            original?.draw(in: drawingRect)
            context.setBlendMode(.clear)
            for shape in [headShape, tailShape] { shape.fill() }
            context.setBlendMode(.normal)
            // Textured overlaps keep the neck and shoulder connected as the head moves.
            for patch in underlaps.map(box) {
                context.saveGState()
                UIBezierPath(ovalIn: patch).addClip()
                fur?.draw(in: patch)
                context.restoreGState()
            }
        }
        head = render { context in
            headShape.addClip()
            original?.draw(in: drawingRect)
            for eye in eyeRects {
                context.saveGState()
                UIBezierPath(ovalIn: eye).addClip()
                fur?.draw(in: eye)
                context.restoreGState()
            }
        }
        eyes = eyeRects.map { eye in render { _ in UIBezierPath(ovalIn: eye).addClip(); original?.draw(in: drawingRect) } }
    }
}
