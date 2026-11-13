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
            Text(progress)
                .font(.quitLabel)
                .foregroundColor(QuitTheme.muted)
            Text(question)
                .font(.quitTitle)
                .foregroundColor(QuitTheme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focusedElement, equals: .question)
                .id(step)
                .onAppear { focusedElement = .question }
            Text(guidance)
                .font(.quitBody)
                .foregroundColor(QuitTheme.muted)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var answer: some View {
        switch step {
        case .mood:
            rating("Mood", value: $mood, low: "Feeling low", high: "Feeling good",
                   descriptions: ["A difficult day", "Somewhere in between", "Feeling good"])
        case .stress:
            rating("Stress", value: $stress, low: "Very little", high: "A lot",
                   descriptions: ["Feeling calm", "Some tension", "A lot on my mind"])
        case .confidence:
            rating("Confidence", value: $confidence, low: "Not confident", high: "Very confident",
                   descriptions: ["Need some support", "Building confidence", "Feeling ready"])
        case .smoking:
            VStack(spacing: Spacing.smd) {
                smokeChoice("No smoke", value: false)
                smokeChoice("I smoked", value: true)
            }
        case .count:
            Stepper("Cigarettes today: \(cigarettesSmoked)", value: $cigarettesSmoked, in: 1...80)
                .font(.quitHeadline)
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
            VStack(spacing: Spacing.sm) {
                Image(systemName: "checkmark.circle")
                    .font(.quitDisplay)
                    .foregroundColor(QuitTheme.cocoa)
                    .accessibilityHidden(true)
                Text(store.dailyFocus)
                    .font(.quitBody)
                    .foregroundColor(QuitTheme.muted)
                    .multilineTextAlignment(.center)
            }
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
            .buttonStyle(PrimaryActionButtonStyle(symbol: step == .review ? "checkmark" : step == .saved ? "pencil" : "arrow.right"))
            .disabled(step == .smoking && smokedToday == nil)
            .accessibilityIdentifier(step == .review ? "checkin-save-button" : step == .saved ? "checkin-edit-button" : "checkin-next-button")
        }
    }

    private func rating(_ label: String, value: Binding<Double>, low: String, high: String, descriptions: [String]) -> some View {
        let band = value.wrappedValue <= 3 ? 0 : value.wrappedValue <= 7 ? 1 : 2
        let position = Binding(
            get: { CheckInRatingScale.position(for: value.wrappedValue) },
            set: { value.wrappedValue = CheckInRatingScale.score(at: $0) }
        )
        return VStack(spacing: Spacing.md) {
            VStack(spacing: Spacing.xs) {
                Text("\(Int(value.wrappedValue))")
                    .font(.quitDisplay)
                    .monospacedDigit()
                    .foregroundColor(QuitTheme.cocoa)
                    .accessibilityHidden(true)
                ZStack {
                    ForEach(Array(descriptions.enumerated()), id: \.offset) { index, description in
                        Text(description)
                            .font(.quitSubhead)
                            .foregroundColor(QuitTheme.muted)
                            .multilineTextAlignment(.center)
                            .opacity(index == band ? 1 : 0)
                            .accessibilityHidden(index != band)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .animation(.easeOut(duration: 0.12), value: band)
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
            HStack(alignment: .top) {
                Text("1 · \(low)")
                Spacer(minLength: Spacing.md)
                Text("10 · \(high)").multilineTextAlignment(.trailing)
            }
            .font(.quitSubhead)
            .foregroundColor(QuitTheme.muted)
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
                Text(title).font(.quitHeadline)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.quitTitle)
                    .foregroundColor(selected ? QuitTheme.cocoa : QuitTheme.muted)
                    .accessibilityHidden(true)
            }
            .foregroundColor(QuitTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityValue(L10n.selectedState(selected))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("checkin-choice-\(title)")
    }

    private var progress: String {
        if !isCurrentDay { return "\(step == .saved ? "Saved for" : "Checking in for") \(checkInDate.formatted(date: .abbreviated, time: .omitted))" }
        if step == .saved { return "Saved for today" }
        if step == .review { return "A look at today" }
        if step.isOptional { return "A little more, only if you'd like" }
        if step == .count { return "One last detail" }
        return "Question \(step.rawValue + 1) of 4"
    }

    private var question: String {
        switch step {
        case .mood: return "How are you feeling today?"
        case .stress: return "How much stress are you carrying?"
        case .confidence: return "How confident do you feel about your next craving?"
        case .smoking: return "Have you smoked today?"
        case .count: return "How many cigarettes today?"
        case .triggers: return "What brought on the urge?"
        case .context: return "Where were you when you smoked?"
        case .note: return "What would you like to remember?"
        case .recovery: return "What could help next time?"
        case .review: return "Here's what you told me."
        case .saved: return "Thanks for checking in."
        }
    }

    private var guidance: String {
        switch step {
        case .mood: return "I'm here. Let's take today one question at a time."
        case .stress: return "Thanks for telling me. Let's make room for the harder parts, too."
        case .confidence: return stress >= 7 ? "It sounds like a demanding day. Think about just the next urge." : "Think about just the next urge, rather than the whole journey."
        case .smoking: return "Whatever your answer, we'll work from here."
        case .count: return "An estimate is okay. This helps keep your plan realistic."
        case .triggers: return "Choose anything that fits. You can leave this for another time."
        case .context: return "A place or moment is enough."
        case .note: return "A small win, a hard moment, or something you noticed."
        case .recovery: return "Keep it small enough to try during an urge."
        case .review: return "Take a look before we save. You can go back to change an answer."
        case .saved: return "It's saved. Every check-in helps us understand your days a little better."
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
