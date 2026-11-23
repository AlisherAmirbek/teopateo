import SwiftUI

struct CravingModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var store: TeoPateoStore
    @State private var secondsRemaining = CravingCountdownClock.totalSeconds
    @State private var isRunning = false
    @State private var timer: Timer?
    @State private var startedAt = Date()
    @State private var hasTimerStarted = false
    @State private var accumulatedPausedSeconds = 0
    @State private var pausedAt: Date?
    @State private var initialIntensity = 7.0
    @State private var finalIntensity = 3.0
    @State private var selectedActivityID: UUID?
    @State private var reflectionNote = ""
    @State private var slipNote = ""
    @State private var step: CravingStep = .rescue
    @State private var selectedTriggers: Set<String> = []
    @State private var failedSaveAttempts = 0
    @State private var showCloseFailure = false
    @State private var showsOutcomePrompt = false
    @AccessibilityFocusState private var focusedElement: FocusedElement?

    private enum FocusedElement: Hashable {
        case heading, saveError
    }

    var body: some View {
        GeometryReader { proxy in
            let metrics = AdaptiveScreenMetrics(
                width: proxy.size.width,
                horizontalSizeClass: horizontalSizeClass,
                dynamicTypeSize: dynamicTypeSize
            )

            ZStack {
                QuitTheme.background.ignoresSafeArea()

                if step == .rescue {
                    // Once an action was used, closing asks how it went instead of silently saving for later.
                    CravingActionsView(close: { if hasTimerStarted { showsOutcomePrompt = true } else { saveForLaterAndDismiss() } }, onUse: { action in
                        selectedActivityID = action.id
                        if !action.linkedTrigger.isEmpty { selectedTriggers.insert(action.linkedTrigger) }
                        if !hasTimerStarted { startTimer() }
                    }, recovered: moveToRecovered, slipped: moveToSlipped)
                } else {
                    ScrollViewReader { scroll in
                        ScrollView {
                            VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                                header
                                    .id("craving-top")
                                StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                                    .accessibilityFocused($focusedElement, equals: .saveError)
                                ZStack(alignment: .top) {
                                    stepContent(metrics: metrics)
                                        .id(step)
                                        .transition(.opacity)
                                }
                                .animation(.easeOut(duration: reduceMotion ? 0.15 : 0.22), value: step)
                            }
                            .frame(width: max(0, min(proxy.size.width, metrics.contentMaxWidth) - metrics.horizontalPadding * 2))
                            .padding(.horizontal, metrics.horizontalPadding)
                            .padding(.top, metrics.verticalPadding)
                            .padding(.bottom, metrics.verticalPadding)
                            .frame(maxWidth: metrics.contentMaxWidth, alignment: .leading)
                            .frame(maxWidth: .infinity)
                        }
                        .clipped()
                        .accessibilityIdentifier("craving-scroll-view")
                        .safeAreaInset(edge: .bottom, spacing: 0) { saveBar(metrics: metrics) }
                        .onChange(of: step) { _ in
                            scroll.scrollTo("craving-top", anchor: .top)
                            focusedElement = .heading
                        }
                        .onChange(of: failedSaveAttempts) { _ in
                            scroll.scrollTo("craving-top", anchor: .top)
                            focusedElement = .saveError
                        }

                    }
                }
            }
        }
        .onAppear {
            resetTimerState()
            selectedTriggers = []
            store.startCravingSession()
        }
        .onChange(of: scenePhase) { newPhase in
            handleScenePhaseChange(newPhase)
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
        .alert("Rescue couldn't be saved", isPresented: $showCloseFailure) {
            Button("Try again") { saveForLaterAndDismiss() }
            Button("Leave without saving", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) { }
        } message: {
            Text("Your rescue is still open. You can try saving again or leave without recording it.")
        }
        .confirmationDialog("How did it go?", isPresented: $showsOutcomePrompt, titleVisibility: .visible) {
            Button("I got through it", action: moveToRecovered)
            Button("I smoked", action: moveToSlipped)
            Button("Not sure yet", action: saveForLaterAndDismiss)
            Button("Keep going", role: .cancel) { }
        }
    }

    @ViewBuilder
    private func stepContent(metrics: AdaptiveScreenMetrics) -> some View {
        switch step {
        case .rescue:
            EmptyView()
        case .recovered:
            recoveredContent(metrics: metrics)
        case .slipped:
            slippedContent(metrics: metrics)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Craving mode")
                    .font(.quitLabel)
                    .foregroundColor(QuitTheme.muted)
                if step == .rescue {
                    Text(headerTitle)
                        .font(.quitTitle)
                        .foregroundColor(QuitTheme.cocoa)
                } else {
                    Text(L10n.key(headerTitle))
                        .typeDisplay()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($focusedElement, equals: .heading)
                }
            }
            Spacer()
            Button {
                saveForLaterAndDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: IconSize.buttonGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.ink)
                    .frame(width: IconSize.button, height: IconSize.button)
                    .background(QuitTheme.paper)
                    .clipShape(Circle())
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .accessibilityLabel("Close craving mode")
        }
    }

    private var headerTitle: String {
        switch step {
        case .rescue:
            return "One moment at a time."
        case .recovered:
            return "You made it through."
        case .slipped:
            return "Log it and reset."
        }
    }

    // Log step: the quiet win acknowledgement first, then the logging that used
    // to crowd the in-the-moment screen.
    @ViewBuilder
    private func recoveredContent(metrics: AdaptiveScreenMetrics) -> some View {
        if metrics.usesWideLayout {
            HStack(alignment: .top, spacing: metrics.columnSpacing) {
                VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                    winAcknowledgement
                    sliderPanel(title: "Craving now", value: $finalIntensity)
                    notePanel(title: "Short note", placeholder: "What helped this pass?", text: $reflectionNote)
                }
                .frame(maxWidth: 420, alignment: .top)

                VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                    sliderPanel(title: "How strong did it get?", value: $initialIntensity)
                    activityPanel(title: "What helped?", subtitle: "Pick the action that worked best, if any.")
                    triggerPanel(title: "What set it off?")
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        } else {
            VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                winAcknowledgement
                sliderPanel(title: "Craving now", value: $finalIntensity)
                notePanel(title: "Short note", placeholder: "What helped this pass?", text: $reflectionNote)
                sliderPanel(title: "How strong did it get?", value: $initialIntensity)
                activityPanel(title: "What helped?", subtitle: "Pick the action that worked best, if any.")
                triggerPanel(title: "What set it off?")
            }
        }
    }

    // The win is the screen title; this line makes clear the details below are optional.
    private var winAcknowledgement: some View {
        Text("That urge passed without a cigarette. Save it now, or note what helped first.")
            .typeBodySecondary()
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func slippedContent(metrics: AdaptiveScreenMetrics) -> some View {
        if metrics.usesWideLayout {
            HStack(alignment: .top, spacing: metrics.columnSpacing) {
                VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                    outcomeIntro(
                        title: "No reset needed",
                        message: store.currentQuitPlan.slipRecoveryPlan.message
                    )
                    sliderPanel(title: "Craving after smoking", value: $finalIntensity)
                    notePanel(title: "What happened?", placeholder: "A quick note for tomorrow's pattern", text: $slipNote)
                }
                .frame(maxWidth: 420, alignment: .top)

                triggerPanel(title: "What set it off?")
                    .frame(maxWidth: .infinity, alignment: .top)
            }
        } else {
            VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                outcomeIntro(
                    title: "No reset needed",
                    message: store.currentQuitPlan.slipRecoveryPlan.message
                )
                sliderPanel(title: "Craving after smoking", value: $finalIntensity)
                triggerPanel(title: "What set it off?")
                notePanel(title: "What happened?", placeholder: "A quick note for tomorrow's pattern", text: $slipNote)
            }
        }
    }

    private func sliderPanel(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            slider(title, value: value)
        }
        .quietCard()
    }

    private func outcomeIntro(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .typeSection()
            Text(message)
                .typeBodySecondary()
        }
        .quietCard()
    }

    private func activityPanel(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .typeSection()
                Text(subtitle)
                    .typeBodySecondary()
            }

            ForEach(store.replacementActivities.filter { $0.isEnabled || $0.id == selectedActivityID }) { activity in
                let isSelected = selectedActivityID == activity.id
                Button {
                    selectedActivityID = activity.id
                } label: {
                    HStack(alignment: .top, spacing: Spacing.smd) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(QuitTheme.cocoa)
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(activity.title)
                                .font(.quitSubheadBold)
                                .foregroundColor(QuitTheme.ink)
                            if !activity.instruction.isEmpty {
                                Text(activity.instruction)
                                    .font(.quitCaptionRegular)
                                    .foregroundColor(QuitTheme.muted)
                            }
                        }
                        .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(activity.title). \(activity.instruction)")
                .accessibilityValue(L10n.selectedState(isSelected))
                .accessibilityHint(isSelected ? L10n.string("Selected replacement activity.") : L10n.string("Double-tap to choose this replacement activity."))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .quietCard()
    }

    private func triggerPanel(title: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text(title)
                .typeSection()

            FlexibleTags(items: store.cravingTriggerOptions, selected: $selectedTriggers)
        }
        .quietCard()
    }

    private func notePanel(title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text(title)
                .typeSection()
            TextField(placeholder, text: text)
                .textFieldStyle(QuietFieldStyle())
                .accessibilityIdentifier("craving-note-field")
        }
        .quietCard()
    }

    // Pinned so saving is one tap and going back to rescue is always in reach; the cards above are optional detail.
    private func saveBar(metrics: AdaptiveScreenMetrics) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(QuitTheme.line).frame(height: 1)
            VStack(spacing: 0) {
                Button(step == .slipped ? "Save slip" : "Save rescue") {
                    if step == .slipped { saveSlippedCraving() } else { saveRecoveredCraving() }
                }
                .buttonStyle(PrimaryActionButtonStyle(symbol: "checkmark"))
                .accessibilityIdentifier("craving-outcome-save-button")

                Button("Back to rescue") {
                    focusedElement = nil
                    step = .rescue
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("craving-back-button")
            }
            .padding(.horizontal, metrics.horizontalPadding)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: metrics.contentMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .background(QuitTheme.background)
    }

    private func slider(_ title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text(title)
                    .font(.quitSubheadBold)
                Spacer()
                Text("\(Int(value.wrappedValue))")
                    .font(.quitSubheadBold)
                    .foregroundColor(QuitTheme.cocoa)
            }
            Slider(value: value, in: 1...10, step: 1)
                .accentColor(QuitTheme.cocoa)
                .accessibilityLabel(title)
                .accessibilityValue(L10n.scoreValue(Int(value.wrappedValue)))
        }
    }

    private func resetTimerState(at date: Date = Date()) {
        timer?.invalidate()
        timer = nil
        isRunning = false
        secondsRemaining = CravingCountdownClock.totalSeconds
        startedAt = date
        hasTimerStarted = false
        accumulatedPausedSeconds = 0
        pausedAt = nil
    }

    private func startTimer(at date: Date = Date()) {
        if secondsRemaining <= 0 {
            resetTimerState(at: date)
        }

        if !hasTimerStarted {
            startedAt = date
            accumulatedPausedSeconds = 0
            pausedAt = nil
            hasTimerStarted = true
        } else if let pausedAt {
            accumulatedPausedSeconds += max(0, Int(date.timeIntervalSince(pausedAt)))
            self.pausedAt = nil
        }

        isRunning = true
        reconcileTimer(at: date)
        scheduleTimer()
    }

    private func stopTimerForOutcome(at date: Date = Date()) {
        reconcileTimer(at: date)
        timer?.invalidate()
        timer = nil
        isRunning = false

        if hasTimerStarted && pausedAt == nil {
            pausedAt = date
        }
    }

    private func scheduleTimer() {
        timer?.invalidate()

        guard isRunning else {
            timer = nil
            return
        }

        let scheduledTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            reconcileTimer()
        }
        scheduledTimer.tolerance = 0.1
        timer = scheduledTimer
    }

    private func reconcileTimer(at date: Date = Date()) {
        secondsRemaining = CravingCountdownClock.remainingSeconds(
            startedAt: startedAt,
            now: date,
            hasStarted: hasTimerStarted,
            accumulatedPausedSeconds: accumulatedPausedSeconds,
            pausedAt: pausedAt
        )

        if secondsRemaining <= 0 {
            timer?.invalidate()
            timer = nil
            isRunning = false
            if hasTimerStarted && pausedAt == nil {
                pausedAt = date
            }
        }
    }

    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        switch newPhase {
        case .active:
            reconcileTimer()
            if isRunning {
                scheduleTimer()
            }
        default:
            timer?.invalidate()
            timer = nil
        }
    }

    private func elapsedDurationSeconds(at date: Date = Date()) -> Int {
        CravingCountdownClock.elapsedSeconds(
            startedAt: startedAt,
            now: date,
            hasStarted: hasTimerStarted,
            accumulatedPausedSeconds: accumulatedPausedSeconds,
            pausedAt: pausedAt
        )
    }

    private func moveToRecovered() {
        Haptics.success()
        stopTimerForOutcome()
        finalIntensity = min(initialIntensity, max(1.0, initialIntensity - 3.0))
        focusedElement = nil
        step = .recovered
    }

    private func moveToSlipped() {
        Haptics.impact(.soft)
        stopTimerForOutcome()
        finalIntensity = initialIntensity
        focusedElement = nil
        step = .slipped
    }

    private func saveRecoveredCraving() {
        let completedAt = Date()
        guard store.completeCravingWithoutSmoking(
            startedAt: startedAt,
            completedAt: completedAt,
            durationSeconds: elapsedDurationSeconds(at: completedAt),
            initialIntensity: initialIntensity,
            finalIntensity: finalIntensity,
            helpedActivityID: selectedActivityID,
            supportContactID: nil,
            reflectionNote: reflectionNote,
            selectedTriggers: selectedTriggers
        ) else {
            revealSaveFailure()
            return
        }
        Haptics.success()
        dismiss()
    }

    private func saveSlippedCraving() {
        let completedAt = Date()
        guard store.completeCravingWithSlip(
            startedAt: startedAt,
            completedAt: completedAt,
            durationSeconds: elapsedDurationSeconds(at: completedAt),
            initialIntensity: initialIntensity,
            finalIntensity: finalIntensity,
            helpedActivityID: selectedActivityID,
            supportContactID: nil,
            cigarettesSmoked: 1,
            slipNote: slipNote.isEmpty ? "Smoked during a craving." : slipNote,
            recoveryAction: store.currentQuitPlan.slipRecoveryPlan.defaultRecoveryAction,
            selectedTriggers: selectedTriggers
        ) else {
            revealSaveFailure()
            return
        }
        Haptics.selection()
        dismiss()
    }

    private func saveForLaterAndDismiss() {
        let dismissedAt = Date()
        guard store.dismissCravingSession(
            startedAt: startedAt,
            dismissedAt: dismissedAt,
            durationSeconds: elapsedDurationSeconds(at: dismissedAt),
            initialIntensity: initialIntensity,
            reflectionNote: step == .slipped ? slipNote : reflectionNote,
            selectedTriggers: selectedTriggers
        ) else {
            revealSaveFailure()
            showCloseFailure = true
            return
        }
        dismiss()
    }

    private func revealSaveFailure() {
        focusedElement = nil
        failedSaveAttempts += 1
        Haptics.warning()
    }


}

struct CravingBreathingPhase {
    let isInhaling: Bool
    let expansion: Double

    init(elapsed: TimeInterval) {
        let cycle = max(0, elapsed).truncatingRemainder(dividingBy: 8)
        isInhaling = cycle < 4
        expansion = (1 - cos(cycle * .pi / 4)) / 2
    }
}

enum CravingCountdownClock {
    static let totalSeconds = 600

    static func elapsedSeconds(
        startedAt: Date,
        now: Date,
        hasStarted: Bool,
        accumulatedPausedSeconds: Int = 0,
        pausedAt: Date? = nil
    ) -> Int {
        guard hasStarted else {
            return 0
        }

        let rawElapsedSeconds = Int(now.timeIntervalSince(startedAt))
        let pausedSeconds = max(0, accumulatedPausedSeconds) + currentPauseSeconds(pausedAt: pausedAt, now: now)
        let activeElapsedSeconds = rawElapsedSeconds - pausedSeconds

        return min(totalSeconds, max(0, activeElapsedSeconds))
    }

    static func remainingSeconds(
        startedAt: Date,
        now: Date,
        hasStarted: Bool,
        accumulatedPausedSeconds: Int = 0,
        pausedAt: Date? = nil
    ) -> Int {
        totalSeconds - elapsedSeconds(
            startedAt: startedAt,
            now: now,
            hasStarted: hasStarted,
            accumulatedPausedSeconds: accumulatedPausedSeconds,
            pausedAt: pausedAt
        )
    }

    private static func currentPauseSeconds(pausedAt: Date?, now: Date) -> Int {
        guard let pausedAt else {
            return 0
        }

        return max(0, Int(now.timeIntervalSince(pausedAt)))
    }
}

private enum CravingStep: Hashable {
    case rescue
    case recovered
    case slipped
}

struct CravingBreathingBloom: View {
    @Environment(\.colorScheme) private var colorScheme
    let expansion: Double

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            ZStack {
                ForEach(0..<6) { petal in
                    Ellipse()
                        .fill(QuitTheme.sage.opacity(colorScheme == .dark ? 0.85 : 0.65))
                        .overlay(Ellipse().stroke(QuitTheme.sage.opacity(0.9), lineWidth: 1))
                        .frame(width: size * 0.46, height: size * 0.62)
                        .offset(y: -size * (0.13 + 0.05 * expansion))
                        .rotationEffect(.degrees(Double(petal) * 60 - 7 + 11 * expansion))
                }
                Circle()
                    .fill(QuitTheme.paper.opacity(0.8))
                    .frame(width: size * 0.30, height: size * 0.30)
            }
            .scaleEffect(1 + 0.32 * expansion)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

// One open color field ties the action to the scene; there is no mascot halo.
struct CravingActionSurface: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 24))
        path.addCurve(to: CGPoint(x: rect.width, y: 12), control1: CGPoint(x: rect.width * 0.25, y: -8), control2: CGPoint(x: rect.width * 0.8, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct CravingSupportShareSheet: UIViewControllerRepresentable {
    var text = "I'm trying not to smoke right now. Can we talk for a few minutes?"

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) { }
}
