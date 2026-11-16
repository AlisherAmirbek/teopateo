import XCTest

final class TeoPateoUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    func testOnboardingCreatesPlanAndDismissesToToday() {
        launchApp(seedCompleted: false, freeSubscription: true)

        // Chapter 1: name (with the medical boundary), path, amount, reason.
        XCTAssertTrue(app.staticTexts["What should I call you?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["TeoPateo is quit support, not medical care."].waitForExistence(timeout: 3))
        let nicknameField = app.textFields["onboarding-nickname-field"]
        XCTAssertTrue(nicknameField.waitForExistence(timeout: 3))
        nicknameField.tap()
        nicknameField.typeText("Alex")
        app.staticTexts["What should I call you?"].tap()
        tapOnboardingNextAndWaitFor("Where are you on the path?")

        // Single-choice pages move on by themselves.
        tapOnboardingChoiceAndWaitFor("Ready to quit", next: "How many on a usual day?", autoAdvances: true)
        XCTAssertTrue(app.sliders["onboarding-amount-slider"].waitForExistence(timeout: 3))
        tapOnboardingNextAndWaitFor("What's pulling you to quit?")
        tapOnboardingChoiceAndWaitFor("My health", next: "Let's take them back", nextIsButton: true)

        // Cost → shift → chapter 2.
        tapOnboardingInterludeAndWaitFor("Here's the shift we're going for, Alex")
        tapOnboardingInterludeAndWaitFor("When do cravings hit hardest?")

        // Chapter 2: times (required) → wave → places and feelings (optional) → relate → swaps → covered.
        selectOnboardingTag("After coffee")
        tapOnboardingNextAndWaitFor("A craving is a wave, not a wall.")
        tapOnboardingInterludeAndWaitFor("Where do cravings find you?")
        tapOnboardingNextAndWaitFor("Which feelings set them off?")
        selectOnboardingTag("Stress")
        app.buttons["onboarding-next-button"].tap()
        // Relate deck: five statements, answered one card at a time.
        for card in 1...5 {
            XCTAssertTrue(app.staticTexts["Statement \(card) of 5"].waitForExistence(timeout: 5), "Expected relate card \(card)")
            tapWhenVisible(app.buttons[card.isMultiple(of: 2) ? "onboarding-relate-no" : "onboarding-relate-yes"])
        }
        XCTAssertTrue(app.staticTexts["What could you do instead?"].waitForExistence(timeout: 5))
        selectOnboardingTag("Drink water")
        tapOnboardingNextAndWaitFor("I'll be ready for these, Alex")
        tapOnboardingInterludeAndWaitFor("When's your quit day?")

        // Chapter 3: quit day, approach, confidence → building → ready plan.
        tapOnboardingChoiceAndWaitFor("Help me choose", next: "How do you want to quit?", autoAdvances: true)
        tapOnboardingChoiceAndWaitFor("Cold turkey", next: "How confident do you feel?", autoAdvances: true)
        tapWhenVisible(app.buttons["onboarding-confidence-8"])
        app.buttons["onboarding-next-button"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["onboarding-building"].waitForExistence(timeout: 5), "Expected the building screen")
        XCTAssertTrue(app.staticTexts["Your plan is ready, Alex."].waitForExistence(timeout: 10), "Expected the plan after building")

        // Create my plan → cheer → sign the pact → voluntary offer → Today.
        app.buttons["onboarding-next-button"].tap()
        XCTAssertTrue(app.staticTexts["Let's make a pact."].waitForExistence(timeout: 8), "Expected the pact")
        let commit = app.buttons["onboarding-pledge-commit"]
        XCTAssertTrue(commit.waitForExistence(timeout: 3))
        XCTAssertFalse(commit.isEnabled, "Confirm stays locked until the pact is signed")
        let pad = app.descendants(matching: .any)["onboarding-signature-pad"]
        XCTAssertTrue(pad.waitForExistence(timeout: 3))
        pad.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.55))
            .press(forDuration: 0.05, thenDragTo: pad.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4)))
        XCTAssertTrue(waitUntil(timeout: 3) { commit.isEnabled }, "Expected Confirm to unlock after signing")
        commit.tap()

        XCTAssertTrue(app.staticTexts["Choose the support that fits your quit."].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["onboarding-purchase-yearly-button"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["onboarding-purchase-monthly-button"].waitForExistence(timeout: 3))
        app.buttons["onboarding-continue-free-button"].tap()

        XCTAssertTrue(app.buttons["start-rescue-button"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["continue-setup-button"].exists)
    }

    func testTodayShowsPlanWeekAdherenceStrip() {
        launchApp(seedPlanWeek: true)

        XCTAssertTrue(element("plan-week-card").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["May 2026"].waitForExistence(timeout: 3))

        let achieved = firstElement("plan-week-day-achieved")
        let slightMiss = firstElement("plan-week-day-slight-miss")
        let missed = firstElement("plan-week-day-missed")
        let notLogged = firstElement("plan-week-day-not-logged")

        XCTAssertTrue(achieved.waitForExistence(timeout: 3))
        XCTAssertTrue(slightMiss.waitForExistence(timeout: 3))
        XCTAssertTrue(missed.waitForExistence(timeout: 3))
        XCTAssertTrue(notLogged.waitForExistence(timeout: 3))
        XCTAssertTrue(achieved.label.contains("plan achieved"))
        XCTAssertTrue(slightMiss.label.contains("slightly missed plan"))
        XCTAssertTrue(missed.label.contains("missed plan"))
        XCTAssertTrue(notLogged.label.contains("not logged"))
    }

    func testTodayActionsOpenPlanAndInsightsWithLiveProgress() {
        launchApp()

        tapWhenVisible(app.buttons["today-next-step-button"])
        XCTAssertTrue(app.tabBars.buttons["Plan"].isSelected)

        app.tabBars.buttons["Today"].tap()
        let progress = app.buttons["today-progress-button"]
        tapWhenVisible(progress)
        XCTAssertTrue(app.tabBars.buttons["Insights"].isSelected)

        app.tabBars.buttons["Today"].tap()
        let summary = app.descendants(matching: .any)["today-progress-summary"]
        XCTAssertEqual(summary.value as? String, "0 days smoke-free. 0 cravings handled. $0 saved.")
        let patterns = app.buttons["today-patterns-button"]
        XCTAssertTrue(patterns.label.contains("Getting to know you"))
        tapWhenVisible(patterns)
        XCTAssertTrue(app.tabBars.buttons["Insights"].isSelected)

        launchApp(seedInsights: true)
        tapWhenVisible(app.buttons["today-progress-button"])
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue((app.descendants(matching: .any)["today-progress-summary"].value as? String)?.contains("12 cravings handled") == true)
        XCTAssertTrue(app.buttons["today-patterns-button"].label.contains("A time to prepare for"))
        XCTAssertTrue(app.buttons["start-rescue-button"].isHittable)
    }

    func testTodayActionsFitAtLargestTextSize() {
        launchApp()
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()

        let rescue = app.buttons["start-rescue-button"]
        XCTAssertTrue(rescue.waitForExistence(timeout: 5))
        let scroll = app.scrollViews.firstMatch
        for identifier in ["today-next-step-button", "today-progress-button", "today-patterns-button"] {
            let button = app.buttons[identifier]
            for _ in 0..<12 where !button.isHittable {
                let start = scroll.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: app.frame.midX, dy: (rescue.frame.minY - scroll.frame.minY) * 0.8))
                let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
                start.press(forDuration: 0.05, thenDragTo: end)
            }
            XCTAssertTrue(button.isHittable, identifier)
            XCTAssertGreaterThanOrEqual(button.frame.minX, app.frame.minX)
            XCTAssertLessThanOrEqual(button.frame.maxX, app.frame.maxX)
        }
        XCTAssertTrue(rescue.isHittable)
        XCTAssertLessThanOrEqual(rescue.frame.maxX, app.frame.maxX)
        captureAppStoreScreenshot(named: "today-largest-text")
    }

    func testCravingRescueTimerRecoveredFlowAndSave() {
        launchApp()
        app.buttons["start-rescue-button"].tap()
        let primary = app.buttons["craving-primary-action"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "custom-actions-breathe-ready")
        primary.tap()
        XCTAssertTrue(primary.label.contains("Pause here"))
        Thread.sleep(forTimeInterval: 4)
        captureAppStoreScreenshot(named: "custom-actions-breathe-open")
        primary.tap()
        XCTAssertTrue(primary.label.contains("Ready again?"))
        tapWhenVisible(app.buttons["I got through it"])
        let note = app.textFields["craving-note-field"]
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        note.tap(); note.typeText("A short pause helped")
        tapWhenVisible(app.buttons["craving-outcome-save-button"])
        XCTAssertTrue(app.buttons["start-rescue-button"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Craving saved as handled."].waitForExistence(timeout: 3))
    }

    func testCravingCustomActionsCreateEditHideDeleteUndoAndPersist() {
        launchApp(freeSubscription: true)
        app.buttons["start-rescue-button"].tap()
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["craving-manage-actions"])
        captureAppStoreScreenshot(named: "custom-actions-library")
        app.buttons["action-add"].tap()
        typeText("My stretch", intoTextField: "action-name")
        app.buttons["action-kind"].tap()
        app.buttons["Counter"].tap()
        captureAppStoreScreenshot(named: "custom-actions-editor")
        tapWhenVisible(app.buttons["action-new-close"])
        let edit = app.buttons["action-edit-My stretch"]
        // hold and drag the new action above its neighbour
        edit.press(forDuration: 0.8, thenDragTo: app.buttons["action-edit-Walk one block"])
        let toggle = app.buttons["action-toggle-My stretch"]
        tapWhenVisible(toggle)
        XCTAssertEqual(toggle.value as? String, "Off")
        toggle.tap()
        tapWhenVisible(edit)
        tapWhenVisible(app.buttons["action-remove"])
        XCTAssertFalse(edit.exists)
        tapWhenVisible(app.buttons["Undo"])
        XCTAssertTrue(edit.waitForExistence(timeout: 3))
        app.terminate()
        app.launchArguments += ["-teopateo-ui-keep-database"]
        app.launch()
        app.buttons["start-rescue-button"].tap()
        chooseCravingAction("My stretch")
        let primary = app.buttons["craving-primary-action"]
        for _ in 0..<5 { primary.tap() }
        XCTAssertTrue(primary.label.contains("Another way"))
        XCTAssertFalse(app.textFields["craving-note-field"].exists)
        primary.tap()
        chooseCravingActionFromMenu("Change the scene")
        primary.tap()
        XCTAssertTrue(primary.label.contains("Another way"))
        primary.tap()
        chooseCravingActionFromMenu("Take a slow sip")
        XCTAssertTrue(primary.label.contains("1:00"))
        captureAppStoreScreenshot(named: "custom-actions-water")
    }

    func testCravingCustomActionEditSavesWhenClosed() {
        launchApp(freeSubscription: true)
        app.buttons["start-rescue-button"].tap()
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["craving-manage-actions"])
        app.buttons["action-edit-Breathe"].tap()
        typeText(" draft", intoTextField: "action-name")
        app.buttons["action-edit-Breathe"].tap()
        XCTAssertTrue(app.buttons["action-edit-Breathe draft"].waitForExistence(timeout: 3))
    }

    func testCravingGuideSupportsLargestTextSize() {
        launchApp(freeSubscription: true)
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["start-rescue-button"].tap()
        let primary = app.buttons["craving-primary-action"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertTrue(primary.isHittable)
        captureAppStoreScreenshot(named: "custom-actions-largest-text")
        primary.tap()
        tapWhenVisible(app.buttons["craving-more-ways"])
        tapWhenVisible(app.buttons["craving-manage-actions"])
        // "Add action" ends the list, so at the largest text it is reached by scrolling
        let add = app.buttons["action-add"]
        for _ in 0..<8 where !(add.exists && add.isHittable) { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(add.isHittable)
        captureAppStoreScreenshot(named: "custom-actions-largest-library")
    }

    func testFreeRescuePauseKeepsTimeAcrossBackground() {
        launchApp(freeSubscription: true)
        app.buttons["start-rescue-button"].tap()
        let primary = app.buttons["craving-primary-action"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        primary.tap()
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        Thread.sleep(forTimeInterval: 1) // let the app-open animation finish so the tap lands
        primary.tap()
        XCTAssertTrue(primary.label.contains("Ready again?"))
        let paused = primary.label
        Thread.sleep(forTimeInterval: 2)
        XCTAssertEqual(primary.label, paused)
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["Go to today's check-in"])
        XCTAssertTrue(app.staticTexts["How are you feeling today?"].waitForExistence(timeout: 5))
    }

    func testCravingSupportPaywallReturnsToAction() {
        launchApp(freeSubscription: true)
        app.buttons["start-rescue-button"].tap()
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["More guided support"])
        XCTAssertTrue(app.buttons["premium-paywall-close-button"].waitForExistence(timeout: 5))
        app.buttons["premium-paywall-close-button"].tap()
        XCTAssertTrue(app.buttons["craving-primary-action"].waitForExistence(timeout: 5))
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["Reach out to someone"])
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["craving-primary-action"].waitForExistence(timeout: 5))
    }

    func testCravingAllHiddenActionsCanBeRestored() {
        launchApp(freeSubscription: true)
        app.buttons["start-rescue-button"].tap()
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["craving-manage-actions"])
        for title in ["Breathe", "Change the scene", "Keep your hands busy", "Look around", "Take a slow sip", "Drink cold water", "Walk one block"] {
            tapWhenVisible(app.buttons["action-toggle-\(title)"])
        }
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["Choose your actions."].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "custom-actions-empty")
        app.buttons["craving-primary-action"].tap()
        tapWhenVisible(app.buttons["action-toggle-Breathe"])
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["craving-primary-action"].label.contains("Let's begin"))
    }

    func testCravingActionsDarkAppearance() {
        launchApp(freeSubscription: true)
        app.terminate()
        app.launchArguments += ["-teopateo-ui-dark"]
        app.launch()
        app.buttons["start-rescue-button"].tap()
        XCTAssertTrue(app.buttons["craving-primary-action"].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "custom-actions-dark")
        app.buttons["craving-more-ways"].tap()
        tapWhenVisible(app.buttons["craving-manage-actions"])
        captureAppStoreScreenshot(named: "custom-actions-dark-library")
    }

    func testCheckInRecordsSlip() {
        launchApp()

        app.tabBars.buttons["Check-in"].tap()
        XCTAssertTrue(app.staticTexts["How are you feeling today?"].waitForExistence(timeout: 5))
        advanceCheckInRatings()

        XCTAssertTrue(app.buttons["checkin-choice-I smoked"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.sliders.count, 0)
        XCTAssertFalse(app.buttons["checkin-next-button"].isEnabled)
        app.buttons["checkin-choice-I smoked"].tap()
        XCTAssertFalse(app.steppers["checkin-cigarette-count"].exists)
        app.buttons["checkin-next-button"].tap()

        XCTAssertTrue(app.steppers["checkin-cigarette-count"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.textFields["checkin-slip-context-field"].exists)
        app.buttons["checkin-next-button"].tap()

        XCTAssertTrue(app.buttons["checkin-save-button"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.textFields["checkin-slip-context-field"].exists)
        tapWhenVisible(app.buttons["checkin-add-context-button"])
        XCTAssertTrue(app.buttons["checkin-skip-button"].waitForExistence(timeout: 3))
        app.buttons["checkin-skip-button"].tap()

        let context = app.textFields["checkin-slip-context-field"]
        XCTAssertTrue(context.waitForExistence(timeout: 3))
        XCTAssertFalse(element("checkin-slip-note-editor").exists)
        typeText("Lunch break", intoTextField: "checkin-slip-context-field")
        tapWhenVisible(app.buttons["checkin-next-button"])

        let note = element("checkin-slip-note-editor")
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        XCTAssertFalse(context.exists)
        note.tap()
        note.typeText("Stress after lunch")
        tapWhenVisible(app.buttons["checkin-next-button"])

        XCTAssertTrue(app.textFields["checkin-recovery-action-field"].waitForExistence(timeout: 3))
        XCTAssertFalse(note.exists)
        app.buttons["checkin-skip-button"].tap()
        tapWhenVisible(app.buttons["checkin-save-button"])
        XCTAssertTrue(app.staticTexts["Thanks for checking in."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["checkin-save-button"].exists)

        tapWhenVisible(app.buttons["checkin-edit-button"])
        advanceCheckInRatings()
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(app.steppers["checkin-cigarette-count"].waitForExistence(timeout: 3))
        app.buttons["checkin-next-button"].tap()
        tapWhenVisible(app.buttons["checkin-add-context-button"])
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(context.waitForExistence(timeout: 3))
        XCTAssertEqual(context.value as? String, "Lunch break")
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        XCTAssertEqual(note.value as? String, "Stress after lunch")
    }

    func testCheckInNoSmokePreservesAnswersThroughBackAndEdit() {
        launchApp()

        app.tabBars.buttons["Check-in"].tap()
        assertCheckInRating("Mood")
        let rating = app.sliders["checkin-rating-slider"]
        XCTAssertEqual(rating.normalizedSliderPosition, 0.5, accuracy: 0.01)
        captureAppStoreScreenshot(named: "checkin-centered-five")
        rating.adjust(toNormalizedSliderPosition: 0.8)
        let mood = rating.value as? String
        XCTAssertNotNil(mood)
        app.buttons["checkin-next-button"].tap()

        assertCheckInRating("Stress")
        rating.adjust(toNormalizedSliderPosition: 0.2)
        let stress = rating.value as? String
        XCTAssertNotNil(stress)
        app.buttons["checkin-back-button"].tap()
        assertCheckInRating("Mood")
        XCTAssertEqual(rating.value as? String, mood)
        app.buttons["checkin-next-button"].tap()
        assertCheckInRating("Stress")
        XCTAssertEqual(rating.value as? String, stress)
        app.buttons["checkin-next-button"].tap()
        assertCheckInRating("Confidence")
        app.buttons["checkin-next-button"].tap()

        XCTAssertTrue(app.buttons["checkin-choice-I smoked"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["checkin-next-button"].isEnabled)
        app.buttons["checkin-choice-I smoked"].tap()
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(app.steppers["checkin-cigarette-count"].waitForExistence(timeout: 3))
        app.buttons["checkin-back-button"].tap()

        let noSmoke = app.buttons["checkin-choice-No smoke"]
        XCTAssertTrue(noSmoke.waitForExistence(timeout: 3))
        noSmoke.tap()
        XCTAssertFalse(app.buttons["checkin-save-button"].exists)
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(app.buttons["checkin-save-button"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.steppers["checkin-cigarette-count"].exists)
        XCTAssertFalse(app.buttons["checkin-add-context-button"].exists)
        tapWhenVisible(app.buttons["checkin-save-button"])
        XCTAssertTrue(app.staticTexts["Thanks for checking in."].waitForExistence(timeout: 5))

        tapWhenVisible(app.buttons["checkin-edit-button"])
        assertCheckInRating("Mood")
        XCTAssertEqual(rating.value as? String, mood)
        app.buttons["checkin-next-button"].tap()
        assertCheckInRating("Stress")
        XCTAssertEqual(rating.value as? String, stress)
        app.buttons["checkin-next-button"].tap()
        assertCheckInRating("Confidence")
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(noSmoke.waitForExistence(timeout: 3))
        XCTAssertTrue(noSmoke.isSelected)
        app.buttons["checkin-next-button"].tap()
        XCTAssertTrue(app.buttons["checkin-save-button"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.steppers["checkin-cigarette-count"].exists)
        XCTAssertFalse(app.buttons["checkin-add-context-button"].exists)
    }

    func testCheckInSupportsLargestTextSize() {
        launchApp(selectedTab: "Check-in")
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()

        assertCheckInRating("Mood")
        let rating = app.sliders["checkin-rating-slider"]
        for _ in 0..<6 where !rating.isHittable {
            app.scrollViews["checkin-scroll-view"].swipeUp()
        }
        XCTAssertTrue(rating.isHittable)
        rating.adjust(toNormalizedSliderPosition: 0.7)
        XCTAssertTrue(app.buttons["checkin-next-button"].isHittable)
        app.buttons["checkin-next-button"].tap()
        assertCheckInRating("Stress")
        XCTAssertTrue(app.buttons["checkin-back-button"].isHittable)
    }

    func testInsightsExploresDaysPatternsAndNextStep() {
        launchApp(seedInsights: true, selectedTab: "Insights")
        let count = app.staticTexts["insights-craving-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, "11")
        captureAppStoreScreenshot(named: "insights-overview")

        app.buttons["insights-day-5"].tap()
        XCTAssertEqual(count.label, "3")
        app.buttons["insights-day-history-button"].tap()
        let dayEntries = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "history-row-Craving-"))
        XCTAssertTrue(dayEntries.firstMatch.waitForExistence(timeout: 3))
        XCTAssertEqual(dayEntries.count, 3)
        captureAppStoreScreenshot(named: "insights-day-story")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertEqual(count.label, "3")
        app.buttons["insights-day-5"].tap()
        XCTAssertEqual(count.label, "11")

        tapWhenVisible(app.buttons["insights-patterns-button"])
        XCTAssertTrue(app.navigationBars["Your patterns"].waitForExistence(timeout: 3))
        app.segmentedControls.buttons["Times"].tap()
        XCTAssertTrue(app.segmentedControls.buttons["Times"].isSelected)
        captureAppStoreScreenshot(named: "insights-times")
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        edge.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        XCTAssertTrue(count.waitForExistence(timeout: 3))

        tapWhenVisible(app.buttons["insights-next-step-button"])
        XCTAssertTrue(app.navigationBars["Next step"].waitForExistence(timeout: 3))
        captureAppStoreScreenshot(named: "insights-next-step")
        let apply = app.buttons["insights-apply-suggestion-button"]
        tapWhenVisible(apply.exists ? apply : app.buttons["insights-open-plan-button"])
        XCTAssertTrue(app.tabBars.buttons["Plan"].isSelected)
        app.tabBars.buttons["Insights"].tap()
        XCTAssertTrue(app.navigationBars["Next step"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tapWhenVisible(app.buttons["insights-progress-button"])
        XCTAssertTrue(app.navigationBars["Your progress"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["12 of 12"].exists)
        captureAppStoreScreenshot(named: "insights-progress")
        tapWhenVisible(app.buttons["insights-calendar-day-15"])
        XCTAssertTrue(dayEntries.firstMatch.waitForExistence(timeout: 3))
        XCTAssertEqual(dayEntries.count, 1)
        captureAppStoreScreenshot(named: "insights-older-day")
    }

    func testInsightsEmptyStateLeadsToCheckIn() {
        launchApp(selectedTab: "Insights")
        XCTAssertTrue(app.staticTexts["Your story is just starting."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["insights-craving-count"].label, "0")
        XCTAssertFalse(app.buttons["insights-patterns-button"].exists)
        captureAppStoreScreenshot(named: "insights-empty")
        tapWhenVisible(app.buttons["insights-check-in-button"])
        XCTAssertTrue(app.tabBars.buttons["Check-in"].isSelected)
    }

    func testInsightsSupportsLargestTextSize() {
        launchApp(seedInsights: true, selectedTab: "Insights")
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        tapWhenVisible(app.buttons["insights-day-5"])
        XCTAssertEqual(app.staticTexts["insights-craving-count"].label, "3")
        captureAppStoreScreenshot(named: "insights-largest-text")
        tapWhenVisible(app.buttons["insights-patterns-button"])
        XCTAssertTrue(app.navigationBars["Your patterns"].waitForExistence(timeout: 3))
        tapWhenVisible(app.segmentedControls.buttons["Times"])
        XCTAssertTrue(app.segmentedControls.buttons["Times"].isSelected)
        captureAppStoreScreenshot(named: "insights-patterns-largest-text")
    }

    func testHistoryDetailEditDelete() {
        launchApp(seedHistory: true)

        app.tabBars.buttons["Insights"].tap()
        XCTAssertTrue(app.staticTexts["insights-period-label"].waitForExistence(timeout: 5))
        openHistory()
        openSlipDetail()

        app.buttons["history-edit-save-notes-button"].tap()
        let historyNote = element("history-note-editor")
        XCTAssertTrue(historyNote.waitForExistence(timeout: 3))
        historyNote.tap()
        historyNote.typeText(" Updated")
        app.buttons["history-edit-save-notes-button"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Updated")).firstMatch.waitForExistence(timeout: 3))

        app.buttons["history-delete-record-button"].tap()
        XCTAssertTrue(app.alerts.buttons["Delete"].waitForExistence(timeout: 3))
        app.alerts.buttons["Delete"].tap()
        XCTAssertFalse(app.buttons["history-row-Slip-Slip: 2 cigarettes"].waitForExistence(timeout: 2))
    }

    func testPlanEditingAddsRuleReasonAndActivity() {
        launchApp()

        app.tabBars.buttons["Plan"].tap()
        XCTAssertTrue(app.staticTexts["Your plan."].waitForExistence(timeout: 5))

        tapWhenVisible(app.buttons["plan-triggers-button"])
        tapWhenVisible(app.buttons["plan-add-trigger-rule-button"])
        typeText("Lunch break", intoTextField: "plan-trigger-field")
        typeText("Walk outside first", intoTextField: "plan-action-field")
        app.buttons["trigger-new-close"].tap()
        XCTAssertTrue(app.staticTexts["Lunch break"].waitForExistence(timeout: 3))
        closePlanSheet()
        tapWhenVisible(app.buttons["plan-reasons-button"])
        XCTAssertTrue(app.buttons["motivation-vault-button"].waitForExistence(timeout: 3))
        tapWhenVisible(app.buttons["plan-add-reason-button"])
        typeText("I want steady energy", intoTextField: "plan-reason-field")
        app.buttons["plan-sheet-save-button"].tap()
        XCTAssertTrue(app.staticTexts["I want steady energy"].waitForExistence(timeout: 3))
        closePlanSheet()
        tapWhenVisible(app.buttons["plan-alternatives-button"])
        tapWhenVisible(app.buttons["action-add"])
        typeText("Stretch reset", intoTextField: "action-name")
        app.buttons["action-new-close"].tap()
        XCTAssertTrue(app.staticTexts["Stretch reset"].waitForExistence(timeout: 3))
    }

    func testPlanTriggerEditSavesWhenClosedAndPageSurvivesTabs() {
        launchApp(selectedTab: "Plan")
        tapWhenVisible(app.buttons["plan-triggers-button"])
        tapWhenVisible(app.buttons["trigger-edit-After coffee"])
        typeText(" with lunch", intoTextField: "plan-trigger-field")
        app.buttons["trigger-edit-After coffee"].tap()
        XCTAssertTrue(app.buttons["trigger-edit-After coffee with lunch"].waitForExistence(timeout: 3))

        app.tabBars.buttons["Today"].tap()
        app.tabBars.buttons["Plan"].tap()
        XCTAssertTrue(app.buttons["trigger-edit-After coffee with lunch"].waitForExistence(timeout: 3))
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(app.buttons["plan-add-trigger-rule-button"].waitForExistence(timeout: 3))
        closePlanSheet()
    }

    func testDynamicInteractionWalkthrough() {
        launchApp(seedHistory: true)
        app.buttons["teo-mascot"].tap()
        captureAppStoreScreenshot(named: "motion-01-home")
        app.tabBars.buttons["Plan"].tap()
        captureAppStoreScreenshot(named: "motion-02-plan")
        tapWhenVisible(app.buttons["plan-triggers-button"])
        captureAppStoreScreenshot(named: "motion-03-triggers")
        closePlanSheet()
        app.tabBars.buttons["Check-in"].tap()
        // Seeded history has no check-in for today.
        if app.buttons["checkin-edit-button"].exists { app.buttons["checkin-edit-button"].tap() }
        captureAppStoreScreenshot(named: "motion-04-checkin")
        app.sliders["checkin-rating-slider"].adjust(toNormalizedSliderPosition: 0.8)
        app.buttons["checkin-next-button"].tap()
        app.buttons["checkin-back-button"].tap()
        XCTAssertTrue(app.staticTexts["How are you feeling today?"].waitForExistence(timeout: 3))
        app.tabBars.buttons["Coach"].tap()
        captureAppStoreScreenshot(named: "motion-05-coach")
        app.textFields["coach-input-field"].tap()
        app.textFields["coach-input-field"].typeText("A small step for after coffee")
        captureAppStoreScreenshot(named: "motion-06-coach-keyboard")
        app.buttons["coach-send-button"].tap()
        if app.buttons["coach-consent-allow-button"].waitForExistence(timeout: 3) {
            app.buttons["coach-consent-allow-button"].tap()
        }
        XCTAssertTrue(app.staticTexts["A small step for after coffee"].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "motion-07-coach-reply")
        app.tabBars.buttons["Today"].tap()
        app.buttons["start-rescue-button"].tap()
        tapWhenVisible(app.buttons["I smoked"])
        app.buttons["craving-back-button"].tap()
        XCTAssertTrue(app.buttons["craving-primary-action"].waitForExistence(timeout: 3))
        tapWhenVisible(app.buttons["I got through it"])
        captureAppStoreScreenshot(named: "motion-08-rescue-recovered")
        tapWhenVisible(app.buttons["craving-outcome-save-button"])
        XCTAssertTrue(app.buttons["start-rescue-button"].waitForExistence(timeout: 5))
    }

    func testPlanFeaturedResponseFollowsEnabledRules() {
        launchApp(selectedTab: "Plan")

        XCTAssertTrue(app.staticTexts["After coffee"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Drink cold water first."].exists)
        XCTAssertFalse(app.staticTexts["After dinner"].exists)
        tapWhenVisible(app.buttons["plan-featured-response-button"])
        XCTAssertTrue(app.textFields["plan-trigger-field"].waitForExistence(timeout: 3))  // the pencil opens that rule's editor
        tapWhenVisible(app.buttons["trigger-edit-After coffee"])  // close the editor to reach its switch
        tapWhenVisible(app.buttons["trigger-toggle-After coffee"])
        closePlanSheet()

        XCTAssertTrue(app.staticTexts["After dinner"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Brush teeth before leaving the table."].exists)
        XCTAssertFalse(app.staticTexts["After coffee"].exists)
        tapWhenVisible(app.buttons["plan-triggers-button"])
        tapWhenVisible(app.buttons["trigger-toggle-After dinner"])
        closePlanSheet()

        XCTAssertTrue(app.staticTexts["Choose a moment to prepare for."].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["After coffee"].exists)
        XCTAssertFalse(app.staticTexts["After dinner"].exists)
        tapWhenVisible(app.buttons["plan-triggers-button"])
        XCTAssertTrue(app.staticTexts["After coffee"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["After dinner"].exists)
    }

    func testPlanSettingsKeepsGoalRemindersAndSubscriptionReachable() {
        launchApp(selectedTab: "Plan")

        openPlanSettings()
        XCTAssertTrue(app.buttons["plan-profile-button"].exists)
        XCTAssertTrue(app.buttons["plan-privacy-button"].exists)
        tapWhenVisible(app.buttons["plan-goal-button"])
        XCTAssertTrue(app.staticTexts["Quit date"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["plan-notification-settings-button"].waitForExistence(timeout: 3))
        tapWhenVisible(app.buttons["plan-notification-settings-button"])
        XCTAssertTrue(app.staticTexts["Notifications allowed"].waitForExistence(timeout: 3))
        app.buttons["notification-close-button"].tap()
        XCTAssertTrue(app.buttons["plan-subscription-button"].waitForExistence(timeout: 3))
        tapWhenVisible(app.buttons["plan-subscription-button"])
        XCTAssertTrue(app.buttons["manage-subscription-button"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["subscription-card-restore-button"].exists)
        closePlanSheet()
    }

    func testFreePlanPaywallsDismissAndReasonsRemainEditable() {
        launchApp(freeSubscription: true)

        app.tabBars.buttons["Plan"].tap()
        tapWhenVisible(app.buttons["plan-reasons-button"])
        XCTAssertTrue(app.buttons["plan-add-reason-button"].waitForExistence(timeout: 3))
        tapWhenVisible(app.buttons["motivation-vault-button"])
        XCTAssertTrue(app.staticTexts["Stay supported through cravings, slips, and restarts."].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "plan-paywall-close")
        app.buttons["premium-paywall-close-button"].tap()
        tapWhenVisible(app.buttons["plan-add-reason-button"])
        typeText("I want to breathe more easily", intoTextField: "plan-reason-field")
        app.buttons["plan-sheet-save-button"].tap()
        XCTAssertTrue(app.staticTexts["I want to breathe more easily"].waitForExistence(timeout: 3))
        closePlanSheet()

        openPlanSettings()
        tapWhenVisible(app.buttons["plan-subscription-button"])
        tapWhenVisible(app.buttons["open-premium-paywall-button"])
        XCTAssertTrue(app.staticTexts["Stay supported through cravings, slips, and restarts."].waitForExistence(timeout: 5))
        app.buttons["premium-paywall-close-button"].tap()
        XCTAssertTrue(app.buttons["open-premium-paywall-button"].waitForExistence(timeout: 3))
        closePlanSheet()
        XCTAssertTrue(app.buttons["plan-reasons-button"].isHittable)
    }

    func testNotificationSettingsToggleBuildsSchedulePreview() {
        launchApp()

        app.buttons["notifications-button"].tap()
        XCTAssertTrue(app.staticTexts["Notifications allowed"].waitForExistence(timeout: 5))

        let morningToggle = app.switches["notification-morning_plan-toggle"]
        XCTAssertTrue(morningToggle.waitForExistence(timeout: 3))
        morningToggle.tap()
        XCTAssertTrue(app.staticTexts["Review today's quit plan"].waitForExistence(timeout: 3))

        app.buttons["notification-close-button"].tap()
        XCTAssertTrue(app.buttons["start-rescue-button"].waitForExistence(timeout: 3))
    }

    func testCoachPromptAndTypedMessageFlow() {
        launchApp()

        app.tabBars.buttons["Coach"].tap()
        XCTAssertTrue(app.staticTexts["Talk it through."].waitForExistence(timeout: 5))

        tapWhenVisible(app.buttons["coach-prompt-I want to smoke now"])
        XCTAssertTrue(app.staticTexts["Allow AI coach replies?"].waitForExistence(timeout: 3))
        app.buttons["coach-consent-allow-button"].tap()
        XCTAssertTrue(app.staticTexts["I want to smoke now. Help me get through the next 10 minutes."].waitForExistence(timeout: 3))
        XCTAssertTrue(element("coach-ai-generated-label").waitForExistence(timeout: 3))
        let reportButton = app.buttons["coach-report-unsafe-reply-button"].firstMatch
        tapWhenVisible(reportButton)
        XCTAssertTrue(app.staticTexts["Coach reply marked for review. Use 988, 911, or a trusted person now if safety feels urgent."].waitForExistence(timeout: 3))

        let input = app.textFields["coach-input-field"]
        tapWhenVisible(input)
        input.typeText("Coffee craving")
        captureAppStoreScreenshot(named: "coach-composer-keyboard")
        app.buttons["coach-send-button"].tap()

        XCTAssertTrue(app.staticTexts["Coffee craving"].waitForExistence(timeout: 3))
    }

    func testCoachComposerStaysReachableWhileReadingHistory() {
        launchApp(selectedTab: "Coach")
        tapWhenVisible(app.buttons["coach-prompt-I want to smoke now"])
        app.buttons["coach-consent-allow-button"].tap()
        let input = app.textFields["coach-input-field"]
        let send = app.buttons["coach-send-button"]
        for index in 1...5 {
            input.tap()
            input.typeText("Coffee moment \(index). I want to make a plan for the break after lunch when I usually go outside to smoke.")
            XCTAssertTrue(waitUntil(timeout: 5) { send.isEnabled })
            send.tap()
            XCTAssertTrue(waitUntil(timeout: 5) { input.value as? String == "Tell Teo what's going on…" || !send.isEnabled })
        }
        let conversation = app.scrollViews["coach-scroll-view"]
        conversation.swipeDown()
        conversation.swipeDown()
        XCTAssertTrue(app.buttons["coach-latest-button"].waitForExistence(timeout: 3))
        XCTAssertTrue(input.isHittable)
        captureAppStoreScreenshot(named: "coach-reading-history")
        app.buttons["coach-latest-button"].tap()
        XCTAssertTrue(waitUntil(timeout: 3) { !app.buttons["coach-latest-button"].exists })
        XCTAssertTrue(input.isHittable)
        XCTAssertTrue(app.staticTexts["Coffee moment 5. I want to make a plan for the break after lunch when I usually go outside to smoke."].isHittable)
        captureAppStoreScreenshot(named: "coach-latest-reply")
    }

    func testCoachConversationMenuRestoresAndDeletesChats() {
        launchApp(selectedTab: "Coach")
        tapWhenVisible(app.buttons["coach-prompt-Plan a risky moment"])
        app.buttons["coach-consent-allow-button"].tap()
        let message = app.staticTexts["Help me plan for a risky smoking moment."]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        let newChat = app.buttons["coach-new-chat-button"]
        XCTAssertTrue(waitUntil(timeout: 5) { newChat.isEnabled })
        newChat.tap()
        XCTAssertTrue(app.staticTexts["Talk it through."].waitForExistence(timeout: 3))

        app.buttons["coach-history-button"].tap()
        let savedChat = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "coach-chat-", "Help me plan")).firstMatch
        XCTAssertTrue(savedChat.waitForExistence(timeout: 3))
        savedChat.tap()
        XCTAssertTrue(message.waitForExistence(timeout: 3))
        app.buttons["coach-history-button"].tap()
        app.buttons["coach-delete-chat-button"].tap()
        app.alerts["Delete chat?"].buttons["Cancel"].tap()
        XCTAssertTrue(message.exists)

        app.buttons["coach-history-button"].tap()
        app.buttons["coach-delete-chat-button"].tap()
        app.alerts["Delete chat?"].buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["Talk it through."].waitForExistence(timeout: 3))
        app.buttons["coach-history-button"].tap()
        XCTAssertFalse(savedChat.exists)
    }

    func testCoachSupportsLargestTextSize() {
        launchApp(selectedTab: "Coach")
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let prompt = app.buttons["coach-prompt-I already smoked"]
        tapWhenVisible(prompt)
        XCTAssertGreaterThanOrEqual(prompt.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(prompt.frame.maxX, app.frame.maxX)
        let allow = app.buttons["coach-consent-allow-button"]
        for _ in 0..<12 where !allow.isHittable { app.swipeUp() }
        XCTAssertTrue(allow.isHittable)
        allow.tap()
        let input = app.textFields["coach-input-field"]
        XCTAssertTrue(input.isHittable)
        input.tap()
        input.typeText("Help me with the next craving")
        let send = app.buttons["coach-send-button"]
        XCTAssertTrue(send.isHittable)
        XCTAssertLessThanOrEqual(send.frame.maxX, app.frame.maxX)
        send.tap()
        XCTAssertTrue(app.staticTexts["Help me with the next craving"].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "coach-largest-text")
    }

    func testTutorialWalksThroughAndDismisses() {
        launchApp(seedCompleted: true, showTutorial: true)

        // Lands on Today with the coach-mark tour on the first tip.
        XCTAssertTrue(app.staticTexts["Meet Teo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tutorial-got-it"].waitForExistence(timeout: 3))

        // Step through every tip via "Got it!"; the cap is only a safety stop
        // so a tour that fails to dismiss can't hang the test.
        let maxCoachMarks = 10
        var tipsSeen = 0
        while tipsSeen < maxCoachMarks {
            let gotIt = app.buttons["tutorial-got-it"]
            if !gotIt.waitForExistence(timeout: 1) { break }
            gotIt.tap()
            tipsSeen += 1
        }
        XCTAssertGreaterThanOrEqual(tipsSeen, 4, "Expected at least four coach-mark tips")

        // Tour is gone and the app is usable again.
        XCTAssertFalse(app.buttons["tutorial-got-it"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["start-rescue-button"].isHittable)
    }

    /// Captures deterministic, unframed screenshots at the simulator's native
    /// resolution. `scripts/capture_app_store_screenshots.sh` runs this test on
    /// the App Store device classes and exports the attachments by name.
    func testCaptureAppStoreScreenshots() {
        launchApp(seedHistory: true, seedPlanWeek: true)

        XCTAssertTrue(app.buttons["start-rescue-button"].waitForExistence(timeout: 6))
        captureAppStoreScreenshot(named: "01-today")
        app.terminate()
        Thread.sleep(forTimeInterval: 1)

        launchApp(seedPlanWeek: true, selectedTab: "Plan")
        XCTAssertTrue(app.staticTexts["Your plan."].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "03-plan")
        app.terminate()
        Thread.sleep(forTimeInterval: 1)

        launchApp(seedHistory: true, seedPlanWeek: true, selectedTab: "Insights")
        XCTAssertTrue(app.staticTexts["insights-period-label"].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "04-insights")
        app.terminate()
        Thread.sleep(forTimeInterval: 1)

        launchApp(selectedTab: "Coach")
        XCTAssertTrue(app.staticTexts["Talk it through."].waitForExistence(timeout: 5))
        tapWhenVisible(app.buttons["coach-prompt-I want to smoke now"])
        XCTAssertTrue(app.staticTexts["Allow AI coach replies?"].waitForExistence(timeout: 3))
        app.buttons["coach-consent-allow-button"].tap()
        XCTAssertTrue(element("coach-ai-generated-label").waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "05-ai-coach")
        app.terminate()
        Thread.sleep(forTimeInterval: 1)

        launchApp(seedHistory: true, seedPlanWeek: true, selectedTab: "Today")
        XCTAssertTrue(app.buttons["start-rescue-button"].waitForExistence(timeout: 5))
        app.buttons["start-rescue-button"].tap()
        XCTAssertTrue(app.buttons["craving-primary-action"].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "02-craving-rescue")
    }

    func testCaptureAppStoreInsightsScreenshot() {
        launchApp(seedHistory: true, seedPlanWeek: true, selectedTab: "Insights")
        XCTAssertTrue(app.staticTexts["insights-period-label"].waitForExistence(timeout: 5))
        captureAppStoreScreenshot(named: "04-insights")
    }

    private func launchApp(
        seedCompleted: Bool = true,
        seedHistory: Bool = false,
        seedInsights: Bool = false,
        seedPlanWeek: Bool = false,
        showTutorial: Bool = false,
        freeSubscription: Bool = false,
        notificationStatus: String = "authorized",
        selectedTab: String? = nil
    ) {
        app = XCUIApplication()
        app.launchArguments = ["-teopateo-ui-testing"]
        if freeSubscription {
            app.launchArguments.append("-teopateo-ui-free-subscription")
        }
        if seedCompleted {
            app.launchArguments.append("-teopateo-ui-seed-completed")
        }
        if showTutorial {
            app.launchArguments.append("-teopateo-ui-show-tutorial")
        }
        if seedHistory {
            app.launchArguments.append("-teopateo-ui-seed-history")
        }
        if seedInsights {
            app.launchArguments.append("-teopateo-ui-seed-insights")
        }
        if seedPlanWeek {
            app.launchArguments.append("-teopateo-ui-seed-plan-week")
        }
        app.launchEnvironment["TEOPATEO_UI_TEST_DATABASE_NAME"] = UUID().uuidString
        app.launchEnvironment["TEOPATEO_UI_TEST_NOW"] = "2026-05-27T12:00:00Z"
        app.launchEnvironment["TEOPATEO_UI_TEST_NOTIFICATION_STATUS"] = notificationStatus
        if let selectedTab {
            app.launchEnvironment["TEOPATEO_UI_TEST_SELECTED_TAB"] = selectedTab
        }
        app.launch()
    }

    private func captureAppStoreScreenshot(named name: String) {
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private func firstElement(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func assertCheckInRating(_ label: String) {
        let rating = app.sliders["checkin-rating-slider"]
        XCTAssertTrue(waitUntil(timeout: 5) { rating.exists && rating.label == label })
        XCTAssertEqual(app.sliders.count, 1)
        XCTAssertFalse(app.buttons["checkin-choice-I smoked"].exists)
        XCTAssertFalse(app.textFields["checkin-slip-context-field"].exists)
    }

    private func advanceCheckInRatings() {
        for label in ["Mood", "Stress", "Confidence"] {
            assertCheckInRating(label)
            app.buttons["checkin-next-button"].tap()
        }
    }

    private func openHistory() {
        let identifiedButton = app.buttons["open-history-button"]
        let labeledButton = app.buttons["Open full history"]
        tapWhenVisible(identifiedButton.exists ? identifiedButton : labeledButton)
        XCTAssertTrue(app.navigationBars["History"].waitForExistence(timeout: 5))
    }

    private func openSlipDetail() {
        let row = app.buttons["history-row-Slip-Slip: 2 cigarettes"]
        tapWhenVisible(row)
        XCTAssertTrue(app.staticTexts["Slip: 2 cigarettes"].waitForExistence(timeout: 5))
    }

    private func openPlanSettings() {
        tapWhenVisible(app.buttons["plan-edit-details-button"])
        XCTAssertTrue(app.staticTexts["Plan settings"].waitForExistence(timeout: 5))
    }

    private func closePlanSheet() {
        if app.buttons["plan-sheet-close-button"].exists {
            app.buttons["plan-sheet-close-button"].tap()
        }
        for _ in 0..<3 {
            if app.buttons["plan-edit-details-button"].isHittable { break }
            let back = app.navigationBars.buttons.element(boundBy: 0)
            guard back.waitForExistence(timeout: 2) else { break }
            back.tap()
        }
        XCTAssertTrue(app.buttons["plan-edit-details-button"].waitForExistence(timeout: 3))
    }

    private func typeText(_ text: String, intoTextField identifier: String) {
        let field = app.textFields[identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        expectation(
            for: NSPredicate(format: "hasKeyboardFocus == true"),
            evaluatedWith: field
        )
        waitForExpectations(timeout: 2)
        field.typeText(text)
    }

    private func tapWhenVisible(_ element: XCUIElement, scrollDown: Bool = false) {
        let checkInTab = app.tabBars.buttons["Check-in"]
        let scrollView = app.scrollViews["craving-scroll-view"].exists
            ? app.scrollViews["craving-scroll-view"]
            : (checkInTab.exists && checkInTab.isSelected ? app.scrollViews["checkin-scroll-view"] : app.scrollViews.firstMatch)
        for _ in 0..<8 {
            if element.exists && element.isHittable {
                element.tap()
                return
            }
            if scrollView.exists {
                if scrollDown {
                    scrollView.swipeDown()
                } else {
                    scrollView.swipeUp()
                }
            }
        }
        XCTAssertTrue(element.waitForExistence(timeout: 1), "Expected \(element) to exist")
        element.tap()
    }

    private func chooseCravingAction(_ title: String) {
        tapWhenVisible(app.buttons["craving-more-ways"])
        chooseCravingActionFromMenu(title)
    }

    private func chooseCravingActionFromMenu(_ title: String) {
        tapWhenVisible(app.buttons["craving-choose-\(title)"])
    }

    private func tapOnboardingNextAndWaitFor(_ label: String) {
        app.buttons["onboarding-next-button"].tap()
        XCTAssertTrue(app.staticTexts[label].waitForExistence(timeout: 5))
    }

    private func tapOnboardingInterludeAndWaitFor(_ label: String) {
        let cont = app.buttons["onboarding-interlude-continue"]
        XCTAssertTrue(cont.waitForExistence(timeout: 5), "Expected the interlude Continue button")
        cont.tap()
        XCTAssertTrue(app.staticTexts[label].waitForExistence(timeout: 5), "Expected \(label) after the interlude")
    }

    private func tapOnboardingChoiceAndWaitFor(_ choice: String, next: String, autoAdvances: Bool = false, nextIsButton: Bool = false) {
        let button = app.buttons["onboarding-choice-\(choice)"]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Expected onboarding choice \(choice)")
        button.tap()

        if !autoAdvances {
            let continueButton = app.buttons["onboarding-next-button"]
            XCTAssertTrue(continueButton.waitForExistence(timeout: 5), "Expected Continue after choosing \(choice)")
            continueButton.tap()
        }

        let target = nextIsButton ? app.buttons[next] : app.staticTexts[next]
        XCTAssertTrue(target.waitForExistence(timeout: 5), "Expected next onboarding screen \(next)")
    }

    private func selectOnboardingTag(_ item: String) {
        let tag = app.buttons["tag-\(item)"]
        XCTAssertTrue(tag.waitForExistence(timeout: 5), "Expected onboarding tag \(item)")
        tapWhenVisible(tag)
    }

    private func waitUntil(timeout: TimeInterval, predicate: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if predicate() {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return predicate()
    }
}
