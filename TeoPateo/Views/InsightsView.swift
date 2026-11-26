import SwiftUI

struct InsightsView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedDay: Date?
    @State private var pattern = Pattern.triggers

    private enum Pattern: String, CaseIterable {
        case triggers = "Triggers", times = "Times"
    }

    private var insights: CalculatedInsights { store.calculatedInsights }
    private var week: [CravingHeatDay] { Array(insights.heatMapDays.suffix(7)) }
    private var selected: CravingHeatDay? { week.first { $0.date == selectedDay } }

    private var hasPatterns: Bool { subscriptionStore.hasAccess(to: .personalizedInsights) }

    var body: some View {
        NavigationView {
            overview
                .navigationTitle("Progress")
                .navigationBarTitleDisplayMode(.inline)
                .insightsNavigationStyle()
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink {
                            HistoryTimelineView()
                        } label: {
                            Image(systemName: "clock.arrow.circlepath")
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Open full history")
                        .accessibilityIdentifier("open-history-button")
                    }
                }
        }
        .navigationViewStyle(.stack)
        .accentColor(QuitTheme.cocoa)
    }

    /// Runs, records and milestones are free; patterns and "One thing to try" stay Premium.
    private var overview: some View {
        let input = store.progressInput
        let all = ProgressEngine.statuses(input, earned: store.earnedMilestones)
        let earnedCount = all.filter(\.isEarned).count
        let next = all.first { $0.definition.category == .smokeFreeDays && !$0.isEarned }
            ?? all.first { $0.definition.category == .cravings && !$0.isEarned }
        let records = ProgressEngine.records(input)
        return RootScreen {
            saveStatus
            NavigationLink { RunsView() } label: { RunHeroView(input: input) }
                .buttonStyle(PressFeedbackButtonStyle())
                .accessibilityHint("Opens your runs.")
                .accessibilityIdentifier("progress-run-button")
            if let next {
                NavigationLink { MilestonesView() } label: { nextMilestoneCard(next) }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .accessibilityIdentifier("progress-next-milestone-button")
            }
            weekTable(ProgressEngine.weekComparison(input))
            VStack(spacing: 0) {
                NavigationLink { RecordsView() } label: {
                    progressRow("Personal records", recordsSubtitle(records), "chart.line.uptrend.xyaxis")
                }
                .buttonStyle(QuietRowButtonStyle())
                .accessibilityIdentifier("progress-records-button")
                Divider()
                NavigationLink { MilestonesView() } label: {
                    progressRow("Milestones", "\(earnedCount) earned" + (next.map { " · next \(ProgressFormat.until($0))" } ?? ""), "flag")
                }
                .buttonStyle(QuietRowButtonStyle())
                .accessibilityIdentifier("progress-milestones-button")
                Divider()
                NavigationLink { BadgesView() } label: {
                    progressRow("Badges", "\(earnedCount) collected" + (next.flatMap { status in status.definition.badgeName.map { " · \($0) \(ProgressFormat.until(status))" } } ?? ""), "tshirt")
                }
                .buttonStyle(QuietRowButtonStyle())
                .accessibilityIdentifier("progress-badges-button")
                Divider()
                if hasPatterns {
                    NavigationLink { ChallengesView() } label: {
                        progressRow("Challenges", challengeSubtitle, "target")
                    }
                    .buttonStyle(QuietRowButtonStyle())
                    .accessibilityIdentifier("progress-challenges-button")
                    Divider()
                    NavigationLink { patterns } label: {
                        progressRow("Your patterns", insights.topTriggers.first.map { "\($0.name) comes up most" } ?? "Your craving week", "chart.bar")
                    }
                    .buttonStyle(QuietRowButtonStyle())
                    .accessibilityIdentifier("progress-patterns-button")
                    if insights.cravingsLogged > 0 {
                        Divider()
                        NavigationLink { nextStep } label: {
                            progressRow("One thing to try", store.highestPriorityPendingPlanSuggestion?.title ?? insights.planAdjustment.title, "arrow.turn.up.right")
                        }
                        .buttonStyle(QuietRowButtonStyle())
                        .accessibilityIdentifier("insights-next-step-button")
                    }
                } else {
                    Button { subscriptionStore.presentPaywall(for: .personalizedInsights) } label: {
                        progressRow("Challenges", "Part of Premium", "target")
                    }
                    .buttonStyle(QuietRowButtonStyle())
                    .accessibilityIdentifier("progress-challenges-button")
                    Divider()
                    Button { subscriptionStore.presentPaywall(for: .personalizedInsights) } label: {
                        progressRow("Your patterns", "Part of Premium", "chart.bar")
                    }
                    .buttonStyle(QuietRowButtonStyle())
                    .accessibilityIdentifier("progress-patterns-button")
                }
            }
        }
        .clipped()
    }

    private var challengeSubtitle: String {
        if let active = store.activeChallenge {
            return "\(active.title) · \(store.challengeProgress(active).count) of \(active.goal)"
        }
        if let result = store.unseenChallengeResult {
            return "\(result.title) · \(result.outcome == .completed ? "complete" : "ended")"
        }
        return "Pick one for this week"
    }

    private func recordsSubtitle(_ records: ProgressRecords) -> String {
        let longestRun = max(records.runNow, records.runPreviousBest)
        let bestStreak = max(records.rescue.current, records.rescue.previousBest)
        if longestRun > 0 { return "Longest run: \(ProgressFormat.days(longestRun))" }
        if bestStreak > 0 { return "Cravings in a row: \(bestStreak)" }
        return "Your bests show up here"
    }

    private func nextMilestoneCard(_ status: MilestoneStatus) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text("Next milestone")
                Spacer(minLength: Spacing.sm)
                Text(ProgressFormat.remaining(status))
            }
            .font(.quitLabel)
            .foregroundColor(QuitTheme.muted)
            Text(ProgressFormat.goalTitle(status.definition)).font(.quitHeadline).foregroundColor(QuitTheme.ink)
            ProgressBar(fraction: status.fraction).padding(.top, Spacing.sm)
        }
        .quietCard()
        .accessibilityElement(children: .combine)
    }

    private func weekTable(_ week: WeekComparison) -> some View {
        let last = week.last
        let previous = week.previous
        func rate(_ totals: WeekTotals) -> Double { totals.logged == 0 ? 0 : Double(totals.handled) / Double(totals.logged) }
        func handled(_ totals: WeekTotals) -> String { totals.logged == 0 ? "None" : "\(totals.handled) of \(totals.logged)" }
        return VStack(alignment: .leading, spacing: 2) {
            Text("Last 7 days").typeSection()
            Text("Compared with the 7 days before").font(.quitLabel).foregroundColor(QuitTheme.muted)
            VStack(spacing: 0) {
                weekRow(nil, "Last 7", "7 before", better: false)
                Divider()
                weekRow("Cravings handled", handled(last), handled(previous), better: last.logged > 0 && previous.logged > 0 && rate(last) > rate(previous))
                Divider()
                weekRow("Smoke-free days", "\(last.smokeFreeDays)", "\(previous.smokeFreeDays)", better: last.smokeFreeDays > previous.smokeFreeDays)
                Divider()
                weekRow("Estimated saved", ProgressFormat.money(last.saved), ProgressFormat.money(previous.saved), better: last.saved > previous.saved)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 2)
            .background(QuitSurface())
            .padding(.top, Spacing.smd)
        }
    }

    private func weekRow(_ title: String?, _ last: String, _ previous: String, better: Bool) -> some View {
        HStack(spacing: 0) {
            Text(title ?? "").font(.quitSubhead).foregroundColor(QuitTheme.ink).frame(maxWidth: .infinity, alignment: .leading)
            ForEach([(last, better), (previous, false)], id: \.0) { value, highlighted in
                Text(value)
                    .font(title == nil ? .quitLabel : .quitHeadline)
                    .foregroundColor(title == nil ? QuitTheme.muted : QuitTheme.ink)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, 2)
                    .background(highlighted ? QuitTheme.sage.opacity(0.55) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .frame(width: 92, alignment: .trailing)
            }
        }
        .frame(minHeight: title == nil ? 38 : 50)
        .accessibilityElement(children: .combine)
    }

    private func progressRow(_ title: String, _ subtitle: String, _ symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.quitHeadline)
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: 48, height: 48)
                .background(QuitTheme.peach, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.quitHeadline).foregroundColor(QuitTheme.ink)
                Text(subtitle).font(.quitSubhead).foregroundColor(QuitTheme.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Spacing.sm)
            Image(systemName: "chevron.right").font(.quitCaption).foregroundColor(QuitTheme.ink).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var patterns: some View {
        RootScreen {
            weekSnapshot
            if insights.cravingsLogged == 0 {
                firstInsight
            } else {
                patternPreview
            }
        }
        .clipped()
        .navigationTitle("Your patterns")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
    }

    @ViewBuilder
    private var saveStatus: some View {
        if store.lastSaveStatus.isFailure || store.persistenceError != nil {
            StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
        }
    }

    private var weekSnapshot: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(selected.map { $0.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) } ?? "Your last 7 days")
                .font(.quitLabel)
                .foregroundColor(QuitTheme.muted)
                .accessibilityIdentifier("insights-period-label")
            HStack(alignment: .center, spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("\(selected?.count ?? week.reduce(0) { $0 + $1.count })")
                        .font(.quitDisplay)
                        .monospacedDigit()
                        .foregroundColor(QuitTheme.ink)
                        .accessibilityIdentifier("insights-craving-count")
                    Text("cravings logged")
                        .font(.quitSection)
                        .foregroundColor(QuitTheme.ink)
                }
                Spacer(minLength: 0)
                if !dynamicTypeSize.isAccessibilitySize {
                    TeoMascotView(expression: .curious)
                        .frame(width: 104, height: 104)
                        .accessibilityHidden(true)
                }
            }
            weekChart
            Group {
                if let selected {
                    NavigationLink {
                        HistoryTimelineView(day: selected.date)
                    } label: {
                        HStack {
                            Text("See this day's story")
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                    }
                    .accessibilityIdentifier("insights-day-history-button")
                } else {
                    Text("Tap a day to see its story.")
                        .foregroundColor(QuitTheme.muted)
                }
            }
            .font(.quitSubhead)
            .frame(minHeight: 44, alignment: .leading)
        }
    }

    private var weekChart: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: Spacing.xs) {
                    ForEach(week) { day in
                        let isSelected = selectedDay == day.date
                        Button {
                            Haptics.selection()
                            withAnimation(.easeOut(duration: reduceMotion ? 0 : 0.16)) {
                                selectedDay = isSelected ? nil : day.date
                            }
                        } label: {
                            VStack(spacing: Spacing.sm) {
                                ZStack(alignment: .bottom) {
                                    Capsule().fill(QuitTheme.sage.opacity(0.12))
                                    if day.count > 0 {
                                        Capsule()
                                            .fill(isSelected ? QuitTheme.cocoa : QuitTheme.sage)
                                            .frame(height: max(12, 88 * CGFloat(day.count) / CGFloat(max(week.map(\.count).max() ?? 1, 1))))
                                    }
                                }
                                .frame(width: 24, height: 88)
                                Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                    .font(.quitCaption)
                                    .foregroundColor(isSelected ? QuitTheme.cocoa : QuitTheme.muted)
                                Circle()
                                    .fill(isSelected ? QuitTheme.cocoa : .clear)
                                    .frame(width: 4, height: 4)
                            }
                            .frame(width: max(44, (proxy.size.width - 24) / 7))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressFeedbackButtonStyle())
                        .accessibilityLabel("\(day.date.formatted(.dateTime.weekday(.wide).month(.wide).day())), \(day.count) logged cravings")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityIdentifier("insights-day-\(week.firstIndex(of: day) ?? 0)")
                    }
                }
            }
        }
        .frame(height: dynamicTypeSize.isAccessibilitySize ? 176 : 132)
    }

    private var firstInsight: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Your story is just starting.")
                .typeSection()
            Text("As you log cravings, we'll look for the moments and triggers that repeat. No logs doesn't mean no cravings.")
                .typeBodySecondary()
            Button("Check in with Teo") { store.selectedTab = .checkIn }
                .buttonStyle(PrimaryActionButtonStyle())
                .accessibilityIdentifier("insights-check-in-button")
        }
        .padding(Spacing.md)
        .background(QuitTheme.peachSoft, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    private var patternPreview: some View {
        NavigationLink {
            patternDetail
        } label: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text(insights.cravingsLogged < 3 ? "An early clue" : "A pattern to notice")
                        .font(.quitLabel)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                }
                .foregroundColor(QuitTheme.muted)
                Text(insights.topTriggers.first?.name ?? insights.riskWindows.first?.title ?? "Keep noticing the moment")
                    .font(.quitTitle)
                    .foregroundColor(QuitTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(patternSummary)
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.md)
            .background(QuitTheme.peachSoft, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityIdentifier("insights-patterns-button")
    }

    private var patternSummary: String {
        if let trigger = insights.topTriggers.first {
            return "Named in \(trigger.count) of \(insights.cravingsLogged) cravings overall."
        }
        if let window = insights.riskWindows.first {
            return "\(window.cravingCount) cravings started around this time across your history."
        }
        return "Choose a trigger when you log your next craving."
    }

    private var patternDetail: some View {
        RootScreen {
            Text("What comes up most.").typeDisplay()
            Text("From all your logged cravings. These are observations, not predictions.")
                .typeBodySecondary()
            Picker("Explore patterns", selection: $pattern) {
                ForEach(Pattern.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("insights-pattern-picker")
            VStack(alignment: .leading, spacing: Spacing.lg) {
                if pattern == .triggers {
                    if insights.topTriggers.isEmpty {
                        Text("Add a trigger to a craving log to start seeing connections.").typeBodySecondary()
                    }
                    ForEach(insights.topTriggers) { trigger in
                        patternBar(title: trigger.name, count: trigger.count, share: trigger.share)
                    }
                    Text("A craving can have more than one trigger.").font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                } else {
                    if insights.riskWindows.isEmpty {
                        Text("Logged cravings will show which times come up most often.").typeBodySecondary()
                    }
                    ForEach(insights.riskWindows) { window in
                        patternBar(title: window.title, count: window.cravingCount, share: window.share)
                    }
                }
            }
            .padding(.vertical, Spacing.md)
            Text(insights.cravingsLogged < 3 ? "Just an early clue. A few more logs will give this more context." : "Based on \(insights.cravingsLogged) logged cravings. Your next experience may be different.")
                .typeBodySecondary()
            NavigationLink { nextStep } label: {
                Label("Find a next step", systemImage: "arrow.right")
            }
            .buttonStyle(PrimaryActionButtonStyle())
        }
        .clipped()
        .navigationTitle("Triggers and times")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
    }

    private func patternBar(title: String, count: Int, share: Double) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.quitHeadline)
                Spacer(minLength: Spacing.sm)
                Text("\(count)").font(.quitHeadline).monospacedDigit()
            }
            GeometryReader { proxy in
                Capsule().fill(QuitTheme.sage.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule().fill(QuitTheme.sage)
                            .frame(width: proxy.size.width * max(0, min(share, 1)))
                    }
            }
            .frame(height: 12)
        }
        .foregroundColor(QuitTheme.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(count) of \(insights.cravingsLogged) logged cravings")
    }

    private var nextStep: some View {
        RootScreen {
            saveStatus
            Text("One small adjustment.").typeDisplay()
            VStack(alignment: .leading, spacing: Spacing.lg) {
                if let suggestion = store.highestPriorityPendingPlanSuggestion {
                    Text(suggestion.title).typeSection()
                    Text(suggestion.suggestedAction).typeBody()
                    DisclosureGroup("Why this suggestion?") {
                        Text(suggestion.evidenceSummary + "\n\n" + suggestion.explanation)
                            .typeBodySecondary().padding(.top, Spacing.sm)
                    }
                    Button("Add to my plan") {
                        if store.acceptPlanSuggestion(suggestion.id) { store.selectedTab = .plan }
                    }
                    .buttonStyle(PrimaryActionButtonStyle(symbol: "plus"))
                    .accessibilityIdentifier("insights-apply-suggestion-button")
                    Button("Dismiss suggestion") { store.dismissPlanSuggestion(suggestion.id) }
                        .font(.quitSubheadBold).frame(minHeight: 44)
                } else {
                    Text(insights.planAdjustment.title).typeSection()
                    Text(insights.planAdjustment.detail).typeBodySecondary()
                    if store.canApplyPlanAdjustmentSuggestion {
                        Button("Add to my plan") {
                            if store.applyPlanAdjustmentSuggestion() { store.selectedTab = .plan }
                        }
                        .buttonStyle(PrimaryActionButtonStyle(symbol: "plus"))
                        .accessibilityIdentifier("insights-apply-suggestion-button")
                    }
                    Button("Open my plan") { store.selectedTab = .plan }
                        .buttonStyle(QuietButtonStyle())
                        .accessibilityIdentifier("insights-open-plan-button")
                }
            }
        }
        .clipped()
        .navigationTitle("Next step")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
    }
}

struct HistoryTimelineView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var selectedEntry: HistoryEntry?
    var day: Date? = nil

    private var groups: [HistoryDayGroup] {
        guard let day else { return store.historyGroups }
        let entries = store.historyEntries(on: day)
        return entries.isEmpty ? [] : [HistoryDayGroup(day: day, entries: entries)]
    }

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.lg) {
                    StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                    if groups.isEmpty {
                        Text(day == nil ? "Your story starts here." : "Nothing saved for this day.")
                            .typeSection()
                        Text("Saved cravings, check-ins and recovery notes will appear here.")
                            .typeBodySecondary()
                    }
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: Spacing.smd) {
                            Text(dayTitle(group.day))
                                .font(.quitLabel).foregroundColor(QuitTheme.muted)
                            ForEach(group.entries) { entry in
                                Button { selectedEntry = entry } label: { historyRow(entry) }
                                    .buttonStyle(QuietRowButtonStyle())
                                    .accessibilityIdentifier("history-row-\(entry.kind.rawValue)-\(entry.title)")
                            }
                        }
                    }
                }
                .padding(Spacing.lg)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .clipped()
        }
        .navigationTitle(day.map { $0.formatted(.dateTime.month(.abbreviated).day()) } ?? "History")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
        .sheet(item: $selectedEntry) { entry in
            HistoryEntryDetailView(entry: entry).environmentObject(store)
        }
    }

    private func historyRow(_ entry: HistoryEntry) -> some View {
        HStack(alignment: .top, spacing: Spacing.smd) {
            Image(systemName: icon(for: entry.kind))
                .font(.system(size: IconSize.discGlyph, weight: .bold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: 44, height: 44)
                .background(QuitTheme.peachSoft, in: Circle())
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(entry.title).font(.quitSubheadBold).foregroundColor(QuitTheme.ink)
                Text(timeTitle(entry.date)).font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                Text(entry.detail).font(.quitSubhead).foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.vertical, Spacing.sm)
        .contentShape(Rectangle())
    }

    private func icon(for kind: HistoryEntry.Kind) -> String {
        switch kind {
        case .craving: return "timer"
        case .checkIn: return "checkmark"
        case .slip: return "arrow.uturn.left"
        }
    }
}

private struct HistoryEntryDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TeoPateoStore
    let entry: HistoryEntry

    @State private var isEditing = false
    @State private var slipDraft = ""
    @State private var recoveryDraft = ""
    @State private var isDeletePresented = false

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    detailHeader
                    StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                    detailBody
                    actions
                }
                .padding(24)
            }
        }
        .onAppear(perform: syncDrafts)
        .alert("Delete this record?", isPresented: $isDeletePresented) {
            Button("Delete", role: .destructive) {
                deleteEntry()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the record from history and insights.")
        }
    }

    private var detailHeader: some View {
        HStack(alignment: .top) {
            ScreenHeader(eyebrow: entry.kind.rawValue, title: entry.title)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: IconSize.buttonGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.button, height: IconSize.button)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())
            }
            .accessibilityLabel("Close detail")
        }
    }

    @ViewBuilder
    private var detailBody: some View {
        switch entry.kind {
        case .craving:
            if let event = store.cravingEvents.first(where: { $0.id == entry.recordID }) {
                cravingDetail(event)
            } else {
                missingDetail
            }
        case .checkIn:
            if let checkIn = store.dailyCheckIns.first(where: { $0.id == entry.recordID }) {
                checkInDetail(checkIn)
            } else {
                missingDetail
            }
        case .slip:
            if let event = store.slipEvents.first(where: { $0.id == entry.recordID }) {
                slipDetail(event)
            } else {
                missingDetail
            }
        }
    }

    private var missingDetail: some View {
        Text("This record is no longer available.")
            .font(.quitSubhead)
            .foregroundColor(QuitTheme.muted)
            .quietCard()
    }

    private func cravingDetail(_ event: CravingEvent) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            detailLine("Time", "\(dayTitle(entry.date)) at \(timeTitle(entry.date))")
            detailLine("Duration", durationTitle(event.durationSeconds))
            detailLine("Outcome", entry.title)
            detailLine("Triggers", event.selectedTriggers.isEmpty ? "No trigger selected" : event.selectedTriggers.joined(separator: ", "))
            if let initial = event.initialIntensity {
                detailLine("Initial intensity", "\(Int(initial))")
            }
            if let final = event.finalIntensity {
                detailLine("Final intensity", "\(Int(final))")
            }
            if let activityID = event.helpedActivityID,
               let activity = store.replacementActivities.first(where: { $0.id == activityID }) {
                detailLine("Activity tried", activity.title)
            }
            if !event.reflectionNote.isEmpty {
                detailLine("Note", event.reflectionNote)
            }
        }
        .quietCard()
    }

    private func checkInDetail(_ checkIn: DailyCheckIn) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            detailLine("Date", dayTitle(checkIn.date))
            detailLine("Mood", "\(Int(checkIn.mood))")
            detailLine("Stress", "\(Int(checkIn.stress))")
            detailLine("Confidence", "\(Int(checkIn.confidence))")
            detailLine("Smoking", checkIn.smokedToday == true ? "\(checkIn.cigarettesSmoked) cigarette\(checkIn.cigarettesSmoked == 1 ? "" : "s")" : "No smoke")
            if let target = checkIn.taperTargetCigarettes {
                detailLine("Taper target", "\(Int(target)) cigarette\(Int(target) == 1 ? "" : "s")")
            }

            if isEditing {
                if checkIn.smokedToday == true {
                    noteEditor("Slip note", text: $slipDraft)
                }
            } else {
                if checkIn.smokedToday == true {
                    detailLine("Slip note", checkIn.slipNote.isEmpty ? "No slip note" : checkIn.slipNote)
                }
            }
        }
        .quietCard()
    }

    private func slipDetail(_ event: SlipEvent) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            detailLine("Time", "\(dayTitle(event.occurredAt)) at \(timeTitle(event.occurredAt))")
            detailLine("Cigarettes", "\(event.cigarettesSmoked)")
            detailLine("Triggers", event.selectedTriggers.isEmpty ? "No trigger selected" : event.selectedTriggers.joined(separator: ", "))
            if !event.context.isEmpty {
                detailLine("Context", event.context)
            }

            if isEditing {
                noteEditor("Note", text: $slipDraft)
                noteEditor("Recovery action", text: $recoveryDraft)
            } else {
                detailLine("Note", event.note.isEmpty ? "No note" : event.note)
                detailLine("Recovery action", event.recoveryAction.isEmpty ? "No recovery action" : event.recoveryAction)
            }
        }
        .quietCard()
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            if canEditNotes {
                Button(isEditing ? "Save notes" : "Edit notes") {
                    isEditing ? saveNotes() : beginEditing()
                }
                .buttonStyle(PrimaryActionButtonStyle(symbol: isEditing ? "checkmark" : "pencil"))
                .accessibilityIdentifier("history-edit-save-notes-button")

                if isEditing {
                    Button("Cancel") {
                        isEditing = false
                        syncDrafts()
                    }
                    .buttonStyle(QuietButtonStyle())
                }
            }

            Button("Delete record", role: .destructive) {
                isDeletePresented = true
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityIdentifier("history-delete-record-button")
        }
    }

    private var canEditNotes: Bool {
        switch entry.kind {
        case .checkIn:
            return store.dailyCheckIns.first(where: { $0.id == entry.recordID })?.smokedToday == true
        case .slip:
            return true
        case .craving:
            return false
        }
    }

    private func detailLine(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(label)
                .font(.quitCaption)
                .foregroundColor(QuitTheme.muted)
            Text(value)
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func noteEditor(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(label)
                .font(.quitCaption)
                .foregroundColor(QuitTheme.muted)
            TextEditor(text: text)
                .quietEditor(minHeight: 96)
                .accessibilityIdentifier(label == "Recovery action" ? "history-recovery-editor" : "history-note-editor")
        }
    }

    private func beginEditing() {
        syncDrafts()
        isEditing = true
    }

    private func saveNotes() {
        switch entry.kind {
        case .checkIn:
            store.updateDailyCheckInSlipNote(id: entry.recordID, slipNote: slipDraft)
        case .slip:
            store.updateSlipEventNotes(id: entry.recordID, note: slipDraft, recoveryAction: recoveryDraft)
        case .craving:
            return
        }
        guard !store.lastSaveStatus.isFailure else { return }
        isEditing = false
    }

    private func deleteEntry() {
        switch entry.kind {
        case .craving:
            store.deleteCravingEvent(entry.recordID)
        case .checkIn:
            store.deleteDailyCheckIn(entry.recordID)
        case .slip:
            store.deleteSlipEvent(entry.recordID)
        }
        guard !store.lastSaveStatus.isFailure else { return }
        dismiss()
    }

    private func syncDrafts() {
        switch entry.kind {
        case .checkIn:
            guard let checkIn = store.dailyCheckIns.first(where: { $0.id == entry.recordID }) else { return }
            slipDraft = checkIn.slipNote
        case .slip:
            guard let event = store.slipEvents.first(where: { $0.id == entry.recordID }) else { return }
            slipDraft = event.note
            recoveryDraft = event.recoveryAction
        case .craving:
            return
        }
    }
}

private func dayTitle(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .none
    return formatter.string(from: date)
}

private func timeTitle(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateStyle = .none
    formatter.timeStyle = .short
    return formatter.string(from: date)
}

private func durationTitle(_ seconds: Int) -> String {
    let minutes = max(seconds, 0) / 60
    if minutes <= 0 {
        return "Under 1 minute"
    }
    return minutes == 1 ? "1 minute" : "\(minutes) minutes"
}

extension View {
    @ViewBuilder
    func insightsNavigationStyle() -> some View {
        if #available(iOS 16.0, *) {
            self.toolbarBackground(QuitTheme.background, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        } else {
            self
        }
    }
}
