import SwiftUI

import UIKit

@main
struct TeoPateoApp: App {
    private let entitlementProofStore: CoachEntitlementProofStore
    @StateObject private var store: TeoPateoStore
    @StateObject private var subscriptionStore: SubscriptionStore

    init() {
        let entitlementProofStore = CoachEntitlementProofStore()
        self.entitlementProofStore = entitlementProofStore
        _store = StateObject(
            wrappedValue: Self.makeStore(entitlementProofStore: entitlementProofStore)
        )
        _subscriptionStore = StateObject(
            wrappedValue: Self.makeSubscriptionStore(
                entitlementProofStore: entitlementProofStore
            )
        )
        Observability.start()

        // TextEditor draws on a UITextView whose opaque default background would
        // hide the themed `quietEditor` surface on iOS 15. Make it transparent so
        // the field treatment matches QuietFieldStyle everywhere.
        UITextView.appearance().backgroundColor = .clear
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(subscriptionStore)
                #if DEBUG
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-teopateo-ui-dark") ? .dark : nil)
                #endif
        }
    }

    private static func makeStore(
        entitlementProofStore: CoachEntitlementProofStore
    ) -> TeoPateoStore {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-teopateo-ui-testing") {
            return makeUITestStore()
        }
        #endif

        return TeoPateoStore(entitlementProofStore: entitlementProofStore)
    }

    private static func makeSubscriptionStore(
        entitlementProofStore: CoachEntitlementProofStore
    ) -> SubscriptionStore {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-teopateo-ui-testing") {
            if ProcessInfo.processInfo.arguments.contains("-teopateo-ui-free-subscription") {
                return SubscriptionStore(
                    refreshOnLaunch: false,
                    initialEntitlement: .free,
                    entitlementProofStore: entitlementProofStore
                )
            }

            let now = Date()
            return SubscriptionStore(
                refreshOnLaunch: false,
                initialEntitlement: .premium(PremiumEntitlement(
                    plan: .yearly,
                    productID: SubscriptionPlan.yearlyProductID,
                    originalTransactionID: 1,
                    transactionID: 1,
                    purchaseDate: now,
                    expirationDate: now.addingTimeInterval(60 * 60 * 24 * 365),
                    isUsingIntroductoryOffer: false,
                    renewalState: .active,
                    willAutoRenew: true
                )),
                entitlementProofStore: entitlementProofStore
            )
        }
        #endif

        return SubscriptionStore(
            refreshOnLaunch: true,
            initialEntitlement: .loading,
            entitlementProofStore: entitlementProofStore
        )
    }

    #if DEBUG
    private static func makeUITestStore() -> TeoPateoStore {
        do {
            let repository = try makeUITestRepository()
            try seedUITestDataIfNeeded(repository)
            let store = TeoPateoStore(
                repository: repository,
                notificationScheduler: UITestNotificationScheduler(),
                coachClient: UITestCoachClient(),
                now: { makeUITestNow() }
            )
            if let selectedTabName = ProcessInfo.processInfo.environment["TEOPATEO_UI_TEST_SELECTED_TAB"],
               let selectedTab = AppTab(rawValue: selectedTabName) {
                store.selectedTab = selectedTab
            }
            return store
        } catch {
            return TeoPateoStore()
        }
    }

    private static func makeUITestRepository() throws -> SQLiteTeoPateoRepository {
        let environment = ProcessInfo.processInfo.environment
        let databaseName = environment["TEOPATEO_UI_TEST_DATABASE_NAME"] ?? UUID().uuidString
        let databaseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(databaseName)
            .appendingPathExtension("sqlite")
        if !ProcessInfo.processInfo.arguments.contains("-teopateo-ui-keep-database") {
            try? FileManager.default.removeItem(at: databaseURL)
        }
        return try SQLiteTeoPateoRepository(databaseURL: databaseURL)
    }

    private static func makeUITestNow() -> Date {
        let environment = ProcessInfo.processInfo.environment
        if let value = environment["TEOPATEO_UI_TEST_NOW"],
           let date = ISO8601DateFormatter().date(from: value) {
            return date
        }
        return Date()
    }

    private static func seedUITestDataIfNeeded(_ repository: SQLiteTeoPateoRepository) throws {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-teopateo-ui-keep-database"), try repository.fetchAppSettings()?.onboardingCompleted == true { return }
        guard arguments.contains("-teopateo-ui-seed-completed") else {
            return
        }

        let calendar = Calendar.current
        let now = makeUITestNow()
        let quitDate = calendar.date(byAdding: .day, value: 7, to: now) ?? now
        let plan = QuitPlan(
            quitDate: quitDate,
            quitMode: "Taper",
            nextBestAction: "Drink cold water before your morning coffee.",
            triggerRules: [
                TriggerRule(trigger: "After coffee", action: "Drink cold water first."),
                TriggerRule(trigger: "After dinner", action: "Brush teeth before leaving the table.")
            ],
            medicationNote: "",
            baselineCigarettesPerDay: 10,
            costPerPack: 12,
            cigarettesPerPack: 20,
            taperTargetCigarettesPerDay: 8,
            taperReductionStep: 2,
            taperReductionIntervalDays: 3,
            attemptStartedAt: now,
            createdAt: now,
            updatedAt: now
        )

        try repository.saveQuitPlan(plan)
        try repository.saveAppSettings(AppSettings(onboardingCompleted: true, updatedAt: now))
        try repository.replaceUserReasons([
            UserReason(
                text: "I want mornings without chest tightness.",
                sortOrder: 0,
                isPrimary: true,
                createdAt: now,
                updatedAt: now
            )
        ])
        try repository.replaceReplacementActivities(ReplacementActivity.cravingDefaults() + [
            ReplacementActivity(
                title: "Drink cold water",
                instruction: "Finish one full glass before deciding anything.",
                category: .sensory,
                linkedTrigger: "Coffee",
                createdAt: now,
                updatedAt: now
            ),
            ReplacementActivity(
                title: "Walk one block",
                instruction: "Move until the urge drops.",
                category: .movement,
                linkedTrigger: "Work stress",
                createdAt: now,
                updatedAt: now
            )
        ])

        if arguments.contains("-teopateo-ui-seed-plan-week") {
            try seedUITestPlanWeek(repository, now: now, calendar: calendar)
        }

        if arguments.contains("-teopateo-ui-seed-insights") {
            let moments = [(-6, 9, "After coffee"), (-5, 9, "After coffee"),
                           (-5, 18, "After dinner"), (-4, 17, "Work stress"),
                           (-3, 9, "After coffee"), (-3, 10, "After coffee"),
                           (-3, 20, "Work stress"), (-1, 9, "After coffee"),
                           (-1, 17, "Work stress"), (-1, 20, "After dinner"),
                           (0, 9, "After coffee"), (-12, 18, "After dinner")]
            for (offset, hour, trigger) in moments {
                let day = calendar.date(byAdding: .day, value: offset, to: now) ?? now
                let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
                try repository.saveCravingEvent(CravingEvent(
                    startedAt: start,
                    completedAt: start.addingTimeInterval(600),
                    durationSeconds: 600,
                    selectedTriggers: [trigger],
                    outcome: .completedWithoutSmoking,
                    initialIntensity: 7,
                    finalIntensity: 3,
                    reflectionNote: "A short pause helped.",
                    createdAt: start,
                    updatedAt: start
                ))
            }
        }

        if arguments.contains("-teopateo-ui-seed-history") {
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
            try repository.saveDailyCheckIn(DailyCheckIn(
                date: yesterday,
                mood: 5,
                stress: 8,
                confidence: 4,
                smokedToday: true,
                cigarettesSmoked: 1,
                taperTargetCigarettes: 8,
                stayedWithinTaperTarget: true,
                slipNote: "Dinner was the cue.",
                createdAt: yesterday,
                updatedAt: yesterday
            ))
            try repository.saveCravingEvent(CravingEvent(
                startedAt: yesterday,
                completedAt: yesterday.addingTimeInterval(600),
                durationSeconds: 600,
                selectedTriggers: ["After dinner"],
                outcome: .completedWithoutSmoking,
                initialIntensity: 8,
                finalIntensity: 3,
                reflectionNote: "Water helped.",
                createdAt: yesterday,
                updatedAt: yesterday
            ))
            try repository.saveSlipEvent(SlipEvent(
                occurredAt: now,
                cigarettesSmoked: 2,
                selectedTriggers: ["After dinner"],
                mood: 4,
                stress: 8,
                context: "Dinner",
                note: "Went outside after dinner.",
                recoveryAction: "Brush teeth before leaving the table.",
                createdAt: now,
                updatedAt: now
            ))
        }
    }

    private static func seedUITestPlanWeek(
        _ repository: SQLiteTeoPateoRepository,
        now: Date,
        calendar: Calendar
    ) throws {
        let weekStart = mondayWeekStart(containing: now, calendar: calendar)
        let dailyResults = [
            (offset: 0, cigarettes: 4, note: ""),
            (offset: 1, cigarettes: 5, note: "One over target."),
            (offset: 2, cigarettes: 7, note: "Above target.")
        ]

        for result in dailyResults {
            guard let date = calendar.date(byAdding: .day, value: result.offset, to: weekStart) else {
                continue
            }

            try repository.saveDailyCheckIn(DailyCheckIn(
                date: date,
                mood: 7,
                stress: 5,
                confidence: 8,
                smokedToday: true,
                cigarettesSmoked: result.cigarettes,
                taperTargetCigarettes: 4,
                stayedWithinTaperTarget: result.cigarettes <= 4,
                slipNote: result.note,
                createdAt: date,
                updatedAt: date
            ))
        }
    }

    private static func mondayWeekStart(containing date: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        let daysSinceMonday = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -daysSinceMonday, to: day) ?? day
    }
    #endif
}

#if DEBUG
private final class UITestNotificationScheduler: NotificationScheduling {
    private var status: NotificationPermissionStatus {
        NotificationPermissionStatus(
            rawValue: ProcessInfo.processInfo.environment["TEOPATEO_UI_TEST_NOTIFICATION_STATUS"] ?? "authorized"
        ) ?? .authorized
    }

    func currentAuthorizationStatus(
        completion: @escaping (NotificationPermissionStatus) -> Void
    ) {
        completion(status)
    }

    func requestAuthorization(
        completion: @escaping (Result<NotificationPermissionStatus, Error>) -> Void
    ) {
        completion(.success(status))
    }

    func replaceScheduledNotifications(
        with items: [NotificationScheduleItem],
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        completion(.success(()))
    }

    func cancelScheduledNotifications(
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        completion(.success(()))
    }
}

private struct UITestCoachClient: CoachResponding {
    func reply(to request: CoachRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield("Name the trigger, start one 10-minute substitute, and decide who gets the alert if the urge spikes.")
            continuation.finish()
        }
    }
}
#endif
