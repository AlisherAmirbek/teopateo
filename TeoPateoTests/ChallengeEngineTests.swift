import XCTest
@testable import TeoPateo

@MainActor
final class ChallengeEngineTests: TeoPateoTestCase {
    private lazy var calendar = makeCalendar()

    /// May 2026: the 9th is a Saturday.
    private func day(_ value: Int, hour: Int = 12) -> Date {
        makeDate(year: 2026, month: 5, day: value, hour: hour, calendar: calendar)
    }

    private func input(now: Int, checkIns: [DailyCheckIn] = [], cravings: [CravingEvent] = [], slips: [SlipEvent] = []) -> ProgressInput {
        ProgressInput(
            quitPlan: makeQuitPlan(quitDate: day(1), quitMode: "Cold turkey"),
            dailyCheckIns: checkIns,
            cravingEvents: cravings,
            slipEvents: slips,
            ownReasonDates: [],
            isOnboardingCompleted: true,
            planTriggers: ["Coffee"],
            todayTaperTarget: nil,
            now: day(now, hour: 20),
            calendar: calendar
        )
    }

    private func challenge(_ spec: ChallengeSpec, startingOn start: Int) -> Challenge {
        ChallengeEngine.make(spec, now: day(start), calendar: calendar)
    }

    func testTriggerChallengeCountsSmokeFreeCheckInsAndCompletesAtTheGoal() {
        let coffee = challenge(ChallengeSpec(kind: .trigger, trigger: "Coffee"), startingOn: 10)
        let free = [10, 11, 13, 14].map { makeCheckIn(id: $0, date: day($0), smokedToday: false) }
        let slipDay = makeCheckIn(id: 15, date: day(15), smokedToday: false)
        let slip = SlipEvent(occurredAt: day(15, hour: 9), cigarettesSmoked: 1, selectedTriggers: ["Work stress"], note: "", recoveryAction: "")
        let cravings = [
            makeCraving(id: 1, startedAt: day(10, hour: 8), triggers: ["Coffee"]),
            makeCraving(id: 2, startedAt: day(11, hour: 8), triggers: ["Coffee", "Work stress"]),
            makeCraving(id: 3, startedAt: day(11, hour: 15), triggers: ["Work stress"])
        ]

        let running = ChallengeEngine.progress(coffee, input(now: 15, checkIns: free + [slipDay], cravings: cravings, slips: [slip]))
        XCTAssertEqual(running.count, 4, "A smoke-free check-in on a slip day doesn't count")
        XCTAssertEqual(running.handled, 2)
        XCTAssertNil(running.outcome)
        XCTAssertEqual(running.dayNumber, 6)
        XCTAssertEqual(running.daysLeft, 2)
        XCTAssertEqual(running.days.map(\.state), [.counted, .counted, .notCounted, .counted, .counted, .today, .upcoming])
        XCTAssertEqual(running.hardTrigger, TriggerCount(name: "Work stress", count: 1))

        let done = ChallengeEngine.progress(coffee, input(now: 16, checkIns: free + [makeCheckIn(id: 16, date: day(16), smokedToday: false)]))
        XCTAssertEqual(done.outcome, .completed)
    }

    func testDayChallengeEndsOnceTheGoalIsOutOfReach() {
        let coffee = challenge(ChallengeSpec(kind: .trigger, trigger: "Coffee"), startingOn: 10)
        let one = [makeCheckIn(id: 10, date: day(10), smokedToday: false)]

        XCTAssertNil(ChallengeEngine.progress(coffee, input(now: 13, checkIns: one)).outcome, "Two skipped days still leave five reachable")
        XCTAssertEqual(ChallengeEngine.progress(coffee, input(now: 14, checkIns: one)).outcome, .notThisTime)
    }

    func testWeekendStartsOnSaturdayAndRemindsTheEveningBefore() {
        let weekend = challenge(ChallengeSpec(kind: .weekend), startingOn: 6)
        XCTAssertEqual(weekend.startDay, day(9, hour: 0))
        XCTAssertEqual(ChallengeEngine.progress(weekend, input(now: 6)).dayNumber, 0)
        XCTAssertEqual(ChallengeEngine.reminderDay(weekend, calendar), day(9, hour: 0))
        XCTAssertEqual(challenge(ChallengeSpec(kind: .weekend), startingOn: 9).startDay, day(9, hour: 0))
        XCTAssertEqual(challenge(ChallengeSpec(kind: .weekend), startingOn: 10).startDay, day(16, hour: 0))
    }

    func testEventChallengesCountFullRescuesAndActivitiesNotUsedBefore() {
        let walk = fixedUUID(90)
        let breathe = fixedUUID(91)
        func craving(_ id: Int, _ date: Date, activity: UUID?, seconds: Int = 600) -> CravingEvent {
            CravingEvent(
                id: fixedUUID(id), startedAt: date, completedAt: date, durationSeconds: seconds, selectedTriggers: [],
                outcome: .completedWithoutSmoking, initialIntensity: nil, finalIntensity: nil, helpedActivityID: activity,
                supportContactID: nil, reflectionNote: "", dismissedAt: nil, createdAt: date, updatedAt: date
            )
        }
        let cravings = [
            craving(1, day(8), activity: walk),
            craving(2, day(10), activity: walk, seconds: 300),
            craving(3, day(11), activity: breathe),
            craving(4, day(12), activity: breathe)
        ]
        let rescue = ChallengeEngine.progress(challenge(ChallengeSpec(kind: .fullRescue), startingOn: 10), input(now: 12, cravings: cravings))
        XCTAssertEqual(rescue.count, 2, "Only rescues that ran the full ten minutes count")

        let activities = ChallengeEngine.progress(challenge(ChallengeSpec(kind: .newActivities), startingOn: 10), input(now: 12, cravings: cravings))
        XCTAssertEqual(activities.count, 1, "Walking was used before the challenge; breathing counts once")
    }

    func testSuggestionsRankTriggersAndFindThePeakHour() {
        let cravings = [
            makeCraving(id: 1, startedAt: day(10, hour: 21), triggers: ["Coffee"]),
            makeCraving(id: 2, startedAt: day(11, hour: 21), triggers: ["Coffee", "Work stress"]),
            makeCraving(id: 3, startedAt: day(12, hour: 8), triggers: ["Work stress"], durationSeconds: 240),
            makeCraving(id: 4, startedAt: day(12, hour: 9), triggers: ["Coffee"], durationSeconds: 300),
            makeCraving(id: 5, startedAt: day(12, hour: 10), triggers: [], durationSeconds: 360)
        ]
        let suggestions = ChallengeEngine.suggestions(input(now: 12, cravings: cravings))

        XCTAssertEqual(suggestions.triggers, [TriggerCount(name: "Coffee", count: 3), TriggerCount(name: "Work stress", count: 2)])
        XCTAssertEqual(suggestions.peakHour, 21)
        XCTAssertEqual(suggestions.typicalStopMinute, 5)
        XCTAssertEqual(ChallengeCopy.window(21), "9\u{2060}–\u{2060}10\u{00A0}PM")
        XCTAssertEqual(ChallengeCopy.window(11), "11\u{00A0}AM\u{2060}–\u{2060}12\u{00A0}PM")
        XCTAssertEqual(ChallengeEngine.suggestions(input(now: 12)).triggers, [TriggerCount(name: "Coffee", count: 0)])
    }

    func testStoreStartsSettlesAndPersistsAChallenge() throws {
        let repository = try makeRepository()
        let now = day(10)
        let store = TeoPateoStore(repository: repository, now: { now }, calendar: calendar)

        store.startChallenge(ChallengeSpec(kind: .weekend))
        store.startChallenge(ChallengeSpec(kind: .checkIns))
        XCTAssertEqual(store.challenges.map(\.kind), [.weekend], "One challenge at a time")

        store.leaveChallenge()
        XCTAssertEqual(store.unseenChallengeResult?.outcome, .notThisTime)

        store.startChallenge(ChallengeSpec(kind: .newActivities))
        XCTAssertNil(store.unseenChallengeResult, "Starting the next one marks the last result seen")
        XCTAssertEqual(store.activeChallenge?.kind, .newActivities)

        let reloaded = TeoPateoStore(repository: repository, now: { now }, calendar: calendar)
        let byID: (Challenge, Challenge) -> Bool = { $0.id.uuidString < $1.id.uuidString }
        XCTAssertEqual(reloaded.challenges.sorted(by: byID), store.challenges.sorted(by: byID))
        XCTAssertEqual(try repository.loadSnapshot().challenges?.count, 2)
    }
}
