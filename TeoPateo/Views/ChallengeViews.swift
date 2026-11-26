import SwiftUI

// MARK: - Root

/// Challenges: the running one, a result not seen yet, or the picker. One at a time.
struct ChallengesView: View {
    @EnvironmentObject private var store: TeoPateoStore

    var body: some View {
        Group {
            if let active = store.activeChallenge {
                ChallengeActiveView(challenge: active)
            } else if let result = store.unseenChallengeResult {
                ChallengeResultView(challenge: result)
            } else {
                ChallengePickView()
            }
        }
        .navigationTitle("Challenges")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
        .onAppear { store.settleChallenge() }
    }
}

// MARK: - Pick

struct ChallengePickView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var pickedTrigger: String?

    var body: some View {
        let suggestions = ChallengeEngine.suggestions(store.progressInput)
        let trigger = suggestions.triggers.first { $0.name == pickedTrigger } ?? suggestions.triggers.first
        RootScreen {
            HStack(alignment: .bottom) {
                Text("Pick one\nfor this week.").typeDisplay().fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !dynamicTypeSize.isAccessibilitySize {
                    Image("TeoWaiting").resizable().scaledToFit().frame(width: 96).accessibilityHidden(true)
                }
            }
            if let trigger {
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    if suggestions.triggers.count > 1 {
                        triggerChips(suggestions.triggers, selected: trigger.name)
                    }
                    hero(ChallengeSpec(kind: .trigger, trigger: trigger.name), isTop: trigger.count > 0 && trigger == suggestions.triggers.first)
                }
            }
            HStack(alignment: .top, spacing: Spacing.smd) {
                if let hour = suggestions.peakHour {
                    tile(ChallengeSpec(kind: .riskWindow, hour: hour), detail: "Your peak hour")
                }
                tile(
                    ChallengeSpec(kind: .fullRescue),
                    detail: suggestions.typicalStopMinute.map { "Most stop by minute \($0)" } ?? "Ride out the timer"
                )
            }
            Text("More to try").typeSection()
            HStack(alignment: .top, spacing: Spacing.sm) {
                ForEach([ChallengeKind.checkIns, .newActivities, .weekend], id: \.self) { kind in
                    mini(ChallengeSpec(kind: kind))
                }
            }
            let finished = Array(store.finishedChallenges.prefix(5))
            if !finished.isEmpty {
                Text("Done before").typeSection()
                VStack(spacing: 0) {
                    ForEach(finished) { challenge in
                        doneBeforeRow(challenge)
                        if challenge != finished.last { Divider() }
                    }
                }
                .padding(.horizontal, Spacing.md)
                .background(QuitSurface())
            }
        }
        .clipped()
    }

    private func triggerChips(_ triggers: [TriggerCount], selected: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(triggers, id: \.name) { trigger in
                    let isOn = trigger.name == selected
                    Button { pickedTrigger = trigger.name } label: {
                        HStack(spacing: Spacing.sm) {
                            Text(trigger.name).font(.quitSubheadBold)
                            if trigger.count > 0 {
                                Text("\(trigger.count)")
                                    .font(.quitCaption)
                                    .monospacedDigit()
                                    .frame(minWidth: 28, minHeight: 28)
                                    .background(isOn ? QuitTheme.onCocoa.opacity(0.2) : QuitTheme.peach, in: Capsule())
                            }
                        }
                        .foregroundColor(isOn ? QuitTheme.onCocoa : QuitTheme.ink)
                        .padding(.leading, Spacing.md)
                        .padding(.trailing, trigger.count > 0 ? Spacing.sm : Spacing.md)
                        .frame(minHeight: 44)
                        .background(isOn ? QuitTheme.cocoa : QuitTheme.paper, in: Capsule())
                        .overlay(Capsule().stroke(isOn ? Color.clear : QuitTheme.line))
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .accessibilityLabel("\(trigger.name), \(ProgressFormat.cravings(trigger.count))")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.vertical, 1)
        }
        .accessibilityIdentifier("challenge-trigger-chips")
    }

    private func hero(_ spec: ChallengeSpec, isTop: Bool) -> some View {
        NavigationLink { ChallengeStartView(spec: spec) } label: {
            VStack(alignment: .leading, spacing: Spacing.smd) {
                HStack(alignment: .top) {
                    ChallengeDisc(symbol: ChallengeCopy.symbol(spec.kind, trigger: spec.trigger), size: 52, fill: QuitTheme.paper)
                    Spacer(minLength: Spacing.sm)
                    if isTop {
                        Text("Your top trigger")
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.ink)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, 3)
                            .background(QuitTheme.paper, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                    }
                }
                Text(spec.title)
                    .font(.quitTitle)
                    .foregroundColor(QuitTheme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Label("\(spec.goal) of \(spec.days) days", systemImage: "calendar")
                        .font(.quitLabel)
                        .foregroundColor(QuitTheme.ink)
                    Spacer(minLength: Spacing.sm)
                    Image(systemName: "arrow.right").font(.quitHeadline).foregroundColor(QuitTheme.cocoa)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuitTheme.peach, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityIdentifier("challenge-pick-trigger")
    }

    private func tile(_ spec: ChallengeSpec, detail: String) -> some View {
        NavigationLink { ChallengeStartView(spec: spec) } label: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ChallengeDisc(symbol: ChallengeCopy.symbol(spec.kind, trigger: nil), size: 40, fill: QuitTheme.peachSoft)
                    .padding(.bottom, Spacing.xs)
                Text(spec.title).font(.quitHeadline).foregroundColor(QuitTheme.ink).fixedSize(horizontal: false, vertical: true)
                Text("\(spec.goal) \(ChallengeCopy.unit(spec.kind, hour: spec.hour, count: spec.goal))")
                    .font(.quitSubheadBold)
                    .foregroundColor(QuitTheme.cocoa)
                Text(detail).font(.quitLabel).foregroundColor(QuitTheme.muted).fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .quietCard()
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .frame(maxWidth: .infinity)
    }

    private func mini(_ spec: ChallengeSpec) -> some View {
        NavigationLink { ChallengeStartView(spec: spec) } label: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ChallengeDisc(symbol: ChallengeCopy.symbol(spec.kind, trigger: nil), size: 34, fill: QuitTheme.peachSoft)
                    .padding(.bottom, 2)
                Text(spec.title).font(.quitSubheadBold).foregroundColor(QuitTheme.ink).fixedSize(horizontal: false, vertical: true)
                Text(ProgressFormat.days(spec.days)).font(.quitLabel).foregroundColor(QuitTheme.muted)
            }
            .multilineTextAlignment(.leading)
            .quietCard(padding: Spacing.smd)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .frame(maxWidth: .infinity)
    }

    private func doneBeforeRow(_ challenge: Challenge) -> some View {
        HStack(spacing: Spacing.smd) {
            VStack(alignment: .leading, spacing: 2) {
                Text(challenge.title).font(.quitSubheadBold).foregroundColor(QuitTheme.ink)
                Text(ProgressFormat.day(challenge.endedAt ?? challenge.createdAt)).font(.quitLabel).foregroundColor(QuitTheme.muted)
            }
            Spacer(minLength: Spacing.sm)
            Text("\(challenge.finalCount ?? 0)/\(challenge.goal)")
                .font(.quitHeadline)
                .monospacedDigit()
                .foregroundColor(challenge.outcome == .completed ? QuitTheme.ink : QuitTheme.muted)
            if challenge.outcome != .completed {
                NavigationLink("Try again") { ChallengeStartView(spec: challenge.spec) }
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.cocoa)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 60)
    }
}

// MARK: - Start

struct ChallengeStartView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.dismiss) private var dismiss
    let spec: ChallengeSpec

    var body: some View {
        let input = store.progressInput
        let preview = ChallengeEngine.make(spec, now: input.now, calendar: input.calendar)
        let progress = ChallengeEngine.progress(preview, input)
        let suggestions = ChallengeEngine.suggestions(input)
        RootScreen {
            ChallengeTitle(challenge: preview)
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                    Text("\(preview.goal)").font(.quitDisplay).monospacedDigit().foregroundColor(QuitTheme.ink)
                    Text(ChallengeCopy.goalCaption(preview)).font(.quitHeadline).foregroundColor(QuitTheme.ink)
                    Spacer(minLength: Spacing.sm)
                    ProgressChip(text: dateRange(preview.startDay, progress.endDay, input.calendar))
                }
                .accessibilityElement(children: .combine)
                ChallengeDayStrip(days: progress.days, calendar: input.calendar)
            }
            .quietCard()
            HStack(alignment: .top, spacing: Spacing.sm) {
                key("Counts", ChallengeCopy.counts(spec.kind))
                if preview.countsDays { key("Skipped", spec.kind == .checkIns ? "Miss one, no penalty" : "No check-in, no penalty") }
                key("Automatic", "Nothing to tick off")
            }
            .fixedSize(horizontal: false, vertical: true)
            whyThisOne(suggestions)
            if let rule = ChallengeEngine.rule(for: spec.trigger, in: store.triggerRules) {
                ChallengePlanCard(rule: rule) { store.selectedTab = .plan }
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Button("Start challenge") {
                    dismiss()
                    store.startChallenge(spec)
                }
                .buttonStyle(PrimaryActionButtonStyle())
                .disabled(store.activeChallenge != nil)
                .accessibilityIdentifier("challenge-start-button")
                Button("Not now") { dismiss() }
                    .buttonStyle(QuietButtonStyle())
                    .fixedSize()
                if store.notificationSettings.eveningCheckInEnabled, let day = ChallengeEngine.reminderDay(preview, input.calendar) {
                    Label("Reminder \(day.formatted(.dateTime.weekday(.abbreviated))) evening", systemImage: "bell")
                        .font(.quitLabel)
                        .foregroundColor(QuitTheme.muted)
                }
            }
            .padding(.top, Spacing.sm)
        }
        .clipped()
        .navigationTitle("Challenge")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
    }

    private func key(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.quitCaption).foregroundColor(QuitTheme.muted)
            Text(value).font(.quitLabel).foregroundColor(QuitTheme.ink).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .quietCard(padding: Spacing.smd)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func whyThisOne(_ suggestions: ChallengeSuggestions) -> some View {
        let lanes: [Lane] = {
            switch spec.kind {
            case .trigger:
                return suggestions.triggers.filter { $0.count > 0 }.prefix(3).map { Lane(label: $0.name, count: $0.count, isTarget: $0.name == spec.trigger) }
            case .riskWindow:
                return suggestions.hours.map { Lane(label: ChallengeCopy.window(Int($0.name) ?? 0), count: $0.count, isTarget: Int($0.name) == spec.hour) }
            default:
                return []
            }
        }()
        if !lanes.isEmpty {
            let scale = max(lanes.map(\.count).max() ?? 1, 1)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Why this one").typeSection()
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("Your last \(ProgressFormat.cravings(suggestions.cravingsConsidered))").font(.quitLabel).foregroundColor(QuitTheme.muted)
                    ForEach(lanes, id: \.label) { lane in
                        HStack(spacing: 10) {
                            Text(lane.label)
                                .font(.quitCaption)
                                .foregroundColor(lane.isTarget ? QuitTheme.ink : QuitTheme.muted)
                                .frame(width: 92, alignment: .leading)
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(QuitTheme.ink.opacity(0.06))
                                    Capsule()
                                        .fill(lane.isTarget ? QuitTheme.cocoa : QuitTheme.sage)
                                        .frame(width: max(14, proxy.size.width * CGFloat(lane.count) / CGFloat(scale)))
                                }
                            }
                            .frame(height: 14)
                            Text("\(lane.count)").font(.quitHeadline).monospacedDigit().foregroundColor(QuitTheme.ink).frame(width: 32, alignment: .trailing)
                        }
                        .frame(minHeight: 28)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(lane.label): \(ProgressFormat.cravings(lane.count))")
                    }
                }
                .quietCard()
            }
        }
    }

    private struct Lane: Hashable {
        let label: String
        let count: Int
        let isTarget: Bool
    }

    private func dateRange(_ start: Date, _ end: Date, _ calendar: Calendar) -> String {
        let sameMonth = calendar.isDate(start, equalTo: end, toGranularity: .month)
        return "\(ProgressFormat.day(start)) – \(sameMonth ? end.formatted(.dateTime.day()) : ProgressFormat.day(end))"
    }
}

// MARK: - Active

struct ChallengeActiveView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isConfirmingLeave = false
    let challenge: Challenge

    var body: some View {
        let input = store.progressInput
        let progress = store.challengeProgress(challenge)
        let left = max(0, challenge.goal - progress.count)
        let needsCheckIn = challenge.countsDays && progress.dayNumber > 0
            && ProgressEngine.answeredCheckInsByDay(input)[input.calendar.startOfDay(for: input.now)] == nil
        RootScreen {
            ChallengeTitle(challenge: challenge)
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(progress.dayNumber == 0
                             ? "Starts \(challenge.startDay.formatted(.dateTime.weekday(.wide)))"
                             : "Day \(progress.dayNumber) of \(challenge.days)")
                            .font(.quitLabel)
                            .foregroundColor(QuitTheme.muted)
                        Text(ChallengeCopy.score(challenge, count: progress.count)).typeDisplay()
                        Text(left == 1 ? "One more and it's done." : "\(left) more to go.")
                            .typeBody()
                    }
                    Spacer(minLength: 0)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Image("TeoWalking").resizable().scaledToFit().frame(width: 104).accessibilityHidden(true)
                    }
                }
                HStack(spacing: Spacing.xs) {
                    ForEach(0..<challenge.goal, id: \.self) { index in
                        Capsule().fill(index < progress.count ? QuitTheme.sage : QuitTheme.sage.opacity(0.32))
                    }
                }
                .frame(height: 14)
                .accessibilityHidden(true)
            }
            .quietCard()
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    Text("Your days").font(.quitHeadline).foregroundColor(QuitTheme.ink)
                    Spacer(minLength: Spacing.sm)
                    Text("Ends \(progress.endDay.formatted(.dateTime.weekday(.abbreviated)))").font(.quitLabel).foregroundColor(QuitTheme.muted)
                }
                ChallengeDayStrip(days: progress.days, calendar: input.calendar)
                HStack(spacing: Spacing.md) {
                    legend(AnyView(Circle().fill(QuitTheme.sage)), challenge.countsDays && challenge.kind != .checkIns ? "Smoke-free" : "Counted")
                    legend(AnyView(Circle().stroke(QuitTheme.ink.opacity(0.22))), "Not counted")
                    legend(AnyView(Circle().stroke(QuitTheme.cocoa, lineWidth: 2)), "Today")
                }
                .accessibilityHidden(true)
            }
            .quietCard()
            HStack(alignment: .top, spacing: Spacing.smd) {
                ChallengeStatTile(value: "\(progress.handled)", label: ChallengeCopy.handledLabel(challenge), fill: QuitTheme.peach)
                ChallengeStatTile(value: "\(progress.daysLeft)", label: progress.daysLeft == 1 ? "Day left" : "Days left", fill: nil)
            }
            if let rule = ChallengeEngine.rule(for: challenge.trigger, in: store.triggerRules) {
                ChallengePlanCard(rule: rule, onChange: nil)
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                if needsCheckIn {
                    Button("Check in now") { store.selectedTab = .checkIn }
                        .buttonStyle(PrimaryActionButtonStyle())
                        .accessibilityIdentifier("challenge-check-in-button")
                }
                Button("Leave") { isConfirmingLeave = true }
                    .buttonStyle(QuietButtonStyle())
                    .fixedSize()
                    .accessibilityIdentifier("challenge-leave-button")
                    .confirmationDialog("Leave this challenge?", isPresented: $isConfirmingLeave, titleVisibility: .visible) {
                        Button("Leave challenge", role: .destructive) { store.leaveChallenge() }
                        Button("Keep going", role: .cancel) {}
                    } message: {
                        Text("It ends as \"not this time.\" Your runs and milestones don't change.")
                    }
            }
            .padding(.top, Spacing.sm)
        }
        .clipped()
    }

    private func legend(_ mark: AnyView, _ text: String) -> some View {
        HStack(spacing: 6) {
            mark.frame(width: 12, height: 12)
            Text(text).font(.quitCaption).foregroundColor(QuitTheme.muted)
        }
    }
}

// MARK: - Done and not this time

struct ChallengeResultView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.dismiss) private var dismiss
    let challenge: Challenge

    var body: some View {
        let count = challenge.finalCount ?? 0
        let isComplete = challenge.outcome == .completed
        let progress = store.challengeProgress(challenge)
        let rule = ChallengeEngine.rule(for: challenge.trigger, in: store.triggerRules)
        RootScreen {
            VStack(spacing: Spacing.sm) {
                Image(isComplete ? "TeoPlayful" : "TeoLaying")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 200, maxHeight: 150)
                    .accessibilityHidden(true)
                Text(isComplete ? "Challenge complete" : "Challenge ended")
                    .font(.quitLabel)
                    .foregroundColor(QuitTheme.muted)
                    .padding(.top, Spacing.sm)
                Text(isComplete ? ChallengeCopy.doneLine(challenge, count: count) : "\(count) of \(challenge.goal). Not this time.")
                    .typeDisplay()
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Spacing.sm) {
                    ForEach(0..<challenge.goal, id: \.self) { index in
                        ZStack {
                            if index < count {
                                Circle().fill(QuitTheme.sage)
                                Image(systemName: "checkmark").font(.quitCaption).foregroundColor(QuitTheme.onSage)
                            } else {
                                Circle().strokeBorder(QuitTheme.ink.opacity(0.22), lineWidth: 2)
                            }
                        }
                        .frame(width: 28, height: 28)
                    }
                }
                .padding(.top, Spacing.sm)
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            HStack(alignment: .top, spacing: Spacing.smd) {
                ChallengeStatTile(value: "\(progress.handled)", label: ChallengeCopy.handledLabel(challenge), fill: QuitTheme.sage.opacity(0.45))
                if isComplete, let rule {
                    ChallengeStatTile(value: rule.trigger, label: "Your plan held up", fill: nil, smallValue: true)
                } else if !isComplete, let hard = progress.hardTrigger {
                    ChallengeStatTile(value: hard.name, label: hardLabel(hard.count, of: progress.hardDays), fill: QuitTheme.peach, smallValue: true)
                }
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                if isComplete {
                    Button("Pick the next one") { store.markChallengeResultsSeen() }
                        .buttonStyle(PrimaryActionButtonStyle())
                        .accessibilityIdentifier("challenge-pick-next-button")
                    Button("Done for now") {
                        dismiss()
                        store.markChallengeResultsSeen()
                    }
                    .buttonStyle(QuietButtonStyle())
                    .fixedSize()
                } else {
                    NavigationLink("Try it again") { ChallengeStartView(spec: challenge.spec) }
                        .buttonStyle(PrimaryActionButtonStyle())
                        .accessibilityIdentifier("challenge-try-again-button")
                    Button("Pick a different one") { store.markChallengeResultsSeen() }
                        .buttonStyle(QuietButtonStyle())
                        .fixedSize()
                    Text("Your runs and milestones don't change.")
                        .font(.quitLabel)
                        .foregroundColor(QuitTheme.muted)
                }
            }
            .padding(.top, Spacing.sm)
        }
        .clipped()
        .onAppear { if isComplete { Haptics.success() } }
    }

    private func hardLabel(_ count: Int, of total: Int) -> String {
        if total == 1 { return "On the hard day" }
        if count == total { return total == 2 ? "On both hard days" : "On all \(total) hard days" }
        return "On \(count) of \(total) hard days"
    }
}

// MARK: - Shared pieces

private struct ChallengeDisc: View {
    let symbol: String
    let size: CGFloat
    let fill: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundColor(QuitTheme.cocoa)
            .frame(width: size, height: size)
            .background(fill, in: Circle())
            .accessibilityHidden(true)
    }
}

private struct ChallengeTitle: View {
    let challenge: Challenge

    var body: some View {
        HStack(spacing: 14) {
            ChallengeDisc(symbol: ChallengeCopy.symbol(challenge.kind, trigger: challenge.trigger), size: 60, fill: QuitTheme.peach)
            Text(challenge.title)
                .font(.quitTitle)
                .foregroundColor(QuitTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

private struct ChallengeDayStrip: View {
    let days: [ChallengeDay]
    let calendar: Calendar

    var body: some View {
        HStack(spacing: 6) {
            ForEach(days) { day in
                VStack(spacing: 6) {
                    Text(day.date.formatted(.dateTime.weekday(.short)))
                        .font(.quitCaption)
                        .foregroundColor(day.state == .today ? QuitTheme.ink : QuitTheme.muted)
                    cell(day)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())), \(label(day.state))")
            }
        }
    }

    @ViewBuilder
    private func cell(_ day: ChallengeDay) -> some View {
        let number = Text(day.date.formatted(.dateTime.day())).font(.quitCaption).monospacedDigit()
        ZStack {
            switch day.state {
            case .counted:
                Circle().fill(QuitTheme.sage)
                Image(systemName: "checkmark").font(.quitCaption).foregroundColor(QuitTheme.onSage)
            case .notCounted:
                Circle().strokeBorder(QuitTheme.ink.opacity(0.22), lineWidth: 1.5)
                number.foregroundColor(QuitTheme.muted)
            case .today:
                Circle().strokeBorder(QuitTheme.cocoa, lineWidth: 2)
                number.foregroundColor(QuitTheme.ink)
            case .upcoming:
                Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).foregroundColor(QuitTheme.ink.opacity(0.3))
                number.foregroundColor(QuitTheme.muted)
            }
        }
        .frame(width: 36, height: 36)
    }

    private func label(_ state: ChallengeDayState) -> String {
        switch state {
        case .counted: return "counted"
        case .notCounted: return "not counted"
        case .today: return "today"
        case .upcoming: return "coming up"
        }
    }
}

private struct ChallengeStatTile: View {
    let value: String
    let label: String
    let fill: Color?
    var smallValue = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(smallValue ? .quitSection : .quitDisplay)
                .monospacedDigit()
                .foregroundColor(QuitTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(label).font(.quitLabel).foregroundColor(QuitTheme.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background {
            if let fill {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(fill)
            } else {
                QuitSurface()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ChallengePlanCard: View {
    let rule: TriggerRule
    let onChange: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ChallengeDisc(symbol: "arrow.turn.up.right", size: 44, fill: QuitTheme.sage.opacity(0.45))
            VStack(alignment: .leading, spacing: 2) {
                Text("Your plan for \(rule.trigger.lowercased())").font(.quitLabel).foregroundColor(QuitTheme.muted)
                Text(rule.action).font(.quitSubheadBold).foregroundColor(QuitTheme.ink).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Spacing.sm)
            if let onChange {
                Button("Change", action: onChange)
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(minHeight: 44)
            }
        }
        .quietCard()
    }
}
