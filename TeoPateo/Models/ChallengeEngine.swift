import Foundation

// MARK: - Model

enum ChallengeKind: String, Codable, CaseIterable {
    case trigger, riskWindow, fullRescue, checkIns, newActivities, weekend
}

enum ChallengeOutcome: String, Codable {
    case completed, notThisTime
}

/// What to try: a kind plus its target. Length and goal come from the kind.
struct ChallengeSpec: Hashable {
    let kind: ChallengeKind
    var trigger: String?
    var hour: Int?

    var days: Int {
        switch kind {
        case .riskWindow: return 4
        case .weekend: return 2
        case .trigger, .fullRescue, .checkIns, .newActivities: return 7
        }
    }

    var goal: Int {
        switch kind {
        case .trigger: return 5
        case .checkIns: return 6
        case .weekend: return 2
        case .riskWindow, .fullRescue, .newActivities: return 3
        }
    }

    var title: String { ChallengeCopy.title(kind, trigger: trigger, hour: hour, goal: goal) }
}

/// One challenge the user opted into. Days and goal are saved so later tuning never changes an old one.
struct Challenge: Identifiable, Codable, Equatable {
    let id: UUID
    let kind: ChallengeKind
    let trigger: String?
    let hour: Int?
    let startDay: Date
    let days: Int
    let goal: Int
    var outcome: ChallengeOutcome?
    var endedAt: Date?
    var finalCount: Int?
    var resultSeen: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        kind: ChallengeKind,
        trigger: String? = nil,
        hour: Int? = nil,
        startDay: Date,
        days: Int,
        goal: Int,
        outcome: ChallengeOutcome? = nil,
        endedAt: Date? = nil,
        finalCount: Int? = nil,
        resultSeen: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.trigger = trigger
        self.hour = hour
        self.startDay = startDay
        self.days = days
        self.goal = goal
        self.outcome = outcome
        self.endedAt = endedAt
        self.finalCount = finalCount
        self.resultSeen = resultSeen
        self.createdAt = createdAt
    }

    var spec: ChallengeSpec { ChallengeSpec(kind: kind, trigger: trigger, hour: hour) }
    var isActive: Bool { outcome == nil }
    var title: String { ChallengeCopy.title(kind, trigger: trigger, hour: hour, goal: goal) }
    /// Counts days (a smoke-free or checked-in day) rather than events (a rescue, a new activity).
    var countsDays: Bool { ChallengeEngine.countsDays(kind) }
}

enum ChallengeDayState: Equatable {
    case counted, notCounted, today, upcoming
}

struct ChallengeDay: Identifiable, Equatable {
    let date: Date
    let state: ChallengeDayState
    var id: Date { date }
}

struct ChallengeProgress: Equatable {
    let count: Int
    let days: [ChallengeDay]
    /// Handled cravings in scope: with the trigger, in the hour, or all of them.
    let handled: Int
    /// 1-based day of the challenge today; 0 before it starts.
    let dayNumber: Int
    /// Days from today to the last day, today included.
    let daysLeft: Int
    let endDay: Date
    /// Decided from the logs; nil while it can still go either way.
    let outcome: ChallengeOutcome?
    /// The trigger that came up most on smoking days, and on how many of them.
    let hardTrigger: TriggerCount?
    let hardDays: Int
}

struct TriggerCount: Hashable {
    let name: String
    let count: Int
}

struct ChallengeSuggestions: Equatable {
    /// Triggers in the last cravings, most common first. Plan triggers with 0 when nothing is logged yet.
    let triggers: [TriggerCount]
    let cravingsConsidered: Int
    /// Start hours with the most cravings, most first.
    let hours: [TriggerCount]
    let peakHour: Int?
    /// The minute most early-stopped rescues end by.
    let typicalStopMinute: Int?
}

// MARK: - Engine

/// Pure challenge calculations from saved logs. Counted automatically; nothing to tick off.
enum ChallengeEngine {
    static let recentCravingLimit = 50

    static func countsDays(_ kind: ChallengeKind) -> Bool {
        switch kind {
        case .trigger, .riskWindow, .weekend, .checkIns: return true
        case .fullRescue, .newActivities: return false
        }
    }

    /// Today, except the weekend challenge, which starts on the next Saturday (today if it's Saturday).
    static func startDay(for kind: ChallengeKind, now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        guard kind == .weekend else { return today }
        let weekday = calendar.component(.weekday, from: today) // 1 is Sunday, 7 is Saturday.
        return calendar.date(byAdding: .day, value: (7 - weekday) % 7, to: today) ?? today
    }

    static func make(_ spec: ChallengeSpec, now: Date, calendar: Calendar) -> Challenge {
        Challenge(
            kind: spec.kind,
            trigger: spec.trigger,
            hour: spec.hour,
            startDay: startDay(for: spec.kind, now: now, calendar: calendar),
            days: spec.days,
            goal: spec.goal,
            createdAt: now
        )
    }

    static func dates(_ challenge: Challenge, _ calendar: Calendar) -> [Date] {
        (0..<max(challenge.days, 1)).compactMap { calendar.date(byAdding: .day, value: $0, to: challenge.startDay) }
    }

    static func progress(_ challenge: Challenge, _ input: ProgressInput) -> ChallengeProgress {
        let cal = input.calendar
        let today = cal.startOfDay(for: input.now)
        let dates = dates(challenge, cal)
        let dateSet = Set(dates)
        let lastDay = dates.last ?? challenge.startDay
        let end = cal.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        let cravings = input.cravingEvents
            .filter { $0.startedAt >= challenge.startDay && $0.startedAt < end && $0.outcome != .dismissedWithoutOutcome }
            .sorted { $0.startedAt < $1.startedAt }
        let smoking = ProgressEngine.smokingDays(input)

        let counted: Set<Date>
        let count: Int
        switch challenge.kind {
        case .trigger, .riskWindow, .weekend:
            counted = Set(ProgressEngine.smokeFreeDays(input).filter { dateSet.contains($0) && !smoking.contains($0) })
            count = counted.count
        case .checkIns:
            counted = Set(ProgressEngine.answeredCheckInsByDay(input).keys.filter { dateSet.contains($0) })
            count = counted.count
        case .fullRescue:
            let full = cravings.filter { $0.completedWithoutSmoking && $0.durationSeconds >= CravingCountdownClock.totalSeconds }
            counted = Set(full.map { cal.startOfDay(for: $0.startedAt) })
            count = full.count
        case .newActivities:
            var used = Set(input.cravingEvents.filter { $0.startedAt < challenge.startDay }.compactMap(\.helpedActivityID))
            let firsts = cravings.filter { event in
                guard event.completedWithoutSmoking, let id = event.helpedActivityID else { return false }
                return used.insert(id).inserted
            }
            counted = Set(firsts.map { cal.startOfDay(for: $0.startedAt) })
            count = firsts.count
        }

        let days = dates.map { date -> ChallengeDay in
            if counted.contains(date) { return ChallengeDay(date: date, state: .counted) }
            if date == today { return ChallengeDay(date: date, state: .today) }
            return ChallengeDay(date: date, state: date < today ? .notCounted : .upcoming)
        }

        var outcome: ChallengeOutcome?
        if count >= challenge.goal {
            outcome = .completed
        } else if today >= end {
            outcome = .notThisTime
        } else if challenge.countsDays {
            // A smoking day can't count anymore, except toward check-ins.
            let open = dates.filter { $0 >= today && !counted.contains($0) && (challenge.kind == .checkIns || !smoking.contains($0)) }.count
            if count + open < challenge.goal { outcome = .notThisTime }
        }

        let handled = cravings.filter { event in
            guard event.completedWithoutSmoking else { return false }
            switch challenge.kind {
            case .trigger: return matches(event.selectedTriggers, challenge.trigger)
            case .riskWindow: return cal.component(.hour, from: event.startedAt) == challenge.hour
            default: return true
            }
        }.count

        let hardDays = smoking.filter { dateSet.contains($0) && $0 <= today }
        var hardCounts: [String: Int] = [:]
        for day in hardDays {
            let triggers = cravings.filter { cal.startOfDay(for: $0.startedAt) == day }.flatMap(\.selectedTriggers)
                + input.slipEvents.filter { cal.startOfDay(for: $0.occurredAt) == day }.flatMap(\.selectedTriggers)
            for name in Set(triggers) { hardCounts[name, default: 0] += 1 }
        }

        return ChallengeProgress(
            count: count,
            days: days,
            handled: handled,
            dayNumber: dates.firstIndex(of: today).map { $0 + 1 } ?? (today < challenge.startDay ? 0 : challenge.days),
            daysLeft: dates.filter { $0 >= today }.count,
            endDay: lastDay,
            outcome: outcome,
            hardTrigger: ranked(hardCounts).first,
            hardDays: hardDays.count
        )
    }

    static func suggestions(_ input: ProgressInput) -> ChallengeSuggestions {
        let cal = input.calendar
        let recent = input.cravingEvents.sorted { $0.startedAt > $1.startedAt }.prefix(recentCravingLimit)
        var triggerCounts: [String: Int] = [:]
        var hourCounts: [String: Int] = [:]
        for event in recent {
            for name in Set(event.selectedTriggers) { triggerCounts[name, default: 0] += 1 }
            hourCounts[String(cal.component(.hour, from: event.startedAt)), default: 0] += 1
        }
        var triggers = ranked(triggerCounts)
        if triggers.isEmpty {
            triggers = input.planTriggers.reduce(into: [TriggerCount]()) { list, name in
                if !list.contains(where: { $0.name.lowercased() == name.lowercased() }) { list.append(TriggerCount(name: name, count: 0)) }
            }
        }
        let hours = ranked(hourCounts)
        let stops = recent
            .filter { $0.outcome != .dismissedWithoutOutcome && $0.durationSeconds > 0 && $0.durationSeconds < CravingCountdownClock.totalSeconds }
            .map(\.durationSeconds)
            .sorted()
        let median = stops.count >= 3 ? stops[stops.count / 2] : nil
        return ChallengeSuggestions(
            triggers: Array(triggers.prefix(6)),
            cravingsConsidered: recent.count,
            hours: Array(hours.prefix(3)),
            peakHour: hours.first.flatMap { $0.count >= 2 ? Int($0.name) : nil },
            typicalStopMinute: median.map { min(9, max(1, Int((Double($0) / 60).rounded(.up)))) }
        )
    }

    /// Evening before the last day, for the one reminder. Nil for a one-day challenge.
    static func reminderDay(_ challenge: Challenge, _ calendar: Calendar) -> Date? {
        guard challenge.days > 1 else { return nil }
        return calendar.date(byAdding: .day, value: challenge.days - 2, to: challenge.startDay)
    }

    /// The enabled plan rule for a trigger, matched loosely like the risk-window reminders.
    static func rule(for trigger: String?, in rules: [TriggerRule]) -> TriggerRule? {
        guard let trigger = trigger?.lowercased(), !trigger.isEmpty else { return nil }
        return rules.first { rule in
            let name = rule.trigger.lowercased()
            return rule.isEnabled && (name.contains(trigger) || trigger.contains(name))
        }
    }

    static func matches(_ triggers: [String], _ trigger: String?) -> Bool {
        guard let trigger = trigger?.lowercased() else { return false }
        return triggers.contains { $0.lowercased() == trigger }
    }

    private static func ranked(_ counts: [String: Int]) -> [TriggerCount] {
        counts.map { TriggerCount(name: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }
}

// MARK: - Copy

enum ChallengeCopy {
    static func title(_ kind: ChallengeKind, trigger: String?, hour: Int?, goal: Int) -> String {
        switch kind {
        case .trigger: return "\(trigger ?? "Your trigger") without a cigarette"
        case .riskWindow: return "Get through \(window(hour ?? 21))"
        case .fullRescue: return "Stay the full 10 minutes"
        case .checkIns: return "Evening check-ins"
        case .newActivities: return "\(goal) new activities"
        case .weekend: return "Smoke-free weekend"
        }
    }

    /// "9–10 PM", "11 AM–12 PM", joined with no-break characters so it never wraps mid-range.
    static func window(_ hour: Int) -> String {
        let start = (hour % 24 + 24) % 24
        let end = (start + 1) % 24
        func clock(_ h: Int) -> Int { h % 12 == 0 ? 12 : h % 12 }
        func period(_ h: Int) -> String { h < 12 ? "AM" : "PM" }
        let dash = "\u{2060}–\u{2060}"
        return period(start) == period(end)
            ? "\(clock(start))\(dash)\(clock(end))\u{00A0}\(period(end))"
            : "\(clock(start))\u{00A0}\(period(start))\(dash)\(clock(end))\u{00A0}\(period(end))"
    }

    /// What one counted unit is called: "days", "evenings", "rescues", "activities".
    static func unit(_ kind: ChallengeKind, hour: Int?, count: Int) -> String {
        let one = count == 1
        switch kind {
        case .trigger, .weekend, .checkIns: return one ? "day" : "days"
        case .riskWindow: return (hour ?? 0) >= 17 ? (one ? "evening" : "evenings") : (one ? "day" : "days")
        case .fullRescue: return one ? "rescue" : "rescues"
        case .newActivities: return one ? "activity" : "activities"
        }
    }

    /// The caption under the big goal number: "of 7 days", "rescues in 7 days".
    static func goalCaption(_ challenge: Challenge) -> String {
        challenge.countsDays
            ? "of \(challenge.days) \(unit(challenge.kind, hour: challenge.hour, count: challenge.days))"
            : "\(unit(challenge.kind, hour: challenge.hour, count: challenge.goal)) in \(challenge.days) days"
    }

    /// "4 of 5 days", "2 of 3 rescues".
    static func score(_ challenge: Challenge, count: Int) -> String {
        "\(count) of \(challenge.goal) \(unit(challenge.kind, hour: challenge.hour, count: challenge.goal))"
    }

    static func counts(_ kind: ChallengeKind) -> String {
        switch kind {
        case .trigger, .riskWindow, .weekend: return "Smoke-free check-in"
        case .checkIns: return "Any check-in"
        case .fullRescue: return "A rescue to 10:00"
        case .newActivities: return "An activity you haven't used"
        }
    }

    static func doneLine(_ challenge: Challenge, count: Int) -> String {
        switch challenge.kind {
        case .trigger, .riskWindow, .weekend: return "\(count) of \(challenge.days) days smoke-free."
        case .checkIns: return "\(count) check-ins in \(challenge.days) days."
        case .fullRescue: return "\(count) cravings, all ten minutes."
        case .newActivities: return "\(count) new ways through a craving."
        }
    }

    static func handledLabel(_ challenge: Challenge) -> String {
        switch challenge.kind {
        case .trigger: return "\(challenge.trigger ?? "Trigger") cravings handled"
        case .riskWindow: return "Cravings handled in that hour"
        default: return "Cravings handled"
        }
    }

    static func symbol(_ kind: ChallengeKind, trigger: String?) -> String {
        switch kind {
        case .trigger:
            let name = trigger?.lowercased() ?? ""
            if name.contains("coffee") || name.contains("tea") { return "cup.and.saucer" }
            if name.contains("stress") || name.contains("work") { return "bolt" }
            if ["meal", "food", "eat", "dinner", "lunch", "breakfast"].contains(where: name.contains) { return "fork.knife" }
            if name.contains("bed") || name.contains("night") { return "moon" }
            if name.contains("drink") || name.contains("alcohol") || name.contains("bar") { return "wineglass" }
            if name.contains("car") || name.contains("driv") { return "car" }
            return "scope"
        case .riskWindow: return "clock"
        case .fullRescue: return "timer"
        case .checkIns: return "checkmark.circle"
        case .newActivities: return "sparkles"
        case .weekend: return "sun.max"
        }
    }
}
