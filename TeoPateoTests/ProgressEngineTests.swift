import XCTest
@testable import TeoPateo

@MainActor
final class ProgressEngineTests: TeoPateoTestCase {
    private lazy var calendar = makeCalendar()

    private func day(_ value: Int, hour: Int = 12) -> Date {
        makeDate(year: 2026, month: 5, day: value, hour: hour, calendar: calendar)
    }

    private func input(
        now: Int,
        checkIns: [DailyCheckIn] = [],
        cravings: [CravingEvent] = [],
        slips: [SlipEvent] = [],
        plan: QuitPlan? = nil,
        planTriggers: [String] = []
    ) -> ProgressInput {
        ProgressInput(
            quitPlan: plan ?? makeQuitPlan(quitDate: day(1), quitMode: "Cold turkey"),
            dailyCheckIns: checkIns,
            cravingEvents: cravings,
            slipEvents: slips,
            ownReasonDates: [],
            isOnboardingCompleted: false,
            planTriggers: planTriggers,
            todayTaperTarget: nil,
            now: day(now, hour: 20),
            calendar: calendar
        )
    }

    /// Free May 10-12, smoked May 13, missed May 14, free May 15-16.
    private var history: [DailyCheckIn] {
        [
            makeCheckIn(id: 10, date: day(10), smokedToday: false),
            makeCheckIn(id: 11, date: day(11), smokedToday: false),
            makeCheckIn(id: 12, date: day(12), smokedToday: false),
            makeCheckIn(id: 13, date: day(13), smokedToday: true, cigarettesSmoked: 3),
            makeCheckIn(id: 15, date: day(15), smokedToday: false),
            makeCheckIn(id: 16, date: day(16), smokedToday: false)
        ]
    }

    func testRunsRestartAfterSmokingDayAndIgnoreMissedCheckIns() {
        let progress = input(now: 20, checkIns: history)
        let runs = ProgressEngine.runs(progress)

        XCTAssertEqual(runs.map(\.days), [3, 7])
        XCTAssertEqual(runs.map(\.start), [day(10, hour: 0), day(14, hour: 0)])
        XCTAssertEqual(runs.last?.isCurrent, true)
        XCTAssertEqual(ProgressEngine.smokeFreeDays(progress).count, 5)
        XCTAssertEqual(ProgressEngine.runHeroState(progress), .running(days: 7, previousBest: 3, isFirstRun: false))
    }

    func testHeroStatesAroundASlip() {
        let slip = SlipEvent(occurredAt: day(13, hour: 9), cigarettesSmoked: 1, selectedTriggers: [], note: "", recoveryAction: "")
        let freeDays = Array(history.prefix(3))

        XCTAssertEqual(ProgressEngine.runHeroState(input(now: 9)), .notStarted)
        XCTAssertEqual(
            ProgressEngine.runHeroState(input(now: 13, checkIns: freeDays, slips: [slip])),
            .restartsTomorrow(lastRunDays: 3, slipDay: day(13, hour: 0))
        )
        XCTAssertEqual(
            ProgressEngine.runHeroState(input(now: 14, checkIns: freeDays, slips: [slip])),
            .restartingToday(lastRunDays: 3, slipDay: day(13, hour: 0))
        )
        let taper = makeQuitPlan(quitDate: day(28), quitMode: "Taper")
        guard case .onPlan(_, _, let quitDate) = ProgressEngine.runHeroState(input(now: 20, plan: taper)) else {
            return XCTFail("Taper before the quit date shows the on-plan run")
        }
        XCTAssertEqual(quitDate, day(28))
    }

    func testRescueRunCountsHandledCravingsSinceLastSmokedOne() {
        let cravings = [
            makeCraving(id: 1, startedAt: day(10, hour: 8), triggers: []),
            makeCraving(id: 2, startedAt: day(10, hour: 9), triggers: []),
            makeCraving(id: 3, startedAt: day(11, hour: 9), triggers: [], outcome: .smokedAfterCraving),
            makeCraving(id: 4, startedAt: day(12, hour: 9), triggers: []),
            makeCraving(id: 5, startedAt: day(12, hour: 10), triggers: [], outcome: .dismissedWithoutOutcome),
            makeCraving(id: 6, startedAt: day(13, hour: 9), triggers: []),
            makeCraving(id: 7, startedAt: day(14, hour: 9), triggers: [])
        ]
        let records = ProgressEngine.records(input(now: 20, cravings: cravings))

        XCTAssertEqual(records.rescue.current, 3)
        XCTAssertEqual(records.rescue.previousBest, 2)
        XCTAssertTrue(records.rescue.isNewBest)
        XCTAssertEqual(records.rescue.recentOutcomes, [true, true, false, true, true, true])
        XCTAssertEqual(records.rescue.lastHandledAt, day(14, hour: 9))
        XCTAssertEqual(records.recentlyBroken.first?.kind, .cravingsInARow)
        XCTAssertEqual(records.recentlyBroken.first?.to, 3)
        XCTAssertEqual(records.calmStretch?.hours, 24)
    }

    func testMilestonesCrossOnTheDayTheThresholdIsReached() {
        let checkIns = history + [makeCheckIn(id: 17, date: day(17), smokedToday: false)]
        let bedtime = (1...5).map { makeCraving(id: 20 + $0, startedAt: day(10 + $0, hour: 22), triggers: ["Before bed"]) }
        let crossings = ProgressEngine.milestoneCrossings(
            input(now: 20, checkIns: checkIns, cravings: bedtime, planTriggers: ["Before bed"])
        )

        XCTAssertEqual(crossings["days.1"], day(10, hour: 0))
        XCTAssertEqual(crossings["days.3"], day(12, hour: 0))
        XCTAssertNil(crossings["days.7"])
        XCTAssertEqual(crossings["cravings.1"], day(11, hour: 22))
        XCTAssertEqual(crossings["practice.backAfterSlip"], day(15, hour: 0))
        XCTAssertEqual(crossings["practice.checkIns"], day(17, hour: 0))
        XCTAssertEqual(crossings["trigger.Before bed"], day(15, hour: 22))
        XCTAssertNil(crossings["practice.plan"])
        XCTAssertNil(crossings["money.50"])
    }

    func testStoreSavesEarnedMilestonesAndKeepsThemWhenLogsAreDeleted() throws {
        let repository = try makeRepository()
        let now = day(20)
        let store = TeoPateoStore(repository: repository, now: { now }, calendar: calendar)
        XCTAssertTrue(store.earnedMilestones.isEmpty)

        store.smokedToday = false
        XCTAssertTrue(store.saveCheckIn(slipNote: ""))
        XCTAssertEqual(store.earnedMilestones.map(\.id), ["days.1"])
        XCTAssertEqual(store.pendingEarnedMilestones.map(\.id), ["days.1"])

        store.dismissEarnedMilestones()
        let checkIn = try XCTUnwrap(store.dailyCheckIns.first)
        store.deleteDailyCheckIn(checkIn.id)
        XCTAssertTrue(store.dailyCheckIns.isEmpty)
        XCTAssertEqual(store.earnedMilestones.map(\.id), ["days.1"])

        let reloaded = TeoPateoStore(repository: repository, now: { now }, calendar: calendar)
        XCTAssertEqual(reloaded.earnedMilestones.map(\.id), ["days.1"])
        XCTAssertTrue(reloaded.pendingEarnedMilestones.isEmpty)
    }

    func testOlderHistoryIsBackfilledQuietlyAndSnapshotsRoundTrip() throws {
        let repository = try makeRepository()
        try repository.saveQuitPlan(makeQuitPlan(quitDate: day(1), quitMode: "Cold turkey"))
        for checkIn in history { try repository.saveDailyCheckIn(checkIn) }

        let store = TeoPateoStore(repository: repository, now: { self.day(20) }, calendar: calendar)
        XCTAssertEqual(Set(store.earnedMilestones.map(\.id)), ["days.1", "days.3", "practice.backAfterSlip"])
        XCTAssertTrue(store.pendingEarnedMilestones.isEmpty)

        let snapshot = try repository.loadSnapshot()
        XCTAssertEqual(snapshot.earnedMilestones?.count, 3)
        let other = try SQLiteTeoPateoRepository(
            databaseURL: FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).sqlite")
        )
        try other.importSnapshot(snapshot)
        XCTAssertEqual(try other.fetchEarnedMilestones(), snapshot.earnedMilestones)

        var legacy = snapshot
        legacy.earnedMilestones = nil
        let decoded = try JSONDecoder().decode(PersistedTeoPateoSnapshot.self, from: JSONEncoder().encode(legacy))
        XCTAssertNil(decoded.earnedMilestones)
    }
}
