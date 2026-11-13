import SwiftUI

/// Onboarding in three chapters (you, your triggers, your plan). Question pages share a
/// scene stage with Teo and a speech bubble above a sheet; payoff pages between them are
/// full-screen. The flow ends with a signed pact, which creates the plan and shows the offer.
struct OnboardingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore

    @State private var page: OnboardingPage = .name
    @State private var forward = true
    @State private var usingCustomReason = false
    @State private var answered: Set<OnboardingPage> = []
    @State private var showsOtherDate = false
    @FocusState private var focusedField: Field?

    @State private var nickname = ""
    @State private var age = 32
    @State private var quitStatus: QuitStatus = .readyToQuit
    @State private var selectedReasonTexts: Set<String> = []
    @State private var customReason = ""
    @State private var confidence = 5.0
    @State private var smokingStartMode: SmokingStartMode = .ageStarted
    @State private var ageStartedSmoking = 18
    @State private var yearsSmoking = 10
    @State private var cigarettesPerDay = 10.0
    @State private var firstCigaretteTiming: FirstCigaretteTiming = .withinThirtyMinutes
    @State private var previousQuitAttemptCount: PreviousQuitAttemptCount = .one
    @State private var longestQuitAttempt: LongestQuitAttempt = .fewDays
    @State private var mainChallenge: SmokingChallenge = .cravings
    @State private var selectedCommonSmokingTimes: Set<String> = []
    @State private var selectedEmotionalTriggers: Set<String> = []
    @State private var selectedSituationalTriggers: Set<String> = []
    @State private var quitDatePreference: QuitDatePreference = .chooseDate
    @State private var quitDate = Calendar.current.date(byAdding: .day, value: 10, to: Date()) ?? Date()
    @State private var approachPreference: QuitApproachPreference = .notSure
    @State private var selectedReplacementActions: Set<String> = []
    @State private var costPerPack = 10.0
    @State private var cigarettesPerPack = 20
    @State private var savingsGoalTitle = "Health"
    @State private var customSavingsGoal = ""

    @State private var isSubscriptionOfferPresented = false

    private enum Field { case name, reason }

    private let replacementActions = [
        "Drink water",
        "Walk",
        "Breathing",
        "Chewing gum",
        "Brush teeth",
        "Message someone",
        "Journal",
        "Short task"
    ]

    /// Swipe-deck statements; each answer fills a field the planner already uses (see recordRelate).
    static let relateStatements = [
        "I've tried to quit before, and one hard moment pulled me back.",
        "My first cigarette comes within half an hour of waking up.",
        "When stress hits, a cigarette feels like the only way out.",
        "A lot of my cigarettes happen on autopilot, out of routine.",
        "I smoke more when I'm drinking or around other smokers."
    ]

    private func recordRelate(_ index: Int, _ yes: Bool) {
        switch index {
        case 0: previousQuitAttemptCount = yes ? .one : .none
        case 1: firstCigaretteTiming = yes ? .withinThirtyMinutes : .laterMorning
        case 2: if yes { mainChallenge = .stress } else if mainChallenge == .stress { mainChallenge = .cravings }
        case 3: if yes, mainChallenge != .stress { mainChallenge = .habitRoutine }
        default: if yes { selectedSituationalTriggers.insert("Alcohol") }
        }
    }

    private let reasonCards: [(label: String, text: String)] = [
        ("My health", "I want my health back."),
        ("My family", "I want to be there for the people I love."),
        ("Save money", "I am done burning money on cigarettes."),
        ("Feel in control", "I want to feel in control again.")
    ]

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()

            if page.isQuestion {
                questionLayout
                    .transition(.opacity)
            } else {
                payoff(page)
                    .id(page)
                    .transition(.opacity)
            }

            if page.showsTopBar {
                VStack {
                    topBar
                    Spacer()
                }
            }
        }
        .environment(\.dynamicTypeSize, onboardingTypeSize)
        .fullScreenCover(isPresented: $isSubscriptionOfferPresented) {
            OnboardingSubscriptionOfferView(finishOnboarding: finishOnboardingAfterOffer)
                .environmentObject(subscriptionStore)
        }
    }

    /// Onboarding text reads one Dynamic Type step larger than the rest of the app, on top of the user's own setting.
    private var onboardingTypeSize: DynamicTypeSize {
        let sizes = DynamicTypeSize.allCases
        guard let index = sizes.firstIndex(of: dynamicTypeSize) else { return dynamicTypeSize }
        return sizes[min(index + 1, sizes.count - 1)]
    }

    // MARK: - Chrome

    private var onDarkPage: Bool { page == .cost || page == .pact }

    private var topBar: some View {
        let tint = onDarkPage ? QuitTheme.onCocoa : QuitTheme.ink
        return HStack(spacing: 14) {
            Button(action: back) {
                Image(systemName: page == .name ? "xmark" : "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(tint)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(onDarkPage ? Color.white.opacity(0.14) : QuitTheme.paper.opacity(0.75)))
            }
            .accessibilityLabel(L10n.string(page == .name ? "Skip onboarding" : "Back"))

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { chapter in
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(tint.opacity(0.18))
                            Capsule().fill(tint).frame(width: geo.size.width * chapterFill(chapter))
                        }
                    }
                    .frame(height: 5)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: page)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.string("Part \(page.chapter + 1) of 3"))

            Button("Skip for now") { store.dismissOnboardingForNow() }
                .font(.quitCaption)
                .foregroundColor(tint.opacity(0.75))
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: 620)
    }

    private func chapterFill(_ chapter: Int) -> CGFloat {
        if page.chapter > chapter { return 1 }
        if page.chapter < chapter { return 0 }
        let pages = OnboardingPage.allCases.filter { $0.chapter == chapter }
        let index = pages.firstIndex(of: page) ?? 0
        return CGFloat(index + 1) / CGFloat(pages.count)
    }

    // MARK: - Question layout

    private var stageHeight: CGFloat {
        let base: CGFloat = page.isTight ? 196 : 244
        return horizontalSizeClass == .regular ? base + 80 : base
    }

    private var teoSize: CGFloat {
        let base: CGFloat = page.isTight ? 132 : 172
        return horizontalSizeClass == .regular ? base + 60 : base
    }

    /// Progress of the chapter's questions, which moves the sun and lights the windows.
    private var sceneProgress: Double {
        let questions = OnboardingPage.allCases.filter { $0.chapter == page.chapter && $0.isQuestion }
        guard questions.count > 1, let index = questions.firstIndex(of: page) else { return 1 }
        return Double(index) / Double(questions.count - 1)
    }

    private var questionLayout: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 0) {
                    TeoClipView(clip: .relaxed)
                        .frame(width: teoSize, height: teoSize)
                        .background(alignment: .bottom) {
                            // ground shadow so Teo sits on the grass instead of floating
                            TeoGroundShadow(size: teoSize)
                                .offset(y: teoSize * 0.04)
                        }
                    OnboardingSpeechBubble(text: bubble)
                        .id(bubble)
                        .padding(.bottom, teoSize * 0.72)  // above the town, sun and sprouts
                        .padding(.leading, -teoSize * 0.12)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 18)
                .frame(maxWidth: 620)
            }
            .frame(maxWidth: .infinity)
            .frame(height: stageHeight)
            .padding(.top, 48)
            .background(
                OnboardingSceneView(chapter: page.chapter, progress: sceneProgress, grown: grownSprouts)
                    .ignoresSafeArea(edges: .top)
            )
            .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.5), value: page.isTight)

            sheet
                .padding(.top, -28)
        }
    }

    private var grownSprouts: Int {
        switch page {
        case .quitDate: return 1
        case .approach: return 2
        case .confidence: return 3
        default: return 0
        }
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(L10n.key(page.title))
                        .font(.onboardingQuestion)
                        .foregroundColor(QuitTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .riseIn()
                    input
                }
                .padding(.horizontal, 22)
                .padding(.top, 26)
                .padding(.bottom, 12)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
                .id(page)
                .transition(pageTransition)
            }

            if let footer = footerButton {
                OnboardingContinueButton(title: footer, identifier: "onboarding-next-button", enabled: canAdvance, action: advance)
                    .padding(.horizontal, 22)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .frame(maxWidth: 620)
                    .transition(.opacity)
            }
        }
        .background(
            TopRoundedShape(radius: 28)
                .fill(QuitTheme.background)
                .shadow(color: .black.opacity(0.06), radius: 10, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        // The old answer fades out quickly before the new one slides in, so they never overlap.
        return .asymmetric(
            insertion: .offset(x: forward ? 36 : -36).combined(with: .opacity)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.4).delay(0.12)),
            removal: .opacity.animation(.easeOut(duration: 0.12))
        )
    }

    private var bubble: String {
        switch page {
        case .name: return L10n.string("Hi, I'm Teo!")
        case .status: return displayName.isEmpty ? L10n.string("Nice to meet you!") : String(format: L10n.string("Nice to meet you, %@!"), displayName)
        case .dailyAmount: return L10n.string("No judgment here.")
        case .reason: return L10n.string("We'll come back to this on hard days.")
        case .times: return L10n.string("Let's map your danger zones.")
        case .places: return L10n.string("Places and people count too.")
        case .feelings: return L10n.string("Cravings often ride on a feeling.")
        case .replacements:
            return L10n.string(previousQuitAttemptCount == .none ? "We'll have a backup ready." : "This time we'll have a backup ready.")
        case .quitDate: return L10n.string("Your timeline, your call.")
        case .approach: return L10n.string("However you want to do this.")
        case .confidence: return L10n.string("However you feel is okay.")
        default: return ""
        }
    }

    // MARK: - Inputs

    @ViewBuilder
    private var input: some View {
        switch page {
        case .name:
            VStack(alignment: .leading, spacing: Spacing.md) {
                TextField("Name or nickname", text: $nickname)
                    .textFieldStyle(QuietFieldStyle())
                    .textContentType(.givenName)
                    .submitLabel(.next)
                    .focused($focusedField, equals: .name)
                    .onSubmit { advance() }
                    .accessibilityIdentifier("onboarding-nickname-field")
                MedicalBoundaryNotice()
            }
            .riseIn(0.1)
        case .status:
            VStack(alignment: .leading, spacing: 4) {
                OnboardingStatusPath(selection: answered.contains(.status) ? quitStatus : nil) { pickStatus($0) }
                textLink("I'm not sure yet", identifier: "onboarding-choice-\(QuitStatus.unsure.title)", isOn: answered.contains(.status) && quitStatus == .unsure) {
                    pickStatus(.unsure)
                }
            }
        case .dailyAmount:
            OnboardingAmountPicker(value: $cigarettesPerDay)
        case .reason:
            VStack(alignment: .leading, spacing: Spacing.sm) {
                OnboardingReasonTiles(
                    cards: reasonCards,
                    selected: selectedReasonTexts,
                    usingCustom: usingCustomReason,
                    onPick: { text in
                        Haptics.selection()
                        animate {
                            if selectedReasonTexts.contains(text) { selectedReasonTexts.remove(text) } else { selectedReasonTexts.insert(text) }
                        }
                        focusedField = nil
                    },
                    onCustom: {
                        Haptics.selection()
                        animate { usingCustomReason.toggle() }
                        focusedField = usingCustomReason ? .reason : nil
                    }
                )
                if usingCustomReason {
                    TextField("In your own words", text: $customReason)
                        .textFieldStyle(QuietFieldStyle())
                        .submitLabel(.next)
                        .focused($focusedField, equals: .reason)
                        .onSubmit { advance() }
                        .accessibilityIdentifier("onboarding-reason-field")
                }
            }
        case .times:
            OnboardingDayRail(items: QuitTriggerCatalog.commonSmokingTimes, selected: $selectedCommonSmokingTimes)
        case .places:
            OnboardingChipCloud(items: QuitTriggerCatalog.situationalTriggers, selected: $selectedSituationalTriggers)
        case .feelings:
            OnboardingFeelingBubbles(items: QuitTriggerCatalog.emotionalTriggers, selected: $selectedEmotionalTriggers)
        case .replacements:
            OnboardingSwapTiles(items: replacementActions, selected: $selectedReplacementActions)
        case .quitDate:
            quitDateInput
        case .approach:
            VStack(alignment: .leading, spacing: 4) {
                OnboardingApproachCards(selection: answered.contains(.approach) ? approachPreference : nil) { pickApproach($0) }
                textLink("Not sure yet", identifier: "onboarding-choice-\(QuitApproachPreference.notSure.title)", isOn: answered.contains(.approach) && approachPreference == .notSure) {
                    pickApproach(.notSure)
                }
            }
        case .confidence:
            OnboardingConfidenceBars(value: answered.contains(.confidence) ? Int(confidence) : nil) { value in
                Haptics.selection()
                animate {
                    confidence = Double(value)
                    answered.insert(.confidence)
                }
            }
        default:
            EmptyView()
        }
    }

    private var quitDateInput: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if quitStatus != .alreadyQuit {
                OnboardingDayStrip(selectedDate: quitDatePreference == .chooseDate && answered.contains(.quitDate) ? quitDate : nil) { date, _ in
                    Haptics.selection()
                    animate {
                        quitDatePreference = .chooseDate
                        quitDate = date
                        showsOtherDate = false
                        answered.insert(.quitDate)
                    }
                }
                textLink("Pick another date", identifier: "onboarding-quit-day-other", isOn: showsOtherDate && quitDatePreference == .chooseDate) {
                    animate {
                        quitDatePreference = .chooseDate
                        normalizeQuitDateForPreference()
                        showsOtherDate = true
                        answered.insert(.quitDate)
                    }
                }
                if showsOtherDate && quitDatePreference == .chooseDate {
                    DatePicker("Target date", selection: $quitDate, in: quitDateRange, displayedComponents: .date)
                        .font(.quitChoice)
                        .tint(QuitTheme.cocoa)
                }
            }

            HStack(spacing: Spacing.sm) {
                pill(QuitDatePreference.helpMeChoose.title, isOn: answered.contains(.quitDate) && quitDatePreference == .helpMeChoose) {
                    animate {
                        quitDatePreference = .helpMeChoose
                        showsOtherDate = false
                        answered.insert(.quitDate)
                    }
                    autoAdvance(from: .quitDate)
                }
                pill("I've already quit", isOn: answered.contains(.quitDate) && quitDatePreference == .alreadyQuit,
                     identifier: "onboarding-choice-\(QuitDatePreference.alreadyQuit.title)") {
                    animate {
                        quitDatePreference = .alreadyQuit
                        showsOtherDate = false
                        normalizeQuitDateForPreference()
                        answered.insert(.quitDate)
                    }
                }
            }
            .riseIn(0.3)

            if quitDatePreference == .alreadyQuit && answered.contains(.quitDate) {
                DatePicker("Quit date", selection: $quitDate, in: quitDateRange, displayedComponents: .date)
                    .font(.quitChoice)
                    .tint(QuitTheme.cocoa)
            }
        }
    }

    private func pill(_ title: String, isOn: Bool, identifier: String? = nil, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(L10n.key(title))
                .font(.quitSubheadBold)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .onboardingChoice(isOn, cornerRadius: 22)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .onboardingSelectable(title, isSelected: isOn, identifier: identifier ?? "onboarding-choice-\(title)")
    }

    private func textLink(_ title: String, identifier: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isOn { Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)) }
                Text(L10n.key(title)).font(.quitSubheadBold).underline(!isOn)
            }
            .foregroundColor(isOn ? QuitTheme.cocoa : QuitTheme.muted)
            .frame(minHeight: 44)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .onboardingSelectable(title, isSelected: isOn, identifier: identifier)
        .riseIn(0.3)
    }

    private func pickStatus(_ status: QuitStatus) {
        Haptics.selection()
        animate {
            quitStatus = status
            if status == .alreadyQuit {
                quitDatePreference = .alreadyQuit
                approachPreference = .coldTurkey
            } else if quitDatePreference == .alreadyQuit {
                quitDatePreference = .chooseDate
            }
            normalizeQuitDateForPreference()
            answered.insert(.status)
        }
        autoAdvance(from: .status)
    }

    private func pickApproach(_ approach: QuitApproachPreference) {
        Haptics.selection()
        animate {
            approachPreference = approach
            answered.insert(.approach)
        }
        autoAdvance(from: .approach)
    }

    // MARK: - Payoff pages

    @ViewBuilder
    private func payoff(_ page: OnboardingPage) -> some View {
        switch page {
        case .cost:
            OnboardingCostScreen(
                name: displayName,
                cigarettesPerDay: cigarettesPerDay,
                costPerPack: costPerPack,
                cigarettesPerPack: cigarettesPerPack,
                currency: { currency($0.rounded()) },
                onContinue: advance
            )
        case .shift:
            OnboardingShiftScreen(name: displayName, reason: primaryReason.trimmingCharacters(in: .whitespacesAndNewlines), onContinue: advance)
        case .wave:
            OnboardingWaveScreen(onContinue: advance)
        case .relate:
            OnboardingRelateScreen(statements: Self.relateStatements, onAnswer: recordRelate, onFinished: advance)
        case .covered:
            OnboardingCoveredScreen(name: displayName, pairs: coveredPairs, onContinue: advance)
        case .building:
            OnboardingBuildingScreen(name: displayName, onFinished: advance)
        case .ready:
            OnboardingReadyScreen(name: displayName, gauges: readyGauges, goal: generatedPlanPreview.firstWeekGoal, rows: readyRows, onCreate: advance)
        case .cheer:
            OnboardingCheerScreen(name: displayName, onFinished: advance)
        case .pact:
            OnboardingPactScreen(lines: pactLines, name: displayName, onConfirm: completeFromPledge)
        default:
            EmptyView()
        }
    }

    private var coveredPairs: [(trigger: String, swap: String)] {
        let swaps = selectedReplacementActionList.isEmpty ? ["Breathing"] : selectedReplacementActionList
        return selectedTriggerList.prefix(4).enumerated().map { index, trigger in
            (trigger, swaps[index % swaps.count])
        }
    }

    private var readyGauges: [OnboardingGauge] {
        [
            OnboardingGauge(label: "Triggers mapped", value: "\(selectedTriggerCount)", fraction: min(1, Double(selectedTriggerCount) / 6)),
            OnboardingGauge(label: "Swaps ready", value: "\(selectedReplacementActions.count)", fraction: min(1, Double(selectedReplacementActions.count) / 4)),
            OnboardingGauge(label: "Confidence /10", value: "\(Int(confidence))", fraction: confidence / 10)
        ]
    }

    private var readyRows: [(label: String, value: String)] {
        var rows: [(label: String, value: String)] = [
            ("Quit day", resolvedQuitDate.formatted(date: .abbreviated, time: .omitted)),
            ("Approach", L10n.string(resolvedApproachTitle)),
            ("Watch for", selectedTriggerList.prefix(3).map { L10n.string($0) }.joined(separator: ", "))
        ]
        if let savingsSummary { rows.append(("Saves", savingsSummary)) }
        return rows
    }

    private var pactLines: [String] {
        let today = Calendar.current.startOfDay(for: Date())
        let first = resolvedQuitDate <= today
            ? L10n.string("I'll stay smoke-free, one day at a time.")
            : String(format: L10n.string("I'll quit on %@."), resolvedQuitDate.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        let swap = selectedReplacementActionList.first ?? "Breathing"
        return [
            first,
            L10n.string("When a craving hits, I'll give it 10 minutes."),
            String(format: L10n.string("I'll reach for %@ before a cigarette."), L10n.string(Self.swapPhrases[swap] ?? swap.lowercased())),
            L10n.string("If I slip, I'll learn from it and keep going.")
        ]
    }

    private static let swapPhrases = [
        "Drink water": "a glass of water",
        "Walk": "a short walk",
        "Breathing": "a few slow breaths",
        "Chewing gum": "some gum",
        "Brush teeth": "my toothbrush",
        "Message someone": "my phone to message someone",
        "Journal": "my journal",
        "Short task": "a quick task"
    ]

    // MARK: - Navigation

    private var displayName: String {
        nickname.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The sheet's button title, or nil when the page moves on by itself.
    private var footerButton: String? {
        switch page {
        case .status, .approach:
            return answered.contains(page) ? "Continue" : nil
        case .reason:
            return usingCustomReason || !selectedReasonTexts.isEmpty ? "Continue" : nil
        case .quitDate:
            return answered.contains(.quitDate) && quitDatePreference != .helpMeChoose ? "Continue" : nil
        case .confidence:
            return answered.contains(.confidence) ? "Continue" : nil
        case .places:
            return selectedSituationalTriggers.isEmpty ? "None of these" : "Continue"
        case .feelings:
            return selectedEmotionalTriggers.isEmpty ? "None of these" : "Continue"
        default:
            return "Continue"
        }
    }

    private var canAdvance: Bool {
        switch page {
        case .name:
            return !displayName.isEmpty
        case .reason:
            return !primaryReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .times:
            return !selectedCommonSmokingTimes.isEmpty
        case .replacements:
            return !selectedReplacementActions.isEmpty
        default:
            return true
        }
    }

    private func advance() {
        guard canAdvance, let next = page.next else { return }
        focusedField = nil
        Haptics.impact(.light)
        go(to: next, forward: true)
    }

    private func back() {
        guard let previous = page.previous else {
            store.dismissOnboardingForNow()
            return
        }
        focusedField = nil
        go(to: previous, forward: false)
    }

    private func autoAdvance(from source: OnboardingPage) {
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.15 : 0.35)) {
            if page == source { advance() }
        }
    }

    private func go(to target: OnboardingPage, forward isForward: Bool) {
        forward = isForward
        if reduceMotion {
            page = target
        } else {
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.42)) { page = target }
        }
    }

    private func animate(_ body: () -> Void) {
        if reduceMotion { body() } else { withAnimation(.easeInOut(duration: 0.2), body) }
    }

    private func completeFromPledge() {
        guard store.completeOnboarding(currentPlanInput, keepsOnboardingPresented: true) else { return }
        isSubscriptionOfferPresented = true
    }

    private func finishOnboardingAfterOffer() {
        isSubscriptionOfferPresented = false
        store.dismissOnboardingForNow()
    }

    // MARK: - Preserved plan logic

    private var selectedTriggerCount: Int {
        selectedCommonSmokingTimes.count + selectedEmotionalTriggers.count + selectedSituationalTriggers.count
    }

    private var selectedTriggerList: [String] {
        orderedSelection(QuitTriggerCatalog.commonSmokingTimes, selected: selectedCommonSmokingTimes) +
            orderedSelection(QuitTriggerCatalog.emotionalTriggers, selected: selectedEmotionalTriggers) +
            orderedSelection(QuitTriggerCatalog.situationalTriggers, selected: selectedSituationalTriggers)
    }

    private var selectedReplacementActionList: [String] {
        orderedSelection(replacementActions, selected: selectedReplacementActions)
    }

    private var resolvedApproachTitle: String {
        switch approachPreference {
        case .taper:
            return quitStatus == .alreadyQuit ? "Cold turkey" : "Taper"
        case .coldTurkey:
            return "Cold turkey"
        case .notSure:
            if quitStatus == .alreadyQuit || (quitStatus == .readyToQuit && confidence >= 7 && cigarettesPerDay <= 10) {
                return "Cold turkey"
            }
            return "Taper"
        }
    }

    private var quitDateRange: ClosedRange<Date> {
        let today = Calendar.current.startOfDay(for: Date())
        let early = Calendar.current.date(byAdding: .year, value: -60, to: today) ?? today
        let future = Calendar.current.date(byAdding: .year, value: 3, to: today) ?? today
        if quitDatePreference == .alreadyQuit {
            return early...today
        }
        return today...future
    }

    private var suggestedQuitDate: Date {
        let today = Calendar.current.startOfDay(for: Date())
        let days: Int
        switch quitStatus {
        case .alreadyQuit:
            days = 0
        case .readyToQuit:
            days = confidence >= 7 ? 7 : 10
        case .cuttingDown:
            days = confidence >= 7 ? 14 : 21
        case .thinkingAboutIt, .unsure:
            days = 21
        }
        return Calendar.current.date(byAdding: .day, value: days, to: today) ?? today
    }

    private var resolvedQuitDate: Date {
        switch quitDatePreference {
        case .helpMeChoose:
            return suggestedQuitDate
        case .alreadyQuit:
            return min(Calendar.current.startOfDay(for: quitDate), Calendar.current.startOfDay(for: Date()))
        case .chooseDate:
            return max(Calendar.current.startOfDay(for: quitDate), Calendar.current.startOfDay(for: Date()))
        }
    }

    private var savingsSummary: String? {
        let title = savingsGoalTitle == "Custom"
            ? customSavingsGoal.trimmingCharacters(in: .whitespacesAndNewlines)
            : savingsGoalTitle
        guard !title.isEmpty else { return nil }
        let weekly = cigarettesPerDay * 7 * (costPerPack / Double(max(cigarettesPerPack, 1)))
        return "\(currency(weekly)) per smoke-free week toward \(title.lowercased())."
    }

    private var generatedPlanPreview: QuitPlan {
        QuitPlanGenerator.generate(
            from: currentPlanInput,
            existingPlan: store.currentQuitPlan,
            now: Date(),
            calendar: Calendar.current
        ).quitPlan
    }

    /// Picked reasons in card order, then the user's own words. The first one becomes the primary reason.
    private var chosenReasons: [String] {
        let custom = customReason.trimmingCharacters(in: .whitespacesAndNewlines)
        return reasonCards.map(\.text).filter(selectedReasonTexts.contains) + (usingCustomReason && !custom.isEmpty ? [custom] : [])
    }

    private var primaryReason: String { chosenReasons.first ?? "" }

    private var currentPlanInput: OnboardingPlanInput {
        OnboardingPlanInput(
            nickname: nickname,
            age: age,
            quitStatus: quitStatus,
            confidence: confidence,
            openedAppReason: "",
            ageStartedSmoking: smokingStartMode == .ageStarted ? ageStartedSmoking : nil,
            yearsSmoking: smokingStartMode == .yearsSmoking ? yearsSmoking : nil,
            cigarettesPerDay: cigarettesPerDay,
            firstCigaretteTiming: firstCigaretteTiming,
            previousQuitAttemptCount: previousQuitAttemptCount,
            longestQuitAttempt: longestQuitAttempt,
            mainChallenge: mainChallenge,
            commonSmokingTimes: orderedSelection(QuitTriggerCatalog.commonSmokingTimes, selected: selectedCommonSmokingTimes),
            emotionalTriggers: orderedSelection(QuitTriggerCatalog.emotionalTriggers, selected: selectedEmotionalTriggers),
            situationalTriggers: orderedSelection(QuitTriggerCatalog.situationalTriggers, selected: selectedSituationalTriggers),
            quitDatePreference: quitDatePreference,
            costPerPack: costPerPack,
            cigarettesPerPack: cigarettesPerPack,
            quitDate: quitDate,
            approachPreference: approachPreference,
            replacementActions: selectedReplacementActionList,
            primaryReason: primaryReason,
            additionalReasons: Array(chosenReasons.dropFirst()),
            savingsGoalTitle: savingsGoalTitle,
            customSavingsGoal: customSavingsGoal
        )
    }

    private func normalizeQuitDateForPreference() {
        if quitDatePreference == .alreadyQuit {
            quitDate = min(quitDate, Date())
        } else {
            quitDate = max(quitDate, Date())
        }
    }

    private func orderedSelection(_ source: [String], selected: Set<String>) -> [String] {
        source.filter { selected.contains($0) }
    }

    private func currency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "en_US")
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = value.rounded() == value ? 0 : 2
        return formatter.string(from: NSNumber(value: value)) ?? "$0"
    }
}

/// Every onboarding page in order. Chapter 0 is about you, 1 maps triggers and swaps,
/// 2 shapes the plan and ends with the pact.
private enum OnboardingPage: Int, CaseIterable {
    case name, status, dailyAmount, reason, cost, shift
    case times, wave, places, feelings, relate, replacements, covered
    case quitDate, approach, confidence, building, ready, cheer, pact

    var chapter: Int {
        switch self {
        case .name, .status, .dailyAmount, .reason, .cost, .shift: return 0
        case .times, .wave, .places, .feelings, .relate, .replacements, .covered: return 1
        default: return 2
        }
    }

    var isQuestion: Bool {
        switch self {
        case .name, .status, .dailyAmount, .reason, .times, .places, .feelings, .replacements, .quitDate, .approach, .confidence:
            return true
        default:
            return false
        }
    }

    /// Pages with long answer lists get a shorter stage and a smaller Teo.
    var isTight: Bool {
        switch self {
        case .status, .dailyAmount, .times, .places, .feelings, .replacements: return true
        default: return false
        }
    }

    /// Auto-advancing pages have no way back or out.
    var showsTopBar: Bool { self != .building && self != .cheer }

    var title: String {
        switch self {
        case .name: return "What should I call you?"
        case .status: return "Where are you on the path?"
        case .dailyAmount: return "How many on a usual day?"
        case .reason: return "What's pulling you to quit?"
        case .times: return "When do cravings hit hardest?"
        case .places: return "Where do cravings find you?"
        case .feelings: return "Which feelings set them off?"
        case .replacements: return "What could you do instead?"
        case .quitDate: return "When's your quit day?"
        case .approach: return "How do you want to quit?"
        case .confidence: return "How confident do you feel?"
        default: return ""
        }
    }

    var next: OnboardingPage? { OnboardingPage(rawValue: rawValue + 1) }

    /// Going back skips the pages that move on by themselves.
    var previous: OnboardingPage? {
        var candidate = OnboardingPage(rawValue: rawValue - 1)
        while let page = candidate, !page.showsTopBar {
            candidate = OnboardingPage(rawValue: page.rawValue - 1)
        }
        return candidate
    }
}

private enum SmokingStartMode {
    case ageStarted
    case yearsSmoking
}
