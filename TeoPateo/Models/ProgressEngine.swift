import Foundation

// MARK: - Milestones

enum MilestoneCategory: String, CaseIterable, Identifiable {
    case smokeFreeDays, cravings, money, practice, triggers

    var id: String { rawValue }

    var title: String {
        switch self {
        case .smokeFreeDays: return "Smoke-free days"
        case .cravings: return "Cravings handled"
        case .money: return "Money saved"
        case .practice: return "Practice and recovery"
        case .triggers: return "Triggers"
        }
    }
}

struct MilestoneDefinition: Identifiable, Equatable {
    let id: String
    let category: MilestoneCategory
    let threshold: Double
    /// Short name of the milestone itself: "21 days", "$50", "Quit plan made".
    let label: String
    /// Headline when it is earned: "Three weeks smoke-free."
    let title: String
    /// Costume name; nil while the art for this badge isn't drawn yet.
    let badgeName: String?
    let badgeAsset: String

    var displayName: String { badgeName ?? label }
}

/// A milestone saved with the day it was earned. Deleting logs never removes one.
struct EarnedMilestone: Identifiable, Codable, Equatable {
    let id: String
    let earnedAt: Date
    let createdAt: Date

    init(id: String, earnedAt: Date, createdAt: Date = Date()) {
        self.id = id
        self.earnedAt = earnedAt
        self.createdAt = createdAt
    }
}

struct MilestoneStatus: Identifiable, Equatable {
    let definition: MilestoneDefinition
    let earnedAt: Date?
    let value: Double

    var id: String { definition.id }
    var isEarned: Bool { earnedAt != nil }
    var remaining: Double { max(0, definition.threshold - value) }
    var fraction: Double { min(1, max(0, value / max(definition.threshold, 1))) }
}

enum MilestoneCatalog {
    static let baseBadgeAsset = "BadgeTeo"
    /// Triggers that have a costume. Only the user's own plan triggers are shown.
    static let triggerBadges: [(trigger: String, name: String?, asset: String)] = [
        ("Before bed", "Nightcap", "BadgeNightcap"),
        ("After meals", "Chef", "BadgeChef")
    ]

    static func definitions(planTriggers: [String] = []) -> [MilestoneDefinition] {
        var all: [MilestoneDefinition] = [
            day(1, "1 day", "Your first smoke-free day.", "Teo", "BadgeTeo"),
            day(3, "3 days", "Three smoke-free days.", "Bandana", "BadgeBandana"),
            day(7, "7 days", "One week smoke-free.", "Cap", "BadgeCap"),
            day(14, "14 days", "Two weeks smoke-free.", "Backpack", "BadgeBackpack"),
            day(21, "21 days", "Three weeks smoke-free.", "Hiking boots", "BadgeHikingBoots"),
            day(30, "30 days", "30 smoke-free days.", "Explorer hat", "BadgeExplorerHat"),
            day(60, "60 days", "60 smoke-free days.", "Beanie", "BadgeBeanie"),
            day(90, "90 days", "90 smoke-free days.", "Tent", "BadgeTent"),
            day(365, "1 year", "A year smoke-free.", "Summit flag", "BadgeSummitFlag"),
            craving(1, "1 craving", "Your first craving handled.", "Surf gear", "BadgeSurfGear"),
            craving(10, "10 cravings", "10 cravings handled.", nil, baseBadgeAsset),
            craving(25, "25 cravings", "25 cravings handled.", nil, baseBadgeAsset),
            craving(50, "50 cravings", "50 cravings handled.", nil, baseBadgeAsset),
            craving(100, "100 cravings", "100 cravings handled.", "Lifeguard", "BadgeLifeguard"),
            money(50, "Bow tie", "BadgeBowTie"),
            money(250, "Tuxedo", "BadgeTuxedo"),
            money(500, "Shades", "BadgeTuxedoShades"),
            practice("plan", 1, "Quit plan made", "Your quit plan is made.", "Straw hat", "BadgeStrawHat"),
            practice("reason", 1, "First reason", "Your first reason, in your words.", nil, baseBadgeAsset),
            practice("checkIns", 7, "7 check-ins", "7 check-ins.", nil, baseBadgeAsset),
            practice("backAfterSlip", 1, "Back after a slip", "Back after a slip.", "Raincoat", "BadgeRaincoat"),
            practice("rescueTimers", 10, "10 rescue timers", "10 rescue timers.", nil, baseBadgeAsset),
            practice("activities", 5, "5 activities", "5 activities tried.", "Gardener", "BadgeGardener")
        ]
        let planTriggerSet = Set(planTriggers.map { $0.lowercased() })
        for badge in triggerBadges where planTriggerSet.contains(badge.trigger.lowercased()) {
            all.append(MilestoneDefinition(
                id: "trigger.\(badge.trigger)",
                category: .triggers,
                threshold: 5,
                label: badge.trigger,
                title: "\(badge.trigger), handled 5 times.",
                badgeName: badge.name,
                badgeAsset: badge.asset
            ))
        }
        return all
    }

    static func definition(id: String) -> MilestoneDefinition? {
        definitions(planTriggers: triggerBadges.map(\.trigger)).first { $0.id == id }
    }

    private static func day(_ n: Int, _ label: String, _ title: String, _ badge: String?, _ asset: String) -> MilestoneDefinition {
        MilestoneDefinition(id: "days.\(n)", category: .smokeFreeDays, threshold: Double(n), label: label, title: title, badgeName: badge, badgeAsset: asset)
    }

    private static func craving(_ n: Int, _ label: String, _ title: String, _ badge: String?, _ asset: String) -> MilestoneDefinition {
        MilestoneDefinition(id: "cravings.\(n)", category: .cravings, threshold: Double(n), label: label, title: title, badgeName: badge, badgeAsset: asset)
    }

    private static func money(_ amount: Int, _ badge: String, _ asset: String) -> MilestoneDefinition {
        MilestoneDefinition(id: "money.\(amount)", category: .money, threshold: Double(amount), label: "$\(amount)", title: "$\(amount) saved.", badgeName: badge, badgeAsset: asset)
    }

    private static func practice(_ key: String, _ n: Int, _ label: String, _ title: String, _ badge: String?, _ asset: String) -> MilestoneDefinition {
        MilestoneDefinition(id: "practice.\(key)", category: .practice, threshold: Double(n), label: label, title: title, badgeName: badge, badgeAsset: asset)
    }
}

// MARK: - Inputs and results

struct ProgressInput {
    var quitPlan: QuitPlan
    var dailyCheckIns: [DailyCheckIn]
    var cravingEvents: [CravingEvent]
    var slipEvents: [SlipEvent]
    /// Creation dates of reasons the user wrote (seeded examples excluded).
    var ownReasonDates: [Date]
    var isOnboardingCompleted: Bool
    var planTriggers: [String]
    var todayTaperTarget: Double?
    var now: Date
    var calendar: Calendar

    /// The same input with every log after `date`'s day removed.
    func asOf(_ date: Date) -> ProgressInput {
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date
        var copy = self
        copy.dailyCheckIns = dailyCheckIns.filter { $0.date < end }
        copy.cravingEvents = cravingEvents.filter { $0.startedAt < end }
        copy.slipEvents = slipEvents.filter { $0.occurredAt < end }
        copy.ownReasonDates = ownReasonDates.filter { $0 < end }
        copy.now = min(now, end.addingTimeInterval(-1))
        return copy
    }
}

struct SmokeFreeRun: Identifiable, Equatable {
    let start: Date
    let end: Date
    let days: Int
    let isCurrent: Bool

    var id: Date { start }
}

enum RunHeroState: Equatable {
    case notStarted
    case running(days: Int, previousBest: Int, isFirstRun: Bool)
    case restartingToday(lastRunDays: Int, slipDay: Date)
    case restartsTomorrow(lastRunDays: Int, slipDay: Date)
    case onPlan(days: Int, todayTarget: Double?, quitDate: Date)
}

struct RescueRun: Equatable {
    let current: Int
    let previousBest: Int
    /// The last 15 cravings with an outcome, oldest first; true means handled.
    let recentOutcomes: [Bool]
    let lastHandledAt: Date?

    var isNewBest: Bool { previousBest > 0 && current > previousBest }
}

enum RecordKind: String, Equatable {
    case cravingsInARow, smokeFreeRun, calmStretch, calmestWeek, bestWeekSaved

    var title: String {
        switch self {
        case .cravingsInARow: return "Cravings in a row"
        case .smokeFreeRun: return "Smoke-free run"
        case .calmStretch: return "Calm stretch"
        case .calmestWeek: return "Calmest week"
        case .bestWeekSaved: return "Best week saved"
        }
    }
}

struct BrokenRecord: Identifiable, Equatable {
    let kind: RecordKind
    let date: Date
    let from: Double
    let to: Double

    var id: String { "\(kind.rawValue)-\(date.timeIntervalSince1970)" }
}

struct CalmStretch: Equatable {
    let hours: Double
    let start: Date
    let end: Date
}

struct WeekRecord: Equatable {
    let weekStart: Date
    let value: Double
}

struct ProgressRecords: Equatable {
    let rescue: RescueRun
    let runNow: Int
    let runPreviousBest: Int
    let calmStretch: CalmStretch?
    let calmestWeek: WeekRecord?
    let bestWeekSaved: WeekRecord?
    let recentlyBroken: [BrokenRecord]
}

struct WeekTotals: Equatable {
    let handled: Int
    let logged: Int
    let smokeFreeDays: Int
    let saved: Double
}

struct WeekComparison: Equatable {
    let last: WeekTotals
    let previous: WeekTotals
}

struct MilestoneGains: Equatable {
    let cigarettesAvoided: Int
    let cravingsHandled: Int
    let moneySaved: Double
    let mostHelpfulActivityID: UUID?
}

// MARK: - Engine

/// Pure progress calculations from saved logs. No storage, no UI.
enum ProgressEngine {
    // MARK: Days

    static func answeredCheckInsByDay(_ input: ProgressInput) -> [Date: DailyCheckIn] {
        let cal = input.calendar
        var byDay: [Date: DailyCheckIn] = [:]
        for checkIn in input.dailyCheckIns where checkIn.smokedToday != nil {
            let day = cal.startOfDay(for: checkIn.date)
            if let existing = byDay[day],
               existing.updatedAt > checkIn.updatedAt ||
                (existing.updatedAt == checkIn.updatedAt && existing.createdAt >= checkIn.createdAt) {
                continue
            }
            byDay[day] = checkIn
        }
        return byDay
    }

    static func smokeFreeDays(_ input: ProgressInput) -> [Date] {
        answeredCheckInsByDay(input).filter { $0.value.smokedToday == false }.keys.sorted()
    }

    /// Days with a smoked check-in, a slip, or a craving that ended in smoking.
    static func smokingDays(_ input: ProgressInput) -> Set<Date> {
        let cal = input.calendar
        var days = Set(answeredCheckInsByDay(input).filter { $0.value.smokedToday == true }.keys)
        days.formUnion(input.slipEvents.map { cal.startOfDay(for: $0.occurredAt) })
        days.formUnion(input.cravingEvents.filter { $0.outcome == .smokedAfterCraving }.map { cal.startOfDay(for: $0.startedAt) })
        return days
    }

    /// Cigarettes avoided per day: a check-in is the day's truth; otherwise each handled craving counts as one.
    static func dailyAvoided(_ input: ProgressInput) -> [Date: Double] {
        let cal = input.calendar
        let checkIns = answeredCheckInsByDay(input)
        var avoided: [Date: Double] = [:]
        for (day, checkIn) in checkIns {
            avoided[day] = max(0, input.quitPlan.baselineCigarettesPerDay - Double(checkIn.cigarettesSmoked))
        }
        for craving in input.cravingEvents where craving.outcome == .completedWithoutSmoking {
            let day = cal.startOfDay(for: craving.startedAt)
            if checkIns[day] == nil {
                avoided[day, default: 0] += 1
            }
        }
        return avoided
    }

    static func moneySaved(_ input: ProgressInput) -> Double {
        let total = dailyAvoided(input).values.reduce(0, +).rounded()
        return total * input.quitPlan.costPerCigarette
    }

    // MARK: Runs

    static func runs(_ input: ProgressInput) -> [SmokeFreeRun] {
        let cal = input.calendar
        let today = cal.startOfDay(for: input.now)
        guard let firstFree = smokeFreeDays(input).first, firstFree <= today else { return [] }
        let breaks = smokingDays(input).filter { $0 >= firstFree && $0 <= today }.sorted()
        var result: [SmokeFreeRun] = []
        var start = firstFree
        for smokingDay in breaks {
            if smokingDay > start, let end = cal.date(byAdding: .day, value: -1, to: smokingDay) {
                result.append(SmokeFreeRun(start: start, end: end, days: dayCount(from: start, to: end, cal), isCurrent: false))
            }
            if let next = cal.date(byAdding: .day, value: 1, to: smokingDay) {
                start = max(start, next)
            }
        }
        if start <= today {
            result.append(SmokeFreeRun(start: start, end: today, days: dayCount(from: start, to: today, cal), isCurrent: true))
        }
        return result
    }

    static func runHeroState(_ input: ProgressInput) -> RunHeroState {
        let cal = input.calendar
        let today = cal.startOfDay(for: input.now)
        let plan = input.quitPlan
        if plan.quitMode == "Taper", today < cal.startOfDay(for: plan.quitDate) {
            return .onPlan(days: onPlanRun(input), todayTarget: input.todayTaperTarget, quitDate: plan.quitDate)
        }
        guard !smokeFreeDays(input).isEmpty else { return .notStarted }
        let all = runs(input)
        let previous = all.filter { !$0.isCurrent }
        let lastSmokingDay = smokingDays(input).filter { $0 <= today }.max()
        guard let current = all.last, current.isCurrent else {
            return .restartsTomorrow(lastRunDays: previous.last?.days ?? 0, slipDay: lastSmokingDay ?? today)
        }
        if current.days == 1, let slipDay = lastSmokingDay,
           cal.date(byAdding: .day, value: 1, to: slipDay) == current.start {
            return .restartingToday(lastRunDays: previous.last?.days ?? 0, slipDay: slipDay)
        }
        return .running(days: current.days, previousBest: previous.map(\.days).max() ?? 0, isFirstRun: previous.isEmpty)
    }

    /// Check-in days in a row within the taper target. Missing days don't break it.
    static func onPlanRun(_ input: ProgressInput) -> Int {
        var count = 0
        for (_, checkIn) in answeredCheckInsByDay(input).sorted(by: { $0.key > $1.key }) {
            guard let within = checkIn.stayedWithinTaperTarget else { continue }
            if !within { break }
            count += 1
        }
        return count
    }

    // MARK: Rescue run and records

    private static func outcomes(_ input: ProgressInput) -> [CravingEvent] {
        input.cravingEvents.filter { $0.outcome != .dismissedWithoutOutcome }.sorted { $0.startedAt < $1.startedAt }
    }

    static func rescueRun(_ input: ProgressInput) -> RescueRun {
        let events = outcomes(input)
        var streak = 0
        var previousBest = 0
        for event in events {
            if event.completedWithoutSmoking {
                streak += 1
            } else {
                previousBest = max(previousBest, streak)
                streak = 0
            }
        }
        return RescueRun(
            current: streak,
            previousBest: previousBest,
            recentOutcomes: events.suffix(15).map(\.completedWithoutSmoking),
            lastHandledAt: events.last(where: \.completedWithoutSmoking)?.startedAt
        )
    }

    static func records(_ input: ProgressInput) -> ProgressRecords {
        let all = runs(input)
        let current = all.last(where: \.isCurrent)
        let previousBest = all.filter { !$0.isCurrent }.map(\.days).max() ?? 0
        let gaps = calmGaps(input)
        let calmWeeks = eligibleCalmWeeks(input)
        let savedWeeks = weeklySavings(input)
        return ProgressRecords(
            rescue: rescueRun(input),
            runNow: current?.days ?? 0,
            runPreviousBest: previousBest,
            calmStretch: gaps.max { $0.hours < $1.hours },
            calmestWeek: calmWeeks.reduce(nil) { best, week in
                guard let best else { return week }
                return week.value < best.value ? week : best
            },
            bestWeekSaved: savedWeeks.filter { $0.value > 0 }.reduce(nil) { best, week in
                guard let best else { return week }
                return week.value > best.value ? week : best
            },
            recentlyBroken: recentlyBroken(input, runs: all, gaps: gaps, calmWeeks: calmWeeks, savedWeeks: savedWeeks)
        )
    }

    private static func calmGaps(_ input: ProgressInput) -> [CalmStretch] {
        let starts = input.cravingEvents.map(\.startedAt).sorted()
        return zip(starts, starts.dropFirst()).map { start, end in
            CalmStretch(hours: end.timeIntervalSince(start) / 3600, start: start, end: end)
        }
    }

    private static func weekStart(_ date: Date, _ cal: Calendar) -> Date {
        cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
    }

    /// Finished weeks with at least 3 check-ins, valued by cravings logged.
    private static func eligibleCalmWeeks(_ input: ProgressInput) -> [WeekRecord] {
        let cal = input.calendar
        let currentWeek = weekStart(input.now, cal)
        var checkInDays: [Date: Int] = [:]
        for day in answeredCheckInsByDay(input).keys {
            checkInDays[weekStart(day, cal), default: 0] += 1
        }
        var cravings: [Date: Int] = [:]
        for event in input.cravingEvents {
            cravings[weekStart(event.startedAt, cal), default: 0] += 1
        }
        return checkInDays
            .filter { $0.value >= 3 && $0.key < currentWeek }
            .map { WeekRecord(weekStart: $0.key, value: Double(cravings[$0.key] ?? 0)) }
            .sorted { $0.weekStart < $1.weekStart }
    }

    private static func weeklySavings(_ input: ProgressInput) -> [WeekRecord] {
        let cal = input.calendar
        var weeks: [Date: Double] = [:]
        for (day, avoided) in dailyAvoided(input) {
            weeks[weekStart(day, cal), default: 0] += avoided * input.quitPlan.costPerCigarette
        }
        return weeks.map { WeekRecord(weekStart: $0.key, value: $0.value) }.sorted { $0.weekStart < $1.weekStart }
    }

    private static func recentlyBroken(
        _ input: ProgressInput,
        runs: [SmokeFreeRun],
        gaps: [CalmStretch],
        calmWeeks: [WeekRecord],
        savedWeeks: [WeekRecord]
    ) -> [BrokenRecord] {
        let cal = input.calendar
        var events: [BrokenRecord] = []

        // One entry per streak that passed the best before it.
        var bestBefore = 0
        var streak = 0
        var passedOn: Date?
        func closeStreak() {
            if let passedOn {
                events.append(BrokenRecord(kind: .cravingsInARow, date: passedOn, from: Double(bestBefore), to: Double(streak)))
            }
        }
        for event in outcomes(input) {
            if event.completedWithoutSmoking {
                streak += 1
                if passedOn == nil, bestBefore > 0, streak > bestBefore {
                    passedOn = event.startedAt
                }
            } else {
                closeStreak()
                bestBefore = max(bestBefore, streak)
                streak = 0
                passedOn = nil
            }
        }
        closeStreak()

        var bestRun = 0
        for run in runs {
            if bestRun > 0, run.days > bestRun, let passed = cal.date(byAdding: .day, value: bestRun, to: run.start) {
                events.append(BrokenRecord(kind: .smokeFreeRun, date: passed, from: Double(bestRun), to: Double(run.days)))
            }
            bestRun = max(bestRun, run.days)
        }

        var longestGap = 0.0
        for gap in gaps {
            if longestGap > 0, gap.hours > longestGap {
                events.append(BrokenRecord(kind: .calmStretch, date: gap.end, from: longestGap, to: gap.hours))
            }
            longestGap = max(longestGap, gap.hours)
        }

        var calmest: Double?
        for week in calmWeeks {
            if let calmestValue = calmest, week.value < calmestValue {
                let end = cal.date(byAdding: .day, value: 6, to: week.weekStart) ?? week.weekStart
                events.append(BrokenRecord(kind: .calmestWeek, date: end, from: calmestValue, to: week.value))
            }
            calmest = min(calmest ?? week.value, week.value)
        }

        var bestSaved = 0.0
        for week in savedWeeks {
            if bestSaved > 0, week.value > bestSaved {
                let end = cal.date(byAdding: .day, value: 6, to: week.weekStart) ?? week.weekStart
                events.append(BrokenRecord(kind: .bestWeekSaved, date: min(end, input.now), from: bestSaved, to: week.value))
            }
            bestSaved = max(bestSaved, week.value)
        }

        return Array(events.sorted { $0.date > $1.date }.prefix(3))
    }

    // MARK: Week comparison

    static func weekComparison(_ input: ProgressInput) -> WeekComparison {
        let cal = input.calendar
        let today = cal.startOfDay(for: input.now)
        func totals(daysBack: Int) -> WeekTotals {
            let start = cal.date(byAdding: .day, value: -(daysBack + 6), to: today) ?? today
            let end = cal.date(byAdding: .day, value: -daysBack + 1, to: today) ?? today
            let range = start..<end
            let cravings = input.cravingEvents.filter { range.contains($0.startedAt) && $0.outcome != .dismissedWithoutOutcome }
            let freeDays = smokeFreeDays(input).filter { range.contains($0) }.count
            let saved = dailyAvoided(input).filter { range.contains($0.key) }.values.reduce(0, +) * input.quitPlan.costPerCigarette
            return WeekTotals(
                handled: cravings.filter(\.completedWithoutSmoking).count,
                logged: cravings.count,
                smokeFreeDays: freeDays,
                saved: saved
            )
        }
        return WeekComparison(last: totals(daysBack: 0), previous: totals(daysBack: 7))
    }

    // MARK: Milestones

    /// The day each milestone's threshold was crossed in the saved history.
    static func milestoneCrossings(_ input: ProgressInput) -> [String: Date] {
        let cal = input.calendar
        var crossings: [String: Date] = [:]
        let definitions = MilestoneCatalog.definitions(planTriggers: input.planTriggers)

        let freeDays = smokeFreeDays(input)
        let handled = input.cravingEvents.filter(\.completedWithoutSmoking).sorted { $0.startedAt < $1.startedAt }
        let withOutcome = outcomes(input)

        var cumulative: [(day: Date, saved: Double)] = []
        var running = 0.0
        for (day, avoided) in dailyAvoided(input).sorted(by: { $0.key < $1.key }) {
            running += avoided
            cumulative.append((day, running * input.quitPlan.costPerCigarette))
        }

        let checkInDays = Set(input.dailyCheckIns.map { cal.startOfDay(for: $0.date) }).sorted()
        let smoking = smokingDays(input)
        let backAfterSlip = freeDays.first { day in smoking.contains { $0 < day } }

        var activityDates: [Date] = []
        var seenActivities: Set<UUID> = []
        for event in input.cravingEvents.sorted(by: { $0.startedAt < $1.startedAt }) {
            if let activity = event.helpedActivityID, seenActivities.insert(activity).inserted {
                activityDates.append(event.startedAt)
            }
        }

        func nth<T>(_ items: [T], _ n: Double, _ date: (T) -> Date) -> Date? {
            let index = Int(n) - 1
            return items.indices.contains(index) ? date(items[index]) : nil
        }

        for definition in definitions {
            let n = definition.threshold
            let date: Date?
            switch definition.category {
            case .smokeFreeDays:
                date = nth(freeDays, n) { $0 }
            case .cravings:
                date = nth(handled, n) { $0.startedAt }
            case .money:
                date = cumulative.first { $0.saved >= n }?.day
            case .practice:
                switch definition.id {
                case "practice.plan": date = input.isOnboardingCompleted ? input.quitPlan.createdAt : nil
                case "practice.reason": date = input.ownReasonDates.min()
                case "practice.checkIns": date = nth(checkInDays, n) { $0 }
                case "practice.backAfterSlip": date = backAfterSlip
                case "practice.rescueTimers": date = nth(withOutcome, n) { $0.startedAt }
                case "practice.activities": date = nth(activityDates, n) { $0 }
                default: date = nil
                }
            case .triggers:
                let trigger = definition.label.lowercased()
                let matching = handled.filter { $0.selectedTriggers.contains { $0.lowercased() == trigger } }
                date = nth(matching, n) { $0.startedAt }
            }
            if let date, date <= input.now {
                crossings[definition.id] = date
            }
        }
        return crossings
    }

    /// Current value toward each milestone, in the milestone's own unit.
    static func milestoneValues(_ input: ProgressInput) -> [String: Double] {
        let cal = input.calendar
        let handled = input.cravingEvents.filter(\.completedWithoutSmoking)
        let freeDays = Double(smokeFreeDays(input).count)
        let saved = moneySaved(input)
        let smoking = smokingDays(input)
        let backAfterSlip = smokeFreeDays(input).contains { day in smoking.contains { $0 < day } }
        var values: [String: Double] = [:]
        for definition in MilestoneCatalog.definitions(planTriggers: input.planTriggers) {
            switch definition.category {
            case .smokeFreeDays: values[definition.id] = freeDays
            case .cravings: values[definition.id] = Double(handled.count)
            case .money: values[definition.id] = saved
            case .practice:
                switch definition.id {
                case "practice.plan": values[definition.id] = input.isOnboardingCompleted ? 1 : 0
                case "practice.reason": values[definition.id] = input.ownReasonDates.isEmpty ? 0 : 1
                case "practice.checkIns": values[definition.id] = Double(Set(input.dailyCheckIns.map { cal.startOfDay(for: $0.date) }).count)
                case "practice.backAfterSlip": values[definition.id] = backAfterSlip ? 1 : 0
                case "practice.rescueTimers": values[definition.id] = Double(outcomes(input).count)
                case "practice.activities": values[definition.id] = Double(Set(input.cravingEvents.compactMap(\.helpedActivityID)).count)
                default: values[definition.id] = 0
                }
            case .triggers:
                let trigger = definition.label.lowercased()
                values[definition.id] = Double(handled.filter { $0.selectedTriggers.contains { $0.lowercased() == trigger } }.count)
            }
        }
        return values
    }

    static func statuses(_ input: ProgressInput, earned: [EarnedMilestone]) -> [MilestoneStatus] {
        let earnedByID = Dictionary(earned.map { ($0.id, $0.earnedAt) }, uniquingKeysWith: min)
        let values = milestoneValues(input)
        var definitions = MilestoneCatalog.definitions(planTriggers: input.planTriggers)
        // Keep trigger badges already earned even if the trigger left the plan.
        for id in earnedByID.keys where id.hasPrefix("trigger.") && !definitions.contains(where: { $0.id == id }) {
            if let definition = MilestoneCatalog.definition(id: id) {
                definitions.append(definition)
            }
        }
        return definitions.map { definition in
            MilestoneStatus(
                definition: definition,
                earnedAt: earnedByID[definition.id],
                value: values[definition.id] ?? definition.threshold
            )
        }
    }

    static func gains(_ input: ProgressInput) -> MilestoneGains {
        let handled = input.cravingEvents.filter(\.completedWithoutSmoking)
        let activityCounts = handled.compactMap(\.helpedActivityID).reduce(into: [UUID: Int]()) { $0[$1, default: 0] += 1 }
        return MilestoneGains(
            cigarettesAvoided: Int(dailyAvoided(input).values.reduce(0, +).rounded()),
            cravingsHandled: handled.count,
            moneySaved: moneySaved(input),
            mostHelpfulActivityID: activityCounts.max { $0.value < $1.value }?.key
        )
    }

    // MARK: Helpers

    static func dayCount(from start: Date, to end: Date, _ cal: Calendar) -> Int {
        (cal.dateComponents([.day], from: cal.startOfDay(for: start), to: cal.startOfDay(for: end)).day ?? 0) + 1
    }
}
