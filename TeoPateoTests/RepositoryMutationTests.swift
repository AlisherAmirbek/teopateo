import XCTest
@testable import TeoPateo

final class RepositoryMutationTests: TeoPateoTestCase {
    func testSavingQuitPlanReplacesTriggerRulesAndPreservesOrder() throws {
        let repository = try makeRepository()
        var plan = makeQuitPlan(triggerRules: [
            TriggerRule(id: fixedUUID(10), trigger: "Coffee", action: "Drink water."),
            TriggerRule(id: fixedUUID(11), trigger: "Alcohol", action: "Stay inside.")
        ])

        try repository.saveQuitPlan(plan)

        plan.triggerRules = [
            TriggerRule(id: fixedUUID(12), trigger: "After dinner", action: "Brush teeth."),
            TriggerRule(id: fixedUUID(13), trigger: "Commute", action: "Breathe.", isEnabled: false)
        ]
        plan.updatedAt = fixedDate(200)
        try repository.saveQuitPlan(plan)

        XCTAssertEqual(try repository.fetchQuitPlan()?.triggerRules.map(\.trigger), [
            "After dinner",
            "Commute"
        ])
        XCTAssertEqual(try repository.fetchQuitPlan()?.triggerRules.map(\.isEnabled), [true, false])
    }

    func testSavingCravingAndSlipEventsReplacesTriggerJoinRows() throws {
        let repository = try makeRepository()
        let cravingID = fixedUUID(20)
        let slipID = fixedUUID(30)

        try repository.saveCravingEvent(CravingEvent(
            id: cravingID,
            startedAt: fixedDate(20),
            completedAt: fixedDate(21),
            durationSeconds: 60,
            selectedTriggers: ["Coffee", "Stress"],
            outcome: .completedWithoutSmoking,
            createdAt: fixedDate(20),
            updatedAt: fixedDate(21)
        ))
        try repository.saveCravingEvent(CravingEvent(
            id: cravingID,
            startedAt: fixedDate(20),
            completedAt: nil,
            durationSeconds: 90,
            selectedTriggers: ["After meal"],
            outcome: .dismissedWithoutOutcome,
            dismissedAt: fixedDate(22),
            createdAt: fixedDate(20),
            updatedAt: fixedDate(23)
        ))

        XCTAssertEqual(try repository.recentCravingEvents(limit: 10).first?.selectedTriggers, ["After meal"])
        XCTAssertEqual(try repository.recentCravingEvents(limit: 10).first?.outcome, .dismissedWithoutOutcome)

        try repository.saveSlipEvent(SlipEvent(
            id: slipID,
            occurredAt: fixedDate(30),
            cigarettesSmoked: 1,
            selectedTriggers: ["Social", "Alcohol"],
            note: "Original",
            recoveryAction: "Walk",
            createdAt: fixedDate(30),
            updatedAt: fixedDate(31)
        ))
        try repository.saveSlipEvent(SlipEvent(
            id: slipID,
            occurredAt: fixedDate(30),
            cigarettesSmoked: 2,
            selectedTriggers: ["Boredom"],
            note: "Updated",
            recoveryAction: "Call support",
            createdAt: fixedDate(30),
            updatedAt: fixedDate(32)
        ))

        let slip = try XCTUnwrap(repository.recentSlipEvents(limit: 10).first)
        XCTAssertEqual(slip.selectedTriggers, ["Boredom"])
        XCTAssertEqual(slip.cigarettesSmoked, 2)
        XCTAssertEqual(slip.recoveryAction, "Call support")
    }

    func testSavingCravingWithSlipPersistsBothRecordsTogether() throws {
        let repository = try makeRepository()

        try repository.saveCravingWithSlip(
            craving: CravingEvent(
                id: fixedUUID(40),
                startedAt: fixedDate(40),
                completedAt: fixedDate(41),
                durationSeconds: 120,
                selectedTriggers: ["Work stress"],
                outcome: .smokedAfterCraving,
                reflectionNote: "Smoked after a tense call.",
                createdAt: fixedDate(40),
                updatedAt: fixedDate(41)
            ),
            slip: SlipEvent(
                id: fixedUUID(41),
                occurredAt: fixedDate(41),
                cigarettesSmoked: 1,
                selectedTriggers: ["Work stress"],
                context: "Craving mode",
                note: "Smoked after a tense call.",
                recoveryAction: "Walk before checking messages.",
                createdAt: fixedDate(41),
                updatedAt: fixedDate(42)
            )
        )

        let craving = try XCTUnwrap(repository.recentCravingEvents(limit: 10).first)
        let slip = try XCTUnwrap(repository.recentSlipEvents(limit: 10).first)
        XCTAssertEqual(craving.outcome, .smokedAfterCraving)
        XCTAssertEqual(craving.selectedTriggers, ["Work stress"])
        XCTAssertEqual(slip.context, "Craving mode")
        XCTAssertEqual(slip.selectedTriggers, ["Work stress"])
    }

    func testCheckInAndLinkedSlipRollBackTogetherWhenTriggerWriteFails() throws {
        let repository = try makeRepository()
        let original = makeCheckIn(id: 45, date: fixedDate(45), smokedToday: true, cigarettesSmoked: 1)
        let originalSlip = SlipEvent(
            id: original.id,
            occurredAt: original.date,
            cigarettesSmoked: 1,
            selectedTriggers: ["Coffee"],
            note: "Original",
            recoveryAction: "Walk",
            createdAt: fixedDate(45),
            updatedAt: fixedDate(46)
        )
        try repository.saveDailyCheckIn(original, linkedSlip: originalSlip)

        let edited = makeCheckIn(id: 45, date: fixedDate(45), smokedToday: true, cigarettesSmoked: 3)
        let invalidSlip = SlipEvent(
            id: original.id,
            occurredAt: original.date,
            cigarettesSmoked: 3,
            selectedTriggers: ["Stress", "Stress"],
            note: "Must roll back",
            recoveryAction: "Pause"
        )

        XCTAssertThrowsError(try repository.saveDailyCheckIn(edited, linkedSlip: invalidSlip))
        XCTAssertEqual(try repository.recentCheckIns(limit: 10), [original])
        XCTAssertEqual(try repository.recentSlipEvents(limit: 10), [originalSlip])
    }

    func testRecentQueriesHonorOrderingAndLimit() throws {
        let repository = try makeRepository()
        for index in 0..<5 {
            try repository.saveDailyCheckIn(makeCheckIn(
                id: 100 + index,
                date: fixedDate(100 + index),
                smokedToday: index.isMultiple(of: 2)
            ))
            try repository.saveCravingEvent(makeCraving(
                id: 200 + index,
                startedAt: fixedDate(200 + index),
                triggers: ["Trigger \(index)"]
            ))
            try repository.saveSlipEvent(SlipEvent(
                id: fixedUUID(300 + index),
                occurredAt: fixedDate(300 + index),
                cigarettesSmoked: 1,
                selectedTriggers: ["Trigger \(index)"],
                note: "Slip \(index)",
                recoveryAction: "Reset",
                createdAt: fixedDate(300 + index),
                updatedAt: fixedDate(301 + index)
            ))
        }

        XCTAssertEqual(try repository.recentCheckIns(limit: 2).map(\.id), [
            fixedUUID(104),
            fixedUUID(103)
        ])
        XCTAssertEqual(try repository.recentCravingEvents(limit: 2).map(\.id), [
            fixedUUID(204),
            fixedUUID(203)
        ])
        XCTAssertEqual(try repository.recentSlipEvents(limit: 2).map(\.id), [
            fixedUUID(304),
            fixedUUID(303)
        ])
    }

    func testDeletesRemoveRecordsFromSnapshots() throws {
        let repository = try makeRepository()
        let checkIn = makeCheckIn(id: 400, date: fixedDate(400), smokedToday: false)
        let craving = makeCraving(id: 401, startedAt: fixedDate(401), triggers: ["Coffee"])
        let slip = SlipEvent(
            id: fixedUUID(402),
            occurredAt: fixedDate(402),
            cigarettesSmoked: 1,
            selectedTriggers: ["Stress"],
            note: "Slip",
            recoveryAction: "Reset",
            createdAt: fixedDate(402),
            updatedAt: fixedDate(403)
        )

        try repository.saveDailyCheckIn(checkIn)
        try repository.saveCravingEvent(craving)
        try repository.saveSlipEvent(slip)

        try repository.deleteDailyCheckIn(checkIn.id)
        try repository.deleteCravingEvent(craving.id)
        try repository.deleteSlipEvent(slip.id)

        let snapshot = try repository.loadSnapshot()
        XCTAssertTrue(snapshot.dailyCheckIns.isEmpty)
        XCTAssertTrue(snapshot.cravingEvents.isEmpty)
        XCTAssertTrue(snapshot.slipEvents.isEmpty)
    }

    func testDeleteAllUserDataClearsLocalUserRecordsAndSettings() throws {
        let repository = try makeRepository()
        try repository.saveAppSettings(AppSettings(onboardingCompleted: true, updatedAt: fixedDate(10)))
        try repository.saveNotificationSettings(NotificationSettings(morningPlanEnabled: true, updatedAt: fixedDate(11)))
        try repository.savePrivacySettings(PrivacySettings(
            coachDataConsentStatus: .granted,
            coachDataConsentUpdatedAt: fixedDate(12),
            updatedAt: fixedDate(12)
        ))
        try repository.saveQuitPlan(makeQuitPlan(triggerRules: [
            TriggerRule(trigger: "Coffee", action: "Water.")
        ]))
        try repository.saveDailyCheckIn(makeCheckIn(id: 410, date: fixedDate(410), smokedToday: true))
        try repository.saveCravingEvent(makeCraving(id: 411, startedAt: fixedDate(411), triggers: ["Coffee"]))
        try repository.saveSlipEvent(SlipEvent(
            id: fixedUUID(412),
            occurredAt: fixedDate(412),
            cigarettesSmoked: 1,
            selectedTriggers: ["Coffee"],
            note: "Slip",
            recoveryAction: "Water",
            createdAt: fixedDate(412),
            updatedAt: fixedDate(413)
        ))
        try repository.replaceCoachChats([
            CoachChat(
                title: "Coffee",
                messages: [CoachMessage(text: "I want to smoke.", isUser: true)]
            )
        ], selectedChatID: nil)

        try repository.deleteAllUserData()

        let snapshot = try repository.loadSnapshot()
        XCTAssertNil(snapshot.appSettings)
        XCTAssertNil(snapshot.notificationSettings)
        XCTAssertNil(snapshot.privacySettings)
        XCTAssertNil(snapshot.quitPlan)
        XCTAssertTrue(snapshot.dailyCheckIns.isEmpty)
        XCTAssertTrue(snapshot.cravingEvents.isEmpty)
        XCTAssertTrue(snapshot.slipEvents.isEmpty)
        XCTAssertTrue(snapshot.coachChats.isEmpty)
        XCTAssertTrue(snapshot.userReasons.isEmpty)
        XCTAssertTrue(snapshot.replacementActivities.isEmpty)
    }

    func testDefaultSeedRowsExistBeforeAnyUserSave() throws {
        let repository = try makeRepository()

        XCTAssertEqual(try repository.fetchAppSettings(), AppSettings(onboardingCompleted: false, updatedAt: fixedDate(0)))
        XCTAssertEqual(try repository.fetchNotificationSettings()?.morningPlanTime, ReminderTime(hour: 8, minute: 30))
        XCTAssertEqual(try repository.fetchNotificationSettings()?.eveningCheckInTime, ReminderTime(hour: 20, minute: 30))
        XCTAssertEqual(try repository.fetchPrivacySettings()?.coachDataConsentStatus, .notDetermined)
    }
}
