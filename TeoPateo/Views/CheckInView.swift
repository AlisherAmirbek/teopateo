import SwiftUI

struct CheckInView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var store: TeoPateoStore
    @State private var step: Step = .mood
    @State private var checkInDate = Date()
    @State private var mood = 5.0
    @State private var stress = 5.0
    @State private var confidence = 5.0
    @State private var smokedToday: Bool?
    @State private var cigarettesSmoked = 1
    @State private var triggers: Set<String> = []
    @State private var slipNote = ""
    @State private var slipContext = ""
    @State private var recoveryAction = ""
    @State private var hasLoaded = false
    @State private var saveError: String?
    @State private var movingForward = true
    @State private var didSave = false
    @FocusState private var isEditingText: Bool
    @AccessibilityFocusState private var focusedElement: FocusTarget?

    private enum Step: Int {
        case mood, stress, confidence, smoking, count
        case triggers, context, note, recovery, review, saved

        var isOptional: Bool { [.triggers, .context, .note, .recovery].contains(self) }
    }

    private enum FocusTarget: Hashable { case question, error }

    var body: some View {
        GeometryReader { proxy in
            let metrics = AdaptiveScreenMetrics(
                width: proxy.size.width,
                horizontalSizeClass: horizontalSizeClass,
                dynamicTypeSize: dynamicTypeSize
            )

            ZStack {
                QuitTheme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    navigation
                        .padding(.horizontal, metrics.horizontalPadding)
                    ScrollViewReader { scroll in
                        ScrollView {
                            VStack(spacing: Spacing.md) {
                                companion
                                    .id("question")
                                ZStack(alignment: .top) {
                                    VStack(spacing: Spacing.lg) {
                                        introduction
                                        answer
                                        if let saveError {
                                            Text(saveError)
                                                .font(.quitBody)
                                                .foregroundColor(QuitTheme.cocoa)
                                                .accessibilityFocused($focusedElement, equals: .error)
                                                .accessibilityIdentifier("checkin-save-error")
                                        }
                                    }
                                    .id(step)
                                    .transition(questionTransition)
                                }
                                .animation(questionAnimation, value: step)
                            }
                            .padding(.horizontal, metrics.horizontalPadding)
                            .padding(.vertical, Spacing.lg)
                            .frame(maxWidth: metrics.readingMaxWidth)
                            .frame(maxWidth: .infinity)
                        }
                        .clipped()
                        .accessibilityIdentifier("checkin-scroll-view")
                        .onChange(of: step) { _ in scroll.scrollTo("question", anchor: .top) }
                    }
                    footer
                        .padding(.horizontal, metrics.horizontalPadding)
                        .padding(.bottom, Spacing.md)
                        .frame(maxWidth: metrics.readingMaxWidth)
                }
            }
        }
        .onAppear {
            if !hasLoaded || step == .saved {
                loadToday()
                hasLoaded = true
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active && step == .saved && !isCurrentDay { loadToday() }
        }
    }

    private var navigation: some View {
        HStack {
            Button { back() } label: {
                Image(systemName: "chevron.left")
                    .font(.quitHeadline)
                    .frame(width: 44, height: 44)
                    .background(QuitTheme.peachSoft, in: Circle())
            }
            .accessibilityLabel("Previous question")
            .accessibilityIdentifier("checkin-back-button")
            .opacity(step == .mood || step == .saved ? 0 : 1)
            .disabled(step == .mood || step == .saved)
            .accessibilityHidden(step == .mood || step == .saved)
            Spacer()
            Text(step == .saved ? "Your check-in" : "A moment with Teo")
                .font(.quitLabel)
            Spacer()
            Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
        }
        .foregroundColor(QuitTheme.cocoa)
        .padding(.top, Spacing.sm)
    }

    private var companion: some View {
        TeoMascotView(
            expression: didSave && step == .saved ? .happy : .listening,
            reactionToken: step.rawValue
        )
        .frame(height: dynamicTypeSize.isAccessibilitySize ? 100 : 150)
        .accessibilityHidden(true)
    }

    private var questionAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.12) : .timingCurve(0.23, 1, 0.32, 1, duration: 0.22)
    }

    private var questionTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(x: movingForward ? 18 : -18).combined(with: .opacity),
            removal: .offset(x: movingForward ? -12 : 12).combined(with: .opacity)
        )
    }

    private var introduction: some View {
        VStack(spacing: Spacing.md) {
            if let progress {
                Text(progress)
                    .font(.quitLabel)
                    .foregroundColor(QuitTheme.muted)
            }
            Text(question)
                .font(.quitDisplay)
                .foregroundColor(QuitTheme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focusedElement, equals: .question)
                .id(step)
                .onAppear { focusedElement = .question }
            if let guidance {
                Text(guidance)
                    .font(.quitInput)
                    .foregroundColor(QuitTheme.muted)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var answer: some View {
        switch step {
        case .mood:
            rating("Mood", value: $mood, visual: .weather, descriptions: [
                "Really rough", "Rough", "Low", "A bit low", "Okay",
                "Alright", "Pretty good", "Good", "Really good", "Great",
            ])
        case .stress:
            rating("Stress", value: $stress, visual: .waves, descriptions: ["Calm", "Some tension", "A lot"])
        case .confidence:
            rating("Confidence", value: $confidence, visual: .sprout, descriptions: ["Need support", "Building", "Ready"])
        case .smoking:
            VStack(spacing: Spacing.smd) {
                smokeChoice("No smoke", value: false)
                smokeChoice("I smoked", value: true)
            }
        case .count:
            Stepper("\(cigarettesSmoked)", value: $cigarettesSmoked, in: 1...80)
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .accessibilityLabel("Cigarettes today")
                .accessibilityValue("\(cigarettesSmoked)")
                .padding(.vertical, Spacing.lg)
                .accessibilityIdentifier("checkin-cigarette-count")
        case .triggers:
            FlexibleTags(items: store.cravingTriggerOptions, selected: $triggers)
        case .context:
            TextField("For example, during my lunch break", text: $slipContext)
                .textFieldStyle(QuietFieldStyle())
                .focused($isEditingText)
                .accessibilityLabel("Smoking context")
                .accessibilityIdentifier("checkin-slip-context-field")
        case .note:
            TextEditor(text: $slipNote)
                .quietEditor(minHeight: 120)
                .focused($isEditingText)
                .accessibilityLabel("Reflection note")
                .accessibilityIdentifier("checkin-slip-note-editor")
        case .recovery:
            TextField("One small action", text: $recoveryAction)
                .textFieldStyle(QuietFieldStyle())
                .focused($isEditingText)
                .accessibilityLabel("Next action")
                .accessibilityIdentifier("checkin-recovery-action-field")
        case .review:
            review
        case .saved:
            CheckInSavedSummary(focus: store.dailyFocus)
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Spacing.smd) { reviewTiles }
            } else {
                HStack(spacing: Spacing.smd) { reviewTiles }
            }
            smokingSummary
            if smokedToday == true {
                let details = [
                    ("Triggers", triggers.sorted().joined(separator: ", ")),
                    ("Context", slipContext),
                    ("Note", slipNote),
                    ("Next action", recoveryAction),
                ].filter { !$0.1.isEmpty }
                if !details.isEmpty {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        ForEach(details, id: \.0) { summaryLine($0.0, value: $0.1) }
                    }
                    .quietCard()
                }
                Button("Add a little context") { go(to: .triggers) }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityIdentifier("checkin-add-context-button")
            }
        }
    }

    private var reviewTiles: some View {
        Group {
            reviewTile("Mood", score: mood)
            reviewTile("Stress", score: stress)
            reviewTile("Confidence", score: confidence)
        }
    }

    private func reviewTile(_ title: String, score: Double) -> some View {
        VStack(spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(Int(score))").font(.quitDisplay).monospacedDigit()
                Text("/10").font(.quitSubhead).foregroundColor(QuitTheme.muted)
            }
            ProgressView(value: score, total: 10)
                .tint(QuitTheme.cocoa)
            Text(title).font(.quitSubhead).foregroundColor(QuitTheme.muted)
        }
        .foregroundColor(QuitTheme.ink)
        .padding(Spacing.md)
        .frame(maxWidth: .infinity)
        .background(QuitSurface())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(L10n.scoreValue(Int(score)))
    }

    // Sage when smoke-free, warm peach when not: a cue, never a warning colour.
    private var smokingSummary: some View {
        let smoked = smokedToday == true
        return HStack(spacing: Spacing.smd) {
            Image(systemName: smoked ? "smoke" : "leaf")
                .font(.system(size: IconSize.discGlyph, weight: .bold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: IconSize.disc, height: IconSize.disc)
                .background(QuitTheme.paper, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(smoked ? "\(cigarettesSmoked) cigarette\(cigarettesSmoked == 1 ? "" : "s")" : "Smoke-free")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.ink)
                if let target = store.taperTarget(on: checkInDate) {
                    Text("Your plan's target: \(Int(target)) cigarettes.")
                        .font(.quitSubhead)
                        .foregroundColor(QuitTheme.muted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(smoked ? QuitTheme.peachSoft : QuitTheme.sage.opacity(0.28), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func summaryLine(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(label).font(.quitLabel).foregroundColor(QuitTheme.muted)
            Text(value).font(.quitBody).foregroundColor(QuitTheme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        VStack(spacing: Spacing.xs) {
            if step.isOptional {
                Button("Skip for now") { advance() }
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("checkin-skip-button")
            }
            Button {
                if step == .review { save() }
                else if step == .saved {
                    if !isCurrentDay { loadToday() }
                    go(to: .mood)
                }
                else { advance() }
            } label: {
                Text(step == .review ? "Save check-in" : step == .saved ? (isCurrentDay ? "Edit today's check-in" : "Check in for today") : "Continue")
            }
            .buttonStyle(PrimaryActionButtonStyle(symbol: step == .review ? "checkmark" : step == .saved ? "pencil" : "arrow.right", quiet: step == .saved))
            .disabled(step == .smoking && smokedToday == nil)
            .accessibilityIdentifier(step == .review ? "checkin-save-button" : step == .saved ? "checkin-edit-button" : "checkin-next-button")
        }
    }

    private func rating(_ label: String, value: Binding<Double>, visual: RatingVisual? = nil, descriptions: [String]) -> some View {
        // ten labels map one per score; three map to low / middle / high
        let band = descriptions.count == 10
            ? Int(value.wrappedValue) - 1
            : value.wrappedValue <= 3 ? 0 : value.wrappedValue <= 7 ? 1 : 2
        let position = Binding(
            get: { CheckInRatingScale.position(for: value.wrappedValue) },
            set: { value.wrappedValue = CheckInRatingScale.score(at: $0) }
        )
        return VStack(spacing: Spacing.md) {
            VStack(spacing: Spacing.xs) {
                if let visual {
                    Group {
                        switch visual {
                        case .weather: MoodWeather(score: value.wrappedValue)
                        case .waves: StressWaves(score: value.wrappedValue, moving: !reduceMotion)
                        case .sprout: ConfidenceSprout(score: value.wrappedValue, moving: !reduceMotion)
                        }
                    }
                        .frame(width: 108, height: 108)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: value.wrappedValue)
                        .accessibilityHidden(true)
                }
                Text("\(Int(value.wrappedValue))")
                    .font(.system(size: visual != nil ? 44 : 64, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(QuitTheme.cocoa)
                    .accessibilityHidden(true)
                ZStack {
                    ForEach(Array(descriptions.enumerated()), id: \.offset) { index, description in
                        Text(description)
                            .font(.quitSection)
                            .foregroundColor(QuitTheme.muted)
                            .multilineTextAlignment(.center)
                            .opacity(index == band ? 1 : 0)
                            .accessibilityHidden(index != band)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .animation(.easeInOut(duration: 0.3), value: band)
            }
            Slider(value: position, in: 0...1)
                .tint(QuitTheme.cocoa)
                .accessibilityLabel(label)
                .accessibilityValue(L10n.scoreValue(Int(value.wrappedValue)))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: value.wrappedValue = min(10, value.wrappedValue + 1)
                    case .decrement: value.wrappedValue = max(1, value.wrappedValue - 1)
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("checkin-rating-slider")
                .onChange(of: Int(value.wrappedValue)) { _ in Haptics.selection() }
        }
        .padding(.vertical, Spacing.sm)
    }

    private func smokeChoice(_ title: String, value: Bool) -> some View {
        let selected = smokedToday == value
        return Button {
            smokedToday = value
            Haptics.selection()
        } label: {
            HStack(spacing: Spacing.md) {
                Text(title).font(.quitSection)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.quitTitle)
                    .foregroundColor(selected ? QuitTheme.cocoa : QuitTheme.muted)
                    .accessibilityHidden(true)
            }
            .foregroundColor(QuitTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 64)
            .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityValue(L10n.selectedState(selected))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("checkin-choice-\(title)")
    }

    private var progress: String? {
        if !isCurrentDay { return "\(step == .saved ? "Saved for" : "Checking in for") \(checkInDate.formatted(date: .abbreviated, time: .omitted))" }
        if step == .saved { return "Saved" }
        if step == .review { return "Today" }
        if step.isOptional { return "Optional" }
        if step == .count { return "Last one" }
        return nil
    }

    private var question: String {
        switch step {
        case .mood: return "How are you feeling today?"
        case .stress: return "How stressed are you?"
        case .confidence: return "Ready for the next craving?"
        case .smoking: return "Have you smoked today?"
        case .count: return "How many cigarettes today?"
        case .triggers: return "What brought on the urge?"
        case .context: return "Where were you?"
        case .note: return "Anything to remember?"
        case .recovery: return "What could help next time?"
        case .review: return "Your day so far"
        case .saved: return "Thanks for checking in."
        }
    }

    private var guidance: String? {
        switch step {
        case .count: return "An estimate is fine."
        case .triggers: return "Pick any that fit."
        case .recovery: return "Keep it small."
        default: return nil
        }
    }

    private func advance() {
        switch step {
        case .mood: go(to: .stress)
        case .stress: go(to: .confidence)
        case .confidence: go(to: .smoking)
        case .smoking: if let smokedToday { go(to: smokedToday ? .count : .review) }
        case .count, .recovery: go(to: .review)
        case .triggers: go(to: .context)
        case .context: go(to: .note)
        case .note: go(to: .recovery)
        case .review, .saved: break
        }
    }

    private func back() {
        switch step {
        case .mood, .saved: break
        case .stress: go(to: .mood, forward: false)
        case .confidence: go(to: .stress, forward: false)
        case .smoking: go(to: .confidence, forward: false)
        case .count: go(to: .smoking, forward: false)
        case .review: go(to: smokedToday == true ? .count : .smoking, forward: false)
        case .triggers: go(to: .review, forward: false)
        case .context: go(to: .triggers, forward: false)
        case .note: go(to: .context, forward: false)
        case .recovery: go(to: .note, forward: false)
        }
    }

    private func go(to next: Step, forward: Bool = true) {
        isEditingText = false
        focusedElement = nil
        movingForward = forward
        step = next
    }

    private func loadToday() {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            didSave = false
            guard let checkIn = store.todayCheckIn else {
                checkInDate = store.currentCheckInDate
                if step == .saved {
                    mood = 5
                    stress = 5
                    confidence = 5
                    smokedToday = nil
                    cigarettesSmoked = 1
                    triggers = []
                    slipContext = ""
                    slipNote = ""
                }
                recoveryAction = store.currentQuitPlan.slipRecoveryPlan.defaultRecoveryAction
                step = .mood
                return
            }
            checkInDate = checkIn.date
            mood = checkIn.mood
            stress = checkIn.stress
            confidence = checkIn.confidence
            smokedToday = checkIn.smokedToday
            cigarettesSmoked = max(checkIn.cigarettesSmoked, 1)
            slipNote = checkIn.slipNote
            let reflection = store.slipEvents.first { $0.id == checkIn.id }
            triggers = Set(reflection?.selectedTriggers ?? [])
            slipContext = reflection?.context ?? ""
            recoveryAction = reflection?.recoveryAction ?? store.currentQuitPlan.slipRecoveryPlan.defaultRecoveryAction
            step = .saved
        }
    }

    private func save() {
        store.mood = mood
        store.stress = stress
        store.confidence = confidence
        store.smokedToday = smokedToday
        store.cigarettesSmoked = cigarettesSmoked
        store.selectedSlipTriggers = triggers
        guard store.saveCheckIn(date: checkInDate, slipNote: slipNote, slipContext: slipContext, recoveryAction: recoveryAction) else {
            saveError = "I couldn't save this yet. Your answers are still here. Please try again."
            focusedElement = .error
            return
        }
        saveError = nil
        didSave = true
        Haptics.success()
        go(to: .saved)
    }

    private var isCurrentDay: Bool {
        Calendar.current.isDate(checkInDate, inSameDayAs: store.currentCheckInDate)
    }
}

/// After saving: a check badge that pops in, then today's focus on a warm card.
private struct CheckInSavedSummary: View {
    let focus: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle().fill(QuitTheme.sage.opacity(0.45))
                Circle().strokeBorder(QuitTheme.sage, lineWidth: 3)
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundColor(QuitTheme.cocoa)
            }
            .frame(width: 84, height: 84)
            .scaleEffect(shown || reduceMotion ? 1 : 0.4)
            .opacity(shown || reduceMotion ? 1 : 0)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Label("Today's focus", systemImage: "scope")
                    .font(.quitLabel)
                    .foregroundColor(QuitTheme.muted)
                Text(focus)
                    .font(.quitSection)
                    .foregroundColor(QuitTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Spacing.md)
            .padding(.leading, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuitTheme.peachSoft, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(QuitTheme.cocoa.opacity(0.6))
                    .frame(width: 4)
                    .padding(.vertical, Spacing.md)
                    .padding(.leading, 8)
            }
            .riseIn(0.15)
            .accessibilityElement(children: .combine)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { shown = true }
        }
    }
}

private enum RatingVisual { case weather, waves, sprout }

/// Readiness as a plant: a bare shoot at 1 that grows taller, puts out leaves, and flowers by 10.
/// It grows in place between scores and sways a little, more steadily the readier you feel.
private struct ConfidenceSprout: View {
    let score: Double
    let moving: Bool

    var body: some View {
        let s = (score - 1) / 9
        let stem = 12 + 46 * s
        let base: Double = 40  // soil sits low so the grown plant and fruit centre in the circle
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { context in
            let time = moving ? context.date.timeIntervalSinceReferenceDate : 0
            ZStack {
                Circle().fill(QuitTheme.muted.opacity(0.14))
                Circle().fill(QuitTheme.sage.opacity(0.06 + 0.22 * s))
                Capsule().fill(QuitTheme.cocoa.opacity(0.14))
                    .frame(width: 46, height: 7)
                    .offset(y: base + 2)
                ZStack {
                    Capsule().fill(QuitTheme.sage)
                        .frame(width: 4, height: stem)
                        .offset(y: base - stem / 2)
                    leaf(grown: ramp(s - 0.08, over: 0.25), left: true)
                        .offset(y: base - stem * 0.32)
                    leaf(grown: ramp(s - 0.3, over: 0.25), left: false)
                        .offset(y: base - stem * 0.56)
                    leaf(grown: ramp(s - 0.52, over: 0.25), left: true)
                        .offset(y: base - stem * 0.8)
                    // the fruit ripens from 8 and is at its fullest at 10
                    let fruit = 26 * ramp(s - 0.6, over: 0.4)
                    Circle().fill(SceneColor.sun)
                        .frame(width: max(0.001, fruit), height: max(0.001, fruit))
                        .offset(y: base - stem - fruit * 0.35)
                }
                .rotationEffect(.degrees(3 * sin(time * 1.3)), anchor: UnitPoint(x: 0.5, y: 0.5 + base / 108))
            }
            .clipShape(Circle())
        }
    }

    /// A plain oval leaf growing out from the stem and tilted upward.
    private func leaf(grown: Double, left: Bool) -> some View {
        Ellipse().fill(QuitTheme.sage)
            .frame(width: 18, height: 9)
            .scaleEffect(max(0.001, grown), anchor: left ? .trailing : .leading)
            .rotationEffect(.degrees(left ? 28 : -28), anchor: left ? .trailing : .leading)
            .offset(x: left ? -9 : 9)
    }

    private func ramp(_ x: Double, over width: Double) -> Double { min(1, max(0, x / width)) }
}

/// Stress as water: a calm, slow ripple at 1 that grows choppier and warmer toward 10.
/// The lines drift on their own; a new score reshapes them in place rather than swapping a picture.
private struct StressWaves: View {
    let score: Double
    let moving: Bool

    var body: some View {
        let s = (score - 1) / 9
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { context in
            let time = moving ? context.date.timeIntervalSinceReferenceDate : 0
            ZStack {
                Circle().fill(QuitTheme.muted.opacity(0.14))
                Circle().fill(QuitTheme.peach.opacity(0.6 * s))
                ForEach(0..<3) { line in
                    let wave = StressWave(amplitude: 2 + 9 * s, cycles: 1.2 + 1.8 * s, jag: s,
                                          phase: time * 1.6 + Double(line) * 0.9)
                    let style = StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                    ZStack {
                        wave.stroke(QuitTheme.sage, style: style)
                        wave.stroke(SceneColor.sun, style: style).opacity(s)
                    }
                    .frame(height: 30)
                    .offset(y: CGFloat(line - 1) * 18)
                    .opacity(line == 1 ? 1 : 0.4)
                }
            }
            .clipShape(Circle())
        }
    }
}

/// One wavy line; its height, tightness and roughness animate between scores.
private struct StressWave: Shape {
    var amplitude: Double
    var cycles: Double
    var jag: Double
    var phase: Double

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(amplitude, cycles), jag) }
        set { amplitude = newValue.first.first; cycles = newValue.first.second; jag = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let steps = 72
        for step in 0...steps {
            let f = Double(step) / Double(steps)
            let angle = f * cycles * 2 * .pi
            // a second, faster ripple roughens the line as stress rises; the envelope settles it near the rim
            let height = sin(angle + phase) + 0.45 * jag * sin(2.7 * angle - 1.6 * phase)
            let envelope = 0.35 + 0.65 * sin(.pi * f)
            let point = CGPoint(x: rect.minX + f * rect.width, y: rect.midY + amplitude * envelope * height)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}

/// Mood as weather rather than a face: storm at 1, rain, cloud, sun peeking out, full sun at 10.
/// The disc behind warms from a cool grey to peach as the score rises.
/// One weather scene whose parts drift with the score: rain gathers, the cloud darkens, the sun rises, the sky clears.
/// Every part stays on screen and only moves or fades, so a new score evolves the weather instead of swapping icons.
private struct MoodWeather: View {
    let score: Double

    var body: some View {
        let t = (score - 1) / 9
        let storm = ramp(0.2 - t, over: 0.1)
        let rain = ramp(0.4 - t, over: 0.3)
        let gloom = ramp(0.5 - t, over: 0.5)
        // From 6 up the sun takes over early and the cloud turns pale and steps aside, so "good" reads as bright.
        let sun = ramp(t - 0.45, over: 0.22)
        let bright = ramp(t - 0.45, over: 0.3)
        let clear = ramp(t - 0.9, over: 0.1)
        let high = ramp(t - 0.75, over: 0.14)  // 9 and up: the sun outgrows the cloud
        let warm = ramp(t - 0.55, over: 0.12)  // 7 and up: a fuller sun, nudged inward so its rays stay in the circle
        let nine = high - clear  // at 9 the pair sits a little lower-left; at 10 the sun recentres
        let sunScale: Double = 0.5 + 0.6 * sun + 0.15 * warm + 0.25 * high + 0.25 * clear
        let inward: Double = 4 * warm * (1 - clear)
        let sunX: Double = 16 * (1 - clear) - inward - 8 * nine
        let sunY: Double = 10 - 24 * sun + inward + 14 * clear + 6 * nine
        ZStack {
            Circle().fill(QuitTheme.muted.opacity(0.14))
            Circle().fill(QuitTheme.peach.opacity(t))
            sunDisc(rotation: 60 * sun, scale: sunScale, x: sunX, y: sunY).opacity(sun)
            ZStack {
                Image(systemName: "cloud.fill").foregroundColor(QuitTheme.paper)  // solid backing, so the sun never shows through
                Image(systemName: "cloud.fill").foregroundColor(QuitTheme.muted.opacity(0.8))
                Image(systemName: "cloud.fill").foregroundColor(QuitTheme.cocoa).opacity(0.4 * gloom)
                Image(systemName: "cloud.fill").foregroundColor(.white).opacity(0.7 * bright)
            }
            .font(.system(size: 54, weight: .semibold))
            .scaleEffect(1 - 0.25 * bright - 0.1 * high)
            .offset(x: -12 * bright - 22 * clear - 8 * nine, y: -10 * rain + 10 * bright + 6 * clear + 6 * nine)
            // Flatten the stacked tints first, or fading them separately lets the grey base show through as the cloud leaves.
            .compositingGroup()
            .opacity(1 - clear)
            // From 7 the sun steps in front of the cloud: an identical copy fades in over it, so the swap never jumps.
            sunDisc(rotation: 60 * sun, scale: sunScale, x: sunX, y: sunY).opacity(sun * warm)
            ForEach(0..<3) { i in
                let drop = ramp(rain * 3 - Double(i), over: 1)
                Capsule()
                    .fill(QuitTheme.sage)
                    .frame(width: 4, height: 11)
                    .rotationEffect(.degrees(18))
                    .offset(x: CGFloat(i - 1) * 13 - 9 * storm, y: 18 + 6 * drop)
                    .opacity(drop)
            }
            Image(systemName: "bolt.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(SceneColor.sun)
                .scaleEffect(0.6 + 0.4 * storm)
                .offset(x: 20, y: 24)
                .opacity(storm)
        }
        .clipShape(Circle())
    }

    private func ramp(_ x: Double, over width: Double) -> Double { min(1, max(0, x / width)) }

    private func sunDisc(rotation: Double, scale: Double, x: Double, y: Double) -> some View {
        Image(systemName: "sun.max.fill")
            .font(.system(size: 40, weight: .semibold))
            .foregroundColor(SceneColor.sun)
            .rotationEffect(.degrees(rotation))
            .scaleEffect(scale)
            .offset(x: x, y: y)
    }
}

enum CheckInRatingScale {
    // Center 5 visually while preserving the saved 1–10 scores and both endpoints.
    static func position(for score: Double) -> Double {
        score <= 5 ? (score - 1) / 8 : score / 10
    }

    static func score(at position: Double) -> Double {
        let score = position <= 0.5 ? 1 + position * 8 : position * 10
        return min(10, max(1, score.rounded()))
    }
}
