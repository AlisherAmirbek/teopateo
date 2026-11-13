import SwiftUI

struct PlanView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore

    @State private var newTrigger = ""
    @State private var newAction = ""
    @State private var editingRuleID: UUID?
    @State private var editTrigger = ""
    @State private var editAction = ""
    @State private var editRuleEnabled = true

    @State private var newReason = ""
    @State private var editingReasonID: UUID?
    @State private var editReason = ""

    @State private var newActivityTitle = ""
    @State private var newActivityInstruction = ""
    @State private var newActivityLinkedTrigger = ""
    @State private var newActivityCategory: ReplacementActivityCategory = .distraction
    @State private var editingActivityID: UUID?
    @State private var editActivityTitle = ""
    @State private var editActivityInstruction = ""
    @State private var editActivityLinkedTrigger = ""
    @State private var editActivityCategory: ReplacementActivityCategory = .distraction
    @State private var editActivityEnabled = true

    @State private var selectedPlanSheet: PlanSheet?
    @State private var selectedPage: PlanSheet?
    @State private var selectedDetail: PlanSheet?
    @State private var confirmDiscard = false

    var body: some View {
        NavigationView {
            planHome
                .navigationTitle("Plan")
                .navigationBarHidden(true)
                .background {
                    NavigationLink(isActive: pagePresented) {
                        if let page = selectedPage {
                            planSheet(page)
                                .background {
                                    NavigationLink(isActive: detailPresented) {
                                        if let detail = selectedDetail { planSheet(detail) }
                                    } label: { EmptyView() }
                                }
                        }
                    } label: { EmptyView() }
                }
        }
        .navigationViewStyle(.stack)
        .sheet(item: $selectedPlanSheet, onDismiss: resetPlanSheetState) { sheet in
            if sheet.isEditor {
                NavigationView {
                    planSheet(sheet)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel", action: cancelPlanEdit)
                                    .accessibilityIdentifier("plan-sheet-close-button")
                            }
                        }
                }
                    .navigationViewStyle(.stack)
                    .interactiveDismissDisabled(hasUnsavedEdits)
                    .alert("Discard your changes?", isPresented: $confirmDiscard) {
                        Button("Discard changes", role: .destructive, action: closePlanSheet)
                        Button("Keep editing", role: .cancel) { }
                    }
            } else {
                planSheet(sheet)
            }
        }
    }

    private var pagePresented: Binding<Bool> {
        Binding(get: { selectedPage != nil }, set: { if !$0 { selectedPage = nil; selectedDetail = nil; resetPlanSheetState() } })
    }

    private var detailPresented: Binding<Bool> {
        Binding(get: { selectedDetail != nil }, set: { if !$0 { selectedDetail = nil; resetPlanSheetState() } })
    }

    private var planHome: some View {
        RootScreen {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                planHeader
                if store.lastSaveStatus.isFailure || store.persistenceError != nil {
                    StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                }
                if store.isOnboardingCompleted {
                    dailyGoal
                    featuredResponse
                } else {
                    Text("Let's make this yours.")
                        .font(.quitTitle)
                    Button("Build my plan") { store.presentOnboarding() }
                        .buttonStyle(PrimaryActionButtonStyle())
                        .accessibilityIdentifier("plan-start-setup-button")
                }
                planDestinations
                if store.isOnboardingCompleted && store.highestPriorityPendingPlanSuggestion != nil {
                    planItemButton(title: "Review a plan update", systemName: "sparkles") {
                        openPlanSheet(.suggestion)
                    }
                    .accessibilityIdentifier("plan-suggestion-button")
                }
            }
        }
    }

    private var planHeader: some View {
        HStack(alignment: .center) {
            Text("Your plan.")
                .font(.quitDisplay)
                .foregroundColor(QuitTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { openPlanSheet(.planDetails) } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.quitHeadline)
                    .frame(width: 44, height: 44)
                    .background(QuitTheme.peachSoft, in: Circle())
            }
            .foregroundColor(QuitTheme.cocoa)
            .accessibilityLabel("Plan settings")
            .accessibilityIdentifier("plan-edit-details-button")
        }
    }

    private var dailyGoal: some View {
        Button { openPlanSheet(.goal) } label: {
            HStack(spacing: Spacing.smd) {
                Image(systemName: "target")
                Text(targetSummary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(.quitSubheadBold)
                    .foregroundColor(QuitTheme.muted)
            }
            .font(.quitSection)
            .foregroundColor(QuitTheme.ink)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier("plan-daily-goal-button")
    }

    private var featuredRule: TriggerRule? {
        let active = store.triggerRules.filter {
            $0.isEnabled && !$0.trigger.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                !$0.action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let related = store.todaysFocusPlan?.relatedTrigger?.trimmingCharacters(in: .whitespacesAndNewlines)
        return active.first { rule in
            guard let related else { return false }
            return rule.trigger.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(related) == .orderedSame
        } ?? active.first
    }

    private var featuredResponse: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            TeoMascotView(expression: .walking, wrapsAtScreenEdges: true)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .accessibilityHidden(true)
            if let rule = featuredRule {
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    VStack(alignment: .leading, spacing: Spacing.lg) {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text("When").font(.quitLabel).foregroundColor(QuitTheme.muted)
                            Text(rule.trigger)
                                .font(.quitSection)
                                .foregroundColor(QuitTheme.ink)
                        }
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text("I'll").font(.quitLabel).foregroundColor(QuitTheme.muted)
                            Text(rule.action)
                                .font(.quitTitle)
                                .foregroundColor(QuitTheme.ink)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, Spacing.lg)
                    .overlay(alignment: .leading) {
                        Capsule().fill(QuitTheme.sage).frame(width: 3)
                    }
                    // Sits in the card's corner in a deeper sage, so it reads as this card's action, apart from the text.
                    Button { openPlanSheet(.triggerRule(rule.id)) } label: {
                        Label("Edit response", systemImage: "pencil")
                            .font(.quitSubheadBold)
                            .foregroundColor(QuitTheme.cocoa)
                            .padding(.horizontal, Spacing.smd)
                            .padding(.vertical, Spacing.sm)
                            .background(QuitTheme.sage.opacity(0.3), in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .accessibilityIdentifier("plan-featured-response-button")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuitTheme.sage.opacity(0.16), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            } else {
                Text("Choose a moment to prepare for.")
                    .font(.quitTitle)
                    .foregroundColor(QuitTheme.ink)
                Button("Add a situation") { openPlanSheet(.newTriggerRule) }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityIdentifier("plan-empty-add-rule-button")
            }
        }
        .padding(.bottom, Spacing.sm)
    }

    private var planDestinations: some View {
        VStack(spacing: 0) {
            planItemButton(title: "My triggers", systemName: "bolt", badge: "\(store.triggerRules.count)") {
                openPlanSheet(.triggers)
            }
            .accessibilityIdentifier("plan-triggers-button")
            planItemButton(title: "Alternatives", systemName: "arrow.triangle.branch", badge: "\(store.replacementActivities.count)") {
                openPlanSheet(.alternatives)
            }
            .accessibilityIdentifier("plan-alternatives-button")
            planItemButton(title: "My reasons", systemName: "heart", badge: "\(store.userReasons.count)") {
                openPlanSheet(.reasons)
            }
            .accessibilityIdentifier("plan-reasons-button")
        }
    }

    private var motivationVaultLink: some View {
        let unlocked = subscriptionStore.hasAccess(to: .motivationVault)
        return planItemButton(title: "Motivation vault", systemName: "heart.fill", badge: unlocked ? nil : "Premium") {
            openPlanSheet(unlocked ? .motivationVault : .premium(.motivationVault))
        }
        .accessibilityIdentifier("motivation-vault-button")
    }

    private var targetSummary: String {
        let plan = store.currentQuitPlan
        switch plan.quitStatus {
        case .alreadyQuit: return "Stay smoke-free today"
        case .thinkingAboutIt: return "Try one small change"
        case .unsure: return "Notice one smoking moment"
        case .readyToQuit, .cuttingDown:
            if plan.quitMode == "Taper", let target = store.todayTaperTarget {
                return "Today: \(Int(target)) cigarettes or fewer"
            }
            let calendar = Calendar.current
            if calendar.startOfDay(for: plan.quitDate) > calendar.startOfDay(for: store.currentCheckInDate) {
                return "Quit day · \(plan.quitDate.formatted(date: .abbreviated, time: .omitted))"
            }
            return "Today's goal: no cigarettes"
        }
    }

    @ViewBuilder
    private var compactSuggestedAdjustment: some View {
        if let suggestion = store.highestPriorityPendingPlanSuggestion {
            if subscriptionStore.hasAccess(to: .adaptiveRecovery) {
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    HStack(alignment: .top, spacing: Spacing.smd) {
                        Image(systemName: "sparkles")
                            .font(.system(size: IconSize.discGlyph, weight: .bold))
                            .foregroundColor(QuitTheme.cocoa)
                            .frame(width: IconSize.disc, height: IconSize.disc)
                            .background(QuitTheme.peachSoft)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(suggestion.title)
                                .font(.quitSubheadBold)
                                .foregroundColor(QuitTheme.ink)
                                .lineLimit(2)
                            Text(suggestion.evidenceSummary)
                                .font(.quitCaptionRegular)
                                .foregroundColor(QuitTheme.muted)
                                .lineLimit(2)
                        }
                    }

                    HStack(spacing: Spacing.sm) {
                        Button("Accept") {
                            store.acceptPlanSuggestion(suggestion.id)
                        }
                        .buttonStyle(QuietButtonStyle())

                        Button("Dismiss") {
                            store.dismissPlanSuggestion(suggestion.id)
                        }
                        .font(.quitCaption)
                        .foregroundColor(QuitTheme.muted)
                    }
                }
                .quietCard()
            } else {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Label("Adaptive recovery", systemImage: "lock.fill")
                        .font(.quitHeadline)
                        .foregroundColor(QuitTheme.cocoa)
                    Text("Premium can turn your logged patterns into a more useful plan for the next hard moment.")
                        .font(.quitCaptionRegular)
                        .foregroundColor(QuitTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("See Premium support") {
                        openPlanSheet(.premium(.adaptiveRecovery))
                    }
                    .buttonStyle(QuietButtonStyle())
                }
                .quietCard()
            }
        }
    }

    private var planProfile: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Plan profile")
                .font(.quitHeadline)

            detailLine("Status", store.currentQuitPlan.quitStatus.title)
            detailLine("Readiness", store.currentQuitPlan.readinessStage)
            detailLine("Daily focus", store.dailyFocus)

            if let profile = store.userProfile {
                detailLine("Profile", "\(profile.nickname), age \(profile.age)")
            }

            if let background = store.smokingBackground {
                detailLine("Main challenge", background.mainChallenge.title)
            }

            if let savingsGoal = store.savingsGoalSummary {
                detailLine("Savings", savingsGoal)
            }
        }
        .quietCard()
    }

    private var quitDate: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Quit date")
                .font(.quitHeadline)

            DatePicker(
                "Target date",
                selection: Binding(
                    get: { store.currentQuitPlan.quitDate },
                    set: { store.updateQuitDate($0) }
                ),
                displayedComponents: .date
            )
            .font(.quitSubhead)

            Text(quitDateSummary)
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.muted)
        }
        .quietCard()
    }

    private var progressBaseline: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Progress baseline")
                .font(.quitHeadline)

            Stepper(
                "Baseline \(Int(store.currentQuitPlan.baselineCigarettesPerDay)) cigarettes/day",
                value: Binding(
                    get: { Int(store.currentQuitPlan.baselineCigarettesPerDay) },
                    set: {
                        store.updateProgressBaseline(
                            cigarettesPerDay: Double($0),
                            costPerPack: store.currentQuitPlan.costPerPack,
                            cigarettesPerPack: store.currentQuitPlan.cigarettesPerPack
                        )
                    }
                ),
                in: 0...80
            )

            Stepper(
                "Pack cost \(currency(store.currentQuitPlan.costPerPack))",
                value: Binding(
                    get: { store.currentQuitPlan.costPerPack },
                    set: {
                        store.updateProgressBaseline(
                            cigarettesPerDay: store.currentQuitPlan.baselineCigarettesPerDay,
                            costPerPack: $0,
                            cigarettesPerPack: store.currentQuitPlan.cigarettesPerPack
                        )
                    }
                ),
                in: 0...50,
                step: 0.5
            )
        }
        .font(.quitSubhead)
        .quietCard()
    }

    private var approach: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Approach")
                .font(.quitHeadline)
            Picker("Approach", selection: $store.quitMode) {
                Text("Taper").tag("Taper")
                Text("Cold turkey").tag("Cold turkey")
            }
            .pickerStyle(.segmented)

            if store.quitMode == "Taper" {
                taperControls
                taperPreview
            } else {
                Text("Prepare substitutes before the quit date.")
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
            }
        }
        .quietCard()
    }

    private var taperControls: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Stepper(
                "Current target \(Int(store.currentQuitPlan.taperTargetCigarettesPerDay)) cigarettes/day",
                value: Binding(
                    get: { Int(store.currentQuitPlan.taperTargetCigarettesPerDay) },
                    set: {
                        store.updateTaperSettings(
                            targetCigarettesPerDay: Double($0),
                            reductionStep: store.currentQuitPlan.taperReductionStep,
                            reductionIntervalDays: store.currentQuitPlan.taperReductionIntervalDays
                        )
                    }
                ),
                in: 0...80
            )

            Stepper(
                "Reduce by \(Int(store.currentQuitPlan.taperReductionStep))",
                value: Binding(
                    get: { Int(store.currentQuitPlan.taperReductionStep) },
                    set: {
                        store.updateTaperSettings(
                            targetCigarettesPerDay: store.currentQuitPlan.taperTargetCigarettesPerDay,
                            reductionStep: Double($0),
                            reductionIntervalDays: store.currentQuitPlan.taperReductionIntervalDays
                        )
                    }
                ),
                in: 0...20
            )

            Stepper(
                "Every \(store.currentQuitPlan.taperReductionIntervalDays) days",
                value: Binding(
                    get: { store.currentQuitPlan.taperReductionIntervalDays },
                    set: {
                        store.updateTaperSettings(
                            targetCigarettesPerDay: store.currentQuitPlan.taperTargetCigarettesPerDay,
                            reductionStep: store.currentQuitPlan.taperReductionStep,
                            reductionIntervalDays: $0
                        )
                    }
                ),
                in: 1...30
            )
        }
        .font(.quitSubhead)
    }

    private var taperPreview: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Upcoming targets")
                .font(.quitSubheadBold)

            ForEach(store.taperSchedule(days: 5)) { day in
                HStack {
                    Text(day.isToday ? "Today" : dayLabel(day.date))
                        .font(.quitCaption)
                        .foregroundColor(day.isToday ? QuitTheme.cocoa : QuitTheme.muted)
                    Spacer()
                    Text("\(Int(day.targetCigarettes)) cigarettes")
                        .font(.quitCaption)
                }
            }
        }
        .padding(.top, 4)
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            ForEach(store.triggerRules) { rule in
                planItemButton(
                    title: rule.trigger,
                    systemName: "bolt.fill",
                    badge: rule.isEnabled ? "On" : "Off",
                    isEnabled: rule.isEnabled
                ) {
                    openPlanSheet(.triggerRule(rule.id))
                }
            }

            addPlanItemButton(title: "Add trigger rule") {
                openPlanSheet(.newTriggerRule)
            }
            .accessibilityIdentifier("plan-add-trigger-rule-button")
        }
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            ForEach(store.userReasons) { reason in
                planItemButton(
                    title: reason.text,
                    systemName: reason.isPrimary ? "star.fill" : "heart.fill",
                    badge: reason.isPrimary ? "Primary" : nil
                ) {
                    openPlanSheet(.reason(reason.id))
                }
            }

            addPlanItemButton(title: "Add reason") {
                openPlanSheet(.newReason)
            }
            .accessibilityIdentifier("plan-add-reason-button")
        }
    }

    private var replacementActivities: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            ForEach(store.replacementActivities) { activity in
                planItemButton(
                    title: activity.title,
                    systemName: activity.category.systemImage,
                    badge: activity.isEnabled ? "On" : "Off",
                    isEnabled: activity.isEnabled
                ) {
                    openPlanSheet(.activity(activity.id))
                }
            }

            addPlanItemButton(title: "Add activity") {
                openPlanSheet(.newActivity)
            }
            .accessibilityIdentifier("plan-add-activity-button")
        }
    }

    @ViewBuilder
    private func planSheet(_ sheet: PlanSheet) -> some View {
        switch sheet {
        case .planDetails:
            planDetailsSheet
        case .goal:
            sheetShell(title: "Goal & pace") {
                quitDate
                approach
            }
        case .profile:
            sheetShell(title: "About my plan") {
                planProfile
                progressBaseline
            }
        case .triggers:
            sheetShell(title: "My triggers") { rules }
        case .alternatives:
            CravingActionsManagerView().tint(QuitTheme.ink)
        case .reasons:
            sheetShell(title: "My reasons") {
                reasons
                motivationVaultLink
            }
        case .rescue:
            sheetShell(title: "My rescue plan") {
                detailLine("Start here", store.currentQuitPlan.cravingRescuePlan.primaryScript)
                detailLine("Another option", store.currentQuitPlan.cravingRescuePlan.backupAction)
            }
        case .suggestion:
            sheetShell(title: "Plan update") {
                if store.highestPriorityPendingPlanSuggestion != nil {
                    compactSuggestedAdjustment
                } else {
                    Text("You're up to date.").font(.quitBody)
                }
            }
        case .privacy:
            sheetShell(title: "Privacy & data") { PrivacyAndDataView().environmentObject(store) }
        case .subscription:
            sheetShell(title: "Subscription") {
                SubscriptionAccountCard { openPlanSheet(.premium(.fullRescue)) }
            }
        case .motivationVault:
            MotivationVaultView()
                .environmentObject(store)
                .environmentObject(subscriptionStore)
        case .premium(let feature):
            PremiumPaywallView(feature: feature).environmentObject(subscriptionStore)
        case .triggerRule(let id):
            triggerRuleSheet(id)
        case .editTriggerRule(let id):
            triggerRuleSheet(id, editing: true)
        case .newTriggerRule:
            newTriggerRuleSheet
        case .reason(let id):
            reasonSheet(id)
        case .editReason(let id):
            reasonSheet(id, editing: true)
        case .newReason:
            newReasonSheet
        case .activity(let id):
            activitySheet(id)
        case .editActivity(let id):
            activitySheet(id, editing: true)
        case .newActivity:
            newActivitySheet
        case .notifications:
            NotificationSettingsView()
                .environmentObject(store)
                .environmentObject(subscriptionStore)
        }
    }

    private var planDetailsSheet: some View {
        sheetShell(title: "Plan settings") {
            planItemButton(title: "Goal & pace", systemName: "target") { openPlanSheet(.goal) }
                .accessibilityIdentifier("plan-goal-button")
            planItemButton(title: "Reminders", systemName: "bell", badge: notificationBadge) { openPlanSheet(.notifications) }
                .accessibilityIdentifier("plan-notification-settings-button")
            planItemButton(title: "About my plan", systemName: "person.crop.circle") { openPlanSheet(.profile) }
                .accessibilityIdentifier("plan-profile-button")
            planItemButton(title: "Privacy & data", systemName: "hand.raised") { openPlanSheet(.privacy) }
                .accessibilityIdentifier("plan-privacy-button")
            planItemButton(title: "Subscription", systemName: "checkmark.seal") { openPlanSheet(.subscription) }
                .accessibilityIdentifier("plan-subscription-button")
        }
    }

    private func planItemButton(
        title: String,
        systemName: String,
        badge: String? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.smd) {
                Image(systemName: systemName)
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                Text(title)
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                if let badge = badge {
                    planBadge(badge, isEnabled: isEnabled)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(QuitTheme.faint)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietRowButtonStyle())
        .opacity(isEnabled ? 1 : 0.62)
    }

    private func addPlanItemButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(L10n.key(title))
        }
        .buttonStyle(PrimaryActionButtonStyle(symbol: "plus"))
        .padding(.top, 2)
    }

    private func planBadge(_ text: String, isEnabled: Bool = true) -> some View {
        // counts read at a glance, so they're bigger than word badges like "On" or "Premium"
        let isCount = !text.isEmpty && text.allSatisfy(\.isNumber)
        return Text(text)
            .font(isCount ? .quitSection : .quitCaption)
            .monospacedDigit()
            .foregroundColor(isEnabled ? QuitTheme.cocoa : QuitTheme.muted)
            .padding(.horizontal, isCount ? 10 : 9)
            .padding(.vertical, isCount ? 3 : 5)
            .frame(minWidth: isCount ? 38 : nil)
            .background((isEnabled ? QuitTheme.sage : QuitTheme.peach).opacity(0.42))
            .cornerRadius(Radius.small)
    }

    private func sheetShell<Content: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        RootScreen {
            if let subtitle {
                Text(subtitle).font(.quitSubhead).foregroundColor(QuitTheme.muted)
            }
            if store.lastSaveStatus.isFailure || store.persistenceError != nil {
                StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
            }
            content()
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarHidden(false)
    }

    private func detailLine(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(label)
                .font(.quitCaption)
                .foregroundColor(QuitTheme.faint)
                .textCase(.uppercase)
            Text(value)
                .font(.quitInput)
                .foregroundColor(QuitTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private func sheetActionButton(
        title: String,
        systemName: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemName)
        }
        .buttonStyle(QuietButtonStyle())
    }

    private func deleteActionButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "trash")
        }
        .font(.quitHeadline)
        .foregroundColor(QuitTheme.cocoa)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 52)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .background(QuitTheme.background)
        .cornerRadius(Radius.control)
    }

    @ViewBuilder
    private func triggerRuleSheet(_ id: UUID, editing: Bool = false) -> some View {
        if let rule = store.triggerRules.first(where: { $0.id == id }) {
            if editing {
                sheetShell(title: "Edit rule") {
                    triggerRuleForm(
                        trigger: $editTrigger,
                        action: $editAction,
                        isEnabled: $editRuleEnabled,
                        saveTitle: "Save rule",
                        save: {
                            let trigger = editTrigger.trimmingCharacters(in: .whitespacesAndNewlines)
                            let action = editAction.trimmingCharacters(in: .whitespacesAndNewlines)
                            store.updateTriggerRule(
                                id: id,
                                trigger: editTrigger,
                                action: editAction,
                                isEnabled: editRuleEnabled
                            )
                            if !trigger.isEmpty && !action.isEmpty && !store.lastSaveStatus.isFailure {
                                closePlanSheet()
                            }
                        },
                        cancel: { editingRuleID = nil }
                    )
                }
            } else {
                let ruleIndex = index(of: rule.id, in: store.triggerRules)
                sheetShell(title: rule.trigger, subtitle: rule.isEnabled ? "Rule is on" : "Rule is off") {
                    detailLine("Do instead", rule.action)
                    VStack(spacing: Spacing.smd) {
                        sheetActionButton(
                            title: rule.isEnabled ? "Turn off rule" : "Turn on rule",
                            systemName: rule.isEnabled ? "power" : "play"
                        ) {
                            store.setTriggerRuleEnabled(rule.id, isEnabled: !rule.isEnabled)
                        }
                        sheetActionButton(title: "Edit rule", systemName: "pencil") {
                            beginRuleEdit(rule)
                        }
                        sheetActionButton(title: "Move up", systemName: "chevron.up") {
                            store.moveTriggerRule(rule.id, direction: -1)
                        }
                        .disabled(ruleIndex <= 0)
                        .opacity(ruleIndex <= 0 ? 0.48 : 1)
                        sheetActionButton(title: "Move down", systemName: "chevron.down") {
                            store.moveTriggerRule(rule.id, direction: 1)
                        }
                        .disabled(ruleIndex >= store.triggerRules.count - 1)
                        .opacity(ruleIndex >= store.triggerRules.count - 1 ? 0.48 : 1)
                        deleteActionButton(title: "Delete rule") {
                            store.deleteTriggerRule(rule.id)
                            closePlanSheet()
                        }
                    }
                }
            }
        } else {
            missingItemSheet(title: "Rule not found")
        }
    }

    private var newTriggerRuleSheet: some View {
        sheetShell(title: "Add trigger rule") {
            triggerRuleForm(
                trigger: $newTrigger,
                action: $newAction,
                saveTitle: "Add rule",
                save: saveNewTriggerRule,
                cancel: closePlanSheet
            )
        }
    }

    private func triggerRuleForm(
        trigger: Binding<String>,
        action: Binding<String>,
        isEnabled: Binding<Bool>? = nil,
        saveTitle: String,
        save: @escaping () -> Void,
        cancel: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            TextField("When this happens", text: trigger)
                .textFieldStyle(QuietFieldStyle())
                .accessibilityIdentifier("plan-trigger-field")
            TextField("Do this instead", text: action)
                .textFieldStyle(QuietFieldStyle())
                .accessibilityIdentifier("plan-action-field")
            if let isEnabled = isEnabled {
                Toggle("Turned on", isOn: isEnabled)
                    .font(.quitSubheadBold)
            }
            editButtons(saveTitle: saveTitle, save: save, cancel: cancel)
        }
    }

    @ViewBuilder
    private func reasonSheet(_ id: UUID, editing: Bool = false) -> some View {
        if let reason = store.userReasons.first(where: { $0.id == id }) {
            if editing {
                sheetShell(title: "Edit reason") {
                    VStack(alignment: .leading, spacing: Spacing.smd) {
                        TextField("Reason for quitting", text: $editReason)
                            .textFieldStyle(QuietFieldStyle())
                        editButtons(
                            saveTitle: "Save reason",
                            save: {
                                let text = editReason.trimmingCharacters(in: .whitespacesAndNewlines)
                                store.updateUserReason(reason.id, text: editReason)
                                if !text.isEmpty && !store.lastSaveStatus.isFailure {
                                    closePlanSheet()
                                }
                            },
                            cancel: { editingReasonID = nil }
                        )
                    }
                }
            } else {
                let reasonIndex = index(of: reason.id, in: store.userReasons)
                sheetShell(title: "Reason", subtitle: reason.isPrimary ? "Primary reason" : "Saved reason") {
                    detailLine("Reason", reason.text)
                    VStack(spacing: Spacing.smd) {
                        if !reason.isPrimary {
                            sheetActionButton(title: "Make primary", systemName: "star") {
                                store.setPrimaryUserReason(reason.id)
                            }
                        }
                        sheetActionButton(title: "Edit reason", systemName: "pencil") {
                            editingReasonID = reason.id
                            editReason = reason.text
                            selectedPlanSheet = .editReason(reason.id)
                        }
                        sheetActionButton(title: "Move up", systemName: "chevron.up") {
                            store.moveUserReason(reason.id, direction: -1)
                        }
                        .disabled(reasonIndex <= 0)
                        .opacity(reasonIndex <= 0 ? 0.48 : 1)
                        sheetActionButton(title: "Move down", systemName: "chevron.down") {
                            store.moveUserReason(reason.id, direction: 1)
                        }
                        .disabled(reasonIndex >= store.userReasons.count - 1)
                        .opacity(reasonIndex >= store.userReasons.count - 1 ? 0.48 : 1)
                        deleteActionButton(title: "Delete reason") {
                            store.deleteUserReason(reason.id)
                            closePlanSheet()
                        }
                    }
                }
            }
        } else {
            missingItemSheet(title: "Reason not found")
        }
    }

    private var newReasonSheet: some View {
        sheetShell(title: "Add reason") {
            VStack(alignment: .leading, spacing: Spacing.smd) {
                TextField("Reason for quitting", text: $newReason)
                    .textFieldStyle(QuietFieldStyle())
                    .accessibilityIdentifier("plan-reason-field")
                editButtons(
                    saveTitle: "Add reason",
                    save: saveNewReason,
                    cancel: closePlanSheet
                )
            }
        }
    }

    @ViewBuilder
    private func activitySheet(_ id: UUID, editing: Bool = false) -> some View {
        if let activity = store.replacementActivities.first(where: { $0.id == id }) {
            if editing {
                sheetShell(title: "Edit activity") {
                    activityForm(
                        title: $editActivityTitle,
                        instruction: $editActivityInstruction,
                        linkedTrigger: $editActivityLinkedTrigger,
                        category: $editActivityCategory,
                        isEnabled: $editActivityEnabled,
                        saveTitle: "Save activity",
                        save: {
                            let title = editActivityTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                            let instruction = editActivityInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
                            store.updateReplacementActivity(
                                id: activity.id,
                                title: editActivityTitle,
                                instruction: editActivityInstruction,
                                category: editActivityCategory,
                                linkedTrigger: editActivityLinkedTrigger,
                                isEnabled: editActivityEnabled
                            )
                            if !title.isEmpty && !instruction.isEmpty && !store.lastSaveStatus.isFailure {
                                closePlanSheet()
                            }
                        },
                        cancel: { editingActivityID = nil }
                    )
                }
            } else {
                let activityIndex = index(of: activity.id, in: store.replacementActivities)
                sheetShell(title: activity.title, subtitle: activity.isEnabled ? "Activity is on" : "Activity is off") {
                    detailLine("Instruction", activity.instruction)
                    detailLine("Category", activity.category.title)
                    if !activity.linkedTrigger.isEmpty {
                        detailLine("For trigger", activity.linkedTrigger)
                    }
                    VStack(spacing: Spacing.smd) {
                        sheetActionButton(
                            title: activity.isEnabled ? "Turn off activity" : "Turn on activity",
                            systemName: activity.isEnabled ? "power" : "play"
                        ) {
                            store.setReplacementActivityEnabled(activity.id, isEnabled: !activity.isEnabled)
                        }
                        sheetActionButton(title: "Edit activity", systemName: "pencil") {
                            beginActivityEdit(activity)
                        }
                        sheetActionButton(title: "Move up", systemName: "chevron.up") {
                            store.moveReplacementActivity(activity.id, direction: -1)
                        }
                        .disabled(activityIndex <= 0)
                        .opacity(activityIndex <= 0 ? 0.48 : 1)
                        sheetActionButton(title: "Move down", systemName: "chevron.down") {
                            store.moveReplacementActivity(activity.id, direction: 1)
                        }
                        .disabled(activityIndex >= store.replacementActivities.count - 1)
                        .opacity(activityIndex >= store.replacementActivities.count - 1 ? 0.48 : 1)
                        deleteActionButton(title: "Delete activity") {
                            store.deleteReplacementActivity(activity.id)
                            closePlanSheet()
                        }
                    }
                }
            }
        } else {
            missingItemSheet(title: "Activity not found")
        }
    }

    private var newActivitySheet: some View {
        sheetShell(title: "Add activity") {
            activityForm(
                title: $newActivityTitle,
                instruction: $newActivityInstruction,
                linkedTrigger: $newActivityLinkedTrigger,
                category: $newActivityCategory,
                saveTitle: "Add activity",
                save: saveNewActivity,
                cancel: closePlanSheet
            )
        }
    }

    private func activityForm(
        title: Binding<String>,
        instruction: Binding<String>,
        linkedTrigger: Binding<String>,
        category: Binding<ReplacementActivityCategory>,
        isEnabled: Binding<Bool>? = nil,
        saveTitle: String,
        save: @escaping () -> Void,
        cancel: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            TextField("Activity", text: title)
                .textFieldStyle(QuietFieldStyle())
                .accessibilityIdentifier("plan-activity-title-field")
            TextField("Instruction", text: instruction)
                .textFieldStyle(QuietFieldStyle())
                .accessibilityIdentifier("plan-activity-instruction-field")
            TextField("Linked trigger, optional", text: linkedTrigger)
                .textFieldStyle(QuietFieldStyle())
                .accessibilityIdentifier("plan-activity-trigger-field")
            Picker("Category", selection: category) {
                ForEach(ReplacementActivityCategory.userVisibleCases, id: \.self) { category in
                    Text(category.title).tag(category)
                }
            }
            .pickerStyle(.menu)
            if let isEnabled = isEnabled {
                Toggle("Turned on", isOn: isEnabled)
                    .font(.quitSubheadBold)
            }
            editButtons(saveTitle: saveTitle, save: save, cancel: cancel)
        }
    }

    private func missingItemSheet(title: String) -> some View {
        sheetShell(title: title) {
            Text("This item may have been removed.")
                .font(.quitInput)
                .foregroundColor(QuitTheme.muted)
            sheetActionButton(title: "Close", systemName: "xmark", action: closePlanSheet)
        }
    }

    // The modal toolbar owns cancellation and protects unsaved changes.
    private func editButtons(
        saveTitle: String,
        save: @escaping () -> Void,
        cancel _: @escaping () -> Void
    ) -> some View {
        Button(saveTitle, action: save)
            .buttonStyle(PrimaryActionButtonStyle(symbol: "checkmark"))
            .accessibilityIdentifier("plan-sheet-save-button")
    }

    private func beginRuleEdit(_ rule: TriggerRule) {
        editingRuleID = rule.id
        editTrigger = rule.trigger
        editAction = rule.action
        editRuleEnabled = rule.isEnabled
        selectedPlanSheet = .editTriggerRule(rule.id)
    }

    private func beginActivityEdit(_ activity: ReplacementActivity) {
        editingActivityID = activity.id
        editActivityTitle = activity.title
        editActivityInstruction = activity.instruction
        editActivityLinkedTrigger = activity.linkedTrigger
        editActivityCategory = activity.category
        editActivityEnabled = activity.isEnabled
        selectedPlanSheet = .editActivity(activity.id)
    }

    private func openPlanSheet(_ sheet: PlanSheet) {
        resetPlanSheetState()

        switch sheet {
        case .newTriggerRule:
            newTrigger = ""
            newAction = ""
        case .newReason:
            newReason = ""
        case .newActivity:
            newActivityTitle = ""
            newActivityInstruction = ""
            newActivityLinkedTrigger = ""
            newActivityCategory = .distraction
        default:
            break
        }

        if sheet.isModal {
            selectedPlanSheet = sheet
        } else if selectedPage == nil {
            selectedPage = sheet
        } else {
            selectedDetail = sheet
        }
    }

    private var hasUnsavedEdits: Bool {
        switch selectedPlanSheet {
        case .newTriggerRule: return !newTrigger.isEmpty || !newAction.isEmpty
        case .newReason: return !newReason.isEmpty
        case .newActivity:
            return !newActivityTitle.isEmpty || !newActivityInstruction.isEmpty || !newActivityLinkedTrigger.isEmpty || newActivityCategory != .distraction
        case .editTriggerRule(let id):
            guard let rule = store.triggerRules.first(where: { $0.id == id }) else { return false }
            return editTrigger != rule.trigger || editAction != rule.action || editRuleEnabled != rule.isEnabled
        case .editReason(let id):
            return editReason != store.userReasons.first(where: { $0.id == id })?.text
        case .editActivity(let id):
            guard let activity = store.replacementActivities.first(where: { $0.id == id }) else { return false }
            return editActivityTitle != activity.title || editActivityInstruction != activity.instruction || editActivityLinkedTrigger != activity.linkedTrigger || editActivityCategory != activity.category || editActivityEnabled != activity.isEnabled
        default: return false
        }
    }

    private func cancelPlanEdit() {
        if hasUnsavedEdits { confirmDiscard = true } else { closePlanSheet() }
    }

    private func closePlanSheet() {
        if selectedPlanSheet != nil {
            selectedPlanSheet = nil
        } else if selectedDetail != nil {
            selectedDetail = nil
        } else {
            selectedPage = nil
        }
        resetPlanSheetState()
    }

    private func resetPlanSheetState() {
        editingRuleID = nil
        editingReasonID = nil
        editingActivityID = nil
    }

    private func saveNewTriggerRule() {
        let trigger = newTrigger.trimmingCharacters(in: .whitespacesAndNewlines)
        let action = newAction.trimmingCharacters(in: .whitespacesAndNewlines)
        store.addTriggerRule(trigger: newTrigger, action: newAction)
        if !trigger.isEmpty && !action.isEmpty && !store.lastSaveStatus.isFailure {
            closePlanSheet()
        }
    }

    private func saveNewReason() {
        let reason = newReason.trimmingCharacters(in: .whitespacesAndNewlines)
        store.addUserReason(newReason, isPrimary: store.userReasons.isEmpty)
        if !reason.isEmpty && !store.lastSaveStatus.isFailure {
            closePlanSheet()
        }
    }

    private func saveNewActivity() {
        let title = newActivityTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let instruction = newActivityInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        store.addReplacementActivity(
            title: newActivityTitle,
            instruction: newActivityInstruction,
            category: newActivityCategory,
            linkedTrigger: newActivityLinkedTrigger
        )
        if !title.isEmpty && !instruction.isEmpty && !store.lastSaveStatus.isFailure {
            closePlanSheet()
        }
    }

    private func index<T: Identifiable>(of id: T.ID, in values: [T]) -> Int {
        values.firstIndex { $0.id == id } ?? 0
    }

    private var notificationBadge: String {
        let count = store.plannedNotificationItems.count
        if count > 0 {
            return count == 1 ? "1 on" : "\(count) on"
        }
        return store.notificationSettings.riskyWindowEnabled ? "Learning" : "Off"
    }

    private var quitDateSummary: String {
        let today = Calendar.current.startOfDay(for: store.currentCheckInDate)
        let quitDate = Calendar.current.startOfDay(for: store.currentQuitPlan.quitDate)
        let days = Calendar.current.dateComponents([.day], from: today, to: quitDate).day ?? 0
        if days == 0 {
            return "Quit date is today. Keep the rescue plan close."
        }
        if days > 0 {
            return days == 1 ? "1 day away." : "\(days) days away."
        }
        return store.currentQuitPlan.quitStatus == .alreadyQuit
            ? "Keep your next craving response ready."
            : "You can adjust this date as your plan changes."
    }

    private func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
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

private enum PlanSheet: Identifiable {
    case planDetails
    case goal, profile, triggers, alternatives, reasons, rescue, suggestion, privacy, subscription, motivationVault
    case premium(PremiumFeature)
    case triggerRule(UUID), editTriggerRule(UUID)
    case newTriggerRule
    case reason(UUID), editReason(UUID)
    case newReason
    case activity(UUID), editActivity(UUID)
    case newActivity
    case notifications

    var isEditor: Bool {
        switch self {
        case .newTriggerRule, .newReason, .newActivity, .editTriggerRule, .editReason, .editActivity: return true
        default: return false
        }
    }

    var isModal: Bool {
        switch self {
        case .editTriggerRule, .editReason, .editActivity, .newTriggerRule, .newReason, .newActivity, .premium, .motivationVault, .notifications: return true
        default: return false
        }
    }

    var id: String {
        switch self {
        case .planDetails:
            return "plan-details"
        case .goal: return "goal"
        case .profile: return "profile"
        case .triggers: return "triggers"
        case .alternatives: return "alternatives"
        case .reasons: return "reasons"
        case .rescue: return "rescue"
        case .suggestion: return "suggestion"
        case .privacy: return "privacy"
        case .subscription: return "subscription"
        case .motivationVault: return "motivation-vault"
        case .premium(let feature): return "premium-\(feature.rawValue)"
        case .editTriggerRule(let id): return "edit-rule-\(id)"
        case .editReason(let id): return "edit-reason-\(id)"
        case .editActivity(let id): return "edit-activity-\(id)"
        case .triggerRule(let id):
            return "trigger-rule-\(id.uuidString)"
        case .newTriggerRule:
            return "new-trigger-rule"
        case .reason(let id):
            return "reason-\(id.uuidString)"
        case .newReason:
            return "new-reason"
        case .activity(let id):
            return "activity-\(id.uuidString)"
        case .newActivity:
            return "new-activity"
        case .notifications:
            return "notifications"
        }
    }
}

private extension ReplacementActivityCategory {
    var systemImage: String {
        switch self {
        case .movement:
            return "figure.walk"
        case .breathing:
            return "wind"
        case .sensory:
            return "drop.fill"
        case .support:
            return "sparkles"
        case .journaling:
            return "square.and.pencil"
        case .distraction:
            return "sparkles"
        }
    }
}
