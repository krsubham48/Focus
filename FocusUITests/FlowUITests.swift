import XCTest

@MainActor
final class FlowUITests: XCTestCase {
    func testStartingShowsTheCountdownWithTheQuickApps() {
        let app = launch("ready")
        for tab in ["Today", "To-dos", "Journey", "Settings"] {
            XCTAssertTrue(app.tabBars.buttons[tab].exists, tab)
        }
        snapshot("home")
        app.buttons["preset-20"].tap()
        app.buttons["start"].tap()
        XCTAssertTrue(app.staticTexts["countdown-time"].waitForExistence(timeout: 10))
        for id in ["phone", "messages", "whatsApp", "safari", "camera", "spotify", "notion"] {
            XCTAssertTrue(app.buttons["quick-\(id)"].exists, id)
        }
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        snapshot("countdown")
    }

    func testFirstLaunchSetsThePINAndReachesHome() {
        let app = launch("fresh")
        app.buttons["onboarding-next"].tap()
        type("1234567890", in: app)
        type("1234567890", in: app)
        XCTAssertTrue(app.buttons["blocking-allow"].waitForExistence(timeout: 5))
        snapshot("blocking-setup")
        app.buttons["blocking-skip"].tap()
        app.buttons["onboarding-skip-reminders"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Blocking is off."].exists)
        snapshot("home-blocking-off")
        app.buttons["blocking-turn-on"].tap()
        XCTAssertTrue(app.buttons["blocking-allow"].waitForExistence(timeout: 5))
        app.buttons["blocking-skip"].tap()
        app.tabBars.buttons["Settings"].tap()
        app.buttons["allowed-apps"].tap()
        XCTAssertTrue(app.buttons["blocking-allow"].waitForExistence(timeout: 5))
    }

    private func answerSum(in app: XCUIApplication) {
        let parts = app.staticTexts["sum-text"].label.split(separator: " ")
        let (a, b) = (Int(parts[0])!, Int(parts[2])!)
        type(String(parts[1] == "+" ? a + b : a - b), in: app)
        app.buttons["key-enter"].tap()
    }

    func testOverrideNeedsPINFiveSumsConfirmationAndPINAgain() {
        let app = launch("ready")
        app.buttons["preset-20"].tap()
        app.buttons["start"].tap()
        app.buttons["override"].tap()
        XCTAssertTrue(app.buttons["key-5"].waitForExistence(timeout: 5))
        snapshot("pin")
        type("1234567890", in: app)
        XCTAssertTrue(app.staticTexts["sum-text"].waitForExistence(timeout: 5))
        snapshot("sum")
        for _ in 0..<5 { answerSum(in: app) }
        app.buttons["confirm-yes"].tap()
        type("1234567890", in: app)
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        openJourney("Progress", in: app)
        XCTAssertTrue(app.staticTexts["1 quit early"].waitForExistence(timeout: 5))
    }

    func testTimeRunningOutClosesOverride() {
        let app = launch("ready", extra: ["FOCUS_SECONDS_PER_MINUTE": "3"])
        app.buttons["preset-5"].tap()
        app.buttons["start"].tap()
        app.buttons["override"].tap()
        XCTAssertTrue(app.buttons["override-cancel"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["override-cancel"].waitForNonExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts["countdown-time"].exists)
    }

    func testAFinishedSessionShowsDoneAndCountsInStats() {
        let app = launch("ready", extra: ["FOCUS_SECONDS_PER_MINUTE": "3"])
        app.buttons["preset-1"].tap()
        app.buttons["start"].tap()
        XCTAssertTrue(app.staticTexts["Done. You focused for 1 minute."].waitForExistence(timeout: 20))
        snapshot("done")
        XCTAssertFalse(app.buttons["Start another"].exists)
        XCTAssertFalse(app.buttons["Close"].exists)
        // Home comes back at once when asked, with no waiting.
        app.buttons["done-button"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 3))
        openJourney("Progress", in: app)
        XCTAssertTrue(app.staticTexts["stats-total"].label.contains("1 session"))
        snapshot("stats")
    }

    func testAChangedPINIsTheOneOverrideAsksFor() {
        let app = launch("ready")
        app.tabBars.buttons["Settings"].tap()
        reveal(app.buttons["change-pin"], in: app)
        app.buttons["change-pin"].tap()
        type("1234567890", in: app)
        type("0987654321", in: app)
        type("0987654321", in: app)
        app.tabBars.buttons["Today"].tap()
        app.buttons["preset-20"].tap()
        app.buttons["start"].tap()
        app.buttons["override"].tap()
        type("1234567890", in: app)
        XCTAssertFalse(app.staticTexts["sum-text"].exists)
        type("0987654321", in: app)
        XCTAssertTrue(app.staticTexts["sum-text"].waitForExistence(timeout: 5))
    }

    func testPhoneOpensADialerWithContacts() {
        let app = launch("ready")
        app.buttons["preset-20"].tap()
        app.buttons["start"].tap()
        app.buttons["quick-phone"].tap()
        XCTAssertTrue(app.buttons["dialer-call"].waitForExistence(timeout: 5))
        type("123", in: app)
        XCTAssertEqual(app.staticTexts["dialer-number"].label, "123")
        snapshot("dialer")
        app.buttons["dialer-contacts"].tap()
        XCTAssertTrue(app.navigationBars["Contacts"].waitForExistence(timeout: 10))
        snapshot("contacts")
    }

    /// The Simulator cannot take a picture, so saving one is checked on the phone.
    func testCameraOpensAndClosesBackToTheCountdown() {
        let app = launch("ready")
        app.buttons["preset-20"].tap()
        app.buttons["start"].tap()
        app.buttons["quick-camera"].tap()
        // Asked once per Simulator: camera, then adding to Photos.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        while allow.waitForExistence(timeout: 3) { allow.tap() }
        XCTAssertTrue(app.buttons["PhotoCapture"].waitForExistence(timeout: 10))
        snapshot("camera")
        // The system camera has named its close button both ways.
        let close = app.buttons["DismissImagePickerButton"].exists ? app.buttons["DismissImagePickerButton"] : app.buttons["DismissButton"]
        close.tap()
        XCTAssertTrue(app.buttons["PhotoCapture"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["countdown-time"].exists)
    }

    func testChangingEssentialAppsNeedsThePIN() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "locked"])
        app.tabBars.buttons["Settings"].tap()
        app.buttons["allowed-apps"].tap()
        snapshot("allowed-apps")
        app.buttons["change-essentials"].tap()
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForExistence(timeout: 5))
        type("0000000000", in: app)
        XCTAssertTrue(app.staticTexts["That PIN isn't right."].waitForExistence(timeout: 5))
        type("1234567890", in: app)
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForNonExistence(timeout: 10))
    }

    func testConfirmingTodosRemovesTheMorningCard() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "on"])
        XCTAssertTrue(app.staticTexts["Plan your day"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["todo-notion"].exists)
        snapshot("todo-card")
        app.buttons["todo-confirm"].tap()
        XCTAssertTrue(app.staticTexts["Plan your day"].waitForNonExistence(timeout: 5))
    }

    /// With no essential apps the 9am block could do nothing, so Focus must say so instead of showing a card
    /// that claims apps are blocked.
    func testWithoutEssentialAppsFocusAsksForThem() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "noEssentials"])
        XCTAssertTrue(app.buttons["essentials-choose"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Plan your day"].exists)
    }

    func testGratitudeIsRefusedWhenItIsNonsenseThenSavedWhenItIsReal() {
        let app = launch("ready", extra: ["FOCUS_UITEST_GRATITUDE": "on"])
        openPractice("gratitude", in: app)
        let field = app.textFields["gratitude-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("asdfgh qwerty zxcvbn")
        app.buttons["gratitude-save"].tap()
        XCTAssertTrue(app.staticTexts["gratitude-problem"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["gratitude-written"].exists)
        field.tap()
        field.clearAndType("Fresh bread and a quiet evening at home")
        app.buttons["gratitude-save"].tap()
        XCTAssertTrue(app.staticTexts["gratitude-written"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["gratitude-field"].exists)
        snapshot("gratitude-written")
    }

    func testTheCalendarShowsWhatWasWrittenOnADay() {
        let app = launch("ready", extra: ["FOCUS_UITEST_GRATITUDE": "on"])
        openPractice("gratitude", in: app)
        let field = app.textFields["gratitude-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Fresh bread and a quiet evening at home")
        app.buttons["gratitude-save"].tap()
        XCTAssertTrue(app.staticTexts["gratitude-written"].waitForExistence(timeout: 5))
        closePractice(in: app)
        openJourney("Calendar", in: app)
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        let today = app.buttons["day-\(formatter.string(from: Date()))"]
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        XCTAssertTrue(today.label.contains("gratitude written"))
        snapshot("calendar")
        today.tap()
        XCTAssertTrue(app.staticTexts["day-gratitude"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["day-gratitude"].label, "Fresh bread and a quiet evening at home")
    }

    /// Opens one of the practices (gratitude, stretch or habit) from its row on Today.
    private func openPractice(_ name: String, in app: XCUIApplication) {
        let row = app.buttons["practice-\(name)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
    }

    /// Scrolls a long screen until the element is there.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !element.exists || !element.isHittable { app.swipeUp() }
    }

    /// Opens the Journey tab on one of its two pages.
    private func openJourney(_ page: String, in app: XCUIApplication) {
        app.tabBars.buttons["Journey"].tap()
        let picker = app.segmentedControls["journey-picker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.buttons[page].tap()
    }

    private func closePractice(in app: XCUIApplication) {
        app.buttons["practice-done"].tap()
        XCTAssertTrue(app.buttons["practice-done"].waitForNonExistence(timeout: 5))
    }

    private func todayKey() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    func testTheStretchIsDoneWithANoteAndShowsInTheCalendar() {
        let app = launch("ready", extra: ["FOCUS_UITEST_STRETCH": "on"])
        openPractice("stretch", in: app)
        XCTAssertTrue(app.staticTexts["stretch-text"].waitForExistence(timeout: 5))
        let text = app.staticTexts["stretch-text"].label
        snapshot("stretch")
        app.buttons["stretch-done"].tap()
        let note = app.textFields["stretch-note"]
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        note.typeText("Felt odd, then good")
        app.buttons["stretch-save"].tap()
        XCTAssertTrue(app.staticTexts["stretch-note-saved"].waitForExistence(timeout: 5))
        closePractice(in: app)
        openJourney("Calendar", in: app)
        let cell = app.buttons["day-\(todayKey())"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.label.contains("stretch done"))
        cell.tap()
        XCTAssertTrue(app.staticTexts["day-stretch"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["day-stretch"].label.contains(text))
        XCTAssertTrue(app.staticTexts["day-stretch-note"].exists)
    }

    func testTheStretchCanBeSwappedTwiceAndThenNotAgain() {
        let app = launch("ready", extra: ["FOCUS_UITEST_STRETCH": "on"])
        openPractice("stretch", in: app)
        let text = app.staticTexts["stretch-text"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        var seen = [text.label]
        for left in ["Swap (2 left)", "Swap (1 left)"] {
            XCTAssertEqual(app.buttons["stretch-swap"].label, left)
            app.buttons["stretch-swap"].tap()
            XCTAssertTrue(text.waitForExistence(timeout: 5))
            XCTAssertFalse(seen.contains(text.label))
            seen.append(text.label)
        }
        XCTAssertFalse(app.buttons["stretch-swap"].isEnabled)
    }

    func testANotTodayStretchIsRecordedAsSkipped() {
        let app = launch("ready", extra: ["FOCUS_UITEST_STRETCH": "on"])
        openPractice("stretch", in: app)
        XCTAssertTrue(app.buttons["stretch-skip"].waitForExistence(timeout: 5))
        app.buttons["stretch-skip"].tap()
        XCTAssertTrue(app.staticTexts["stretch-skipped"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["stretch-done"].exists)
    }

    func testTheStretchSwitchInSettingsRemovesTheCard() {
        let app = launch("ready", extra: ["FOCUS_UITEST_STRETCH": "on"])
        XCTAssertTrue(app.buttons["practice-stretch"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["stretch-toggle"]
        for _ in 0..<4 where !toggle.exists { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["practice-habit"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["practice-stretch"].exists)
    }

    func testAHabitIsStartedAnsweredAndShownInTheCalendar() {
        let app = launch("ready")
        openPractice("habit", in: app)
        app.buttons["habit-start"].tap()
        let field = app.textFields["habit-custom"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Stairs instead of the lift")
        app.buttons["habit-custom-start"].tap()
        XCTAssertTrue(app.staticTexts["habit-text"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["habit-day"].label, "Day 1 of 7")
        snapshot("habit")
        app.buttons["habit-kept"].tap()
        XCTAssertTrue(app.staticTexts["habit-answer"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["habit-answer"].label.hasPrefix("Kept today"))
        closePractice(in: app)
        openJourney("Calendar", in: app)
        let cell = app.buttons["day-\(todayKey())"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.label.contains("habit kept"))
        cell.tap()
        XCTAssertEqual(app.staticTexts["day-habit"].label, "Stairs instead of the lift")
    }

    func testAHabitCueIsShownAndKeepingItIsCelebrated() {
        let app = launch("ready")
        openPractice("habit", in: app)
        app.buttons["habit-start"].tap()
        let cue = app.textFields["habit-cue"]
        XCTAssertTrue(cue.waitForExistence(timeout: 5))
        cue.tap()
        cue.typeText("get to the office")
        let pick = app.buttons["Water before coffee"]
        XCTAssertTrue(pick.exists)
        pick.tap()
        XCTAssertEqual(app.staticTexts["habit-cue-text"].label, "When I get to the office")
        app.buttons["habit-kept"].tap()
        XCTAssertTrue(app.staticTexts["habit-encouragement"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["habit-encouragement"].label, "Nice. That counts.")
    }

    func testTheWeekIsLookedBackOnWithOneIntentionAndItIsKept() {
        let app = launch("ready", extra: ["FOCUS_UITEST_WEEK": "due"])
        XCTAssertTrue(app.buttons["week-save"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["week-numbers"].exists)
        snapshot("week-review")
        let field = app.textFields["week-intention"]
        field.tap()
        field.typeText("Walk after lunch")
        app.buttons["week-save"].tap()
        XCTAssertTrue(app.buttons["week-save"].waitForNonExistence(timeout: 5))
        openJourney("Progress", in: app)
        let history = app.buttons["week-history"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        history.tap()
        XCTAssertTrue(app.staticTexts["Walk after lunch"].waitForExistence(timeout: 5))
    }

    func testNoWeekReviewIsOfferedOutsideSundayEveningAndMondayMorning() {
        let app = launch("ready")
        XCTAssertTrue(app.buttons["practice-habit"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["week-save"].exists)
    }

    func testAHabitCanBePickedFromTheList() {
        let app = launch("ready")
        openPractice("habit", in: app)
        app.buttons["habit-start"].tap()
        let pick = app.buttons["Water before coffee"]
        XCTAssertTrue(pick.waitForExistence(timeout: 5))
        pick.tap()
        XCTAssertEqual(app.staticTexts["habit-text"].label, "Water before coffee")
    }

    func testADueReviewWithoutAPageIsAcknowledgedAtOnceAndShownInTheCalendar() {
        let app = launch("ready", extra: ["FOCUS_UITEST_REVIEW": "due"])
        XCTAssertTrue(app.staticTexts["review-nopage"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["review-open"].exists)
        snapshot("review-due")
        app.buttons["review-ack"].tap()
        XCTAssertTrue(app.staticTexts["review-nopage"].waitForNonExistence(timeout: 5))
        openJourney("Calendar", in: app)
        let cell = app.buttons["day-\(todayKey())"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.label.contains("to-do review done"))
        cell.tap()
        XCTAssertEqual(app.staticTexts["day-reviews"].label, "3 done")
    }

    func testTheReviewNeedsThePageOpenedAndAVisitBeforeItCanBeAcknowledged() {
        let app = launch("ready", extra: ["FOCUS_UITEST_REVIEW": "due", "FOCUS_UITEST_NOTION": "list"])
        XCTAssertTrue(app.buttons["review-open"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["review-ack"].exists)
        app.buttons["review-open"].tap()
        // The page opens outside Focus; coming back is what counts.
        sleep(2)
        app.activate()
        XCTAssertTrue(app.buttons["review-ack"].waitForExistence(timeout: 10))
        app.buttons["review-ack"].tap()
        XCTAssertTrue(app.buttons["review-open"].waitForNonExistence(timeout: 5))
    }

    func testTheReviewCanBeLiftedWithThePIN() {
        let app = launch("ready", extra: ["FOCUS_UITEST_REVIEW": "due", "FOCUS_UITEST_NOTION": "list"])
        XCTAssertTrue(app.buttons["review-pin"].waitForExistence(timeout: 5))
        app.buttons["review-pin"].tap()
        type("1234567890", in: app)
        XCTAssertTrue(app.buttons["review-open"].waitForNonExistence(timeout: 10))
    }

    func testTurningTheReviewsOffNeedsThePIN() {
        let app = launch("ready", extra: ["FOCUS_UITEST_REVIEW": "later"])
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["review-toggle"]
        for _ in 0..<4 where !toggle.exists { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        type("1234567890", in: app)
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0")
    }

    func testLavenderiseIsOffByDefaultAndKeepsYouInSettings() {
        let app = launch(
            "ready",
            extra: [
                "FOCUS_UITEST_STRETCH": "on", "FOCUS_UITEST_GRATITUDE": "on", "FOCUS_UITEST_REVIEW": "due",
                "FOCUS_UITEST_NOTION": "list",
            ])
        XCTAssertTrue(app.buttons["review-open"].waitForExistence(timeout: 5))
        snapshot("today-calm")
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["lavender-toggle"]
        reveal(toggle, in: app)
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "0")
        snapshot("settings-calm")
        toggle.switches.firstMatch.tap()
        reveal(app.switches["lavender-toggle"], in: app)
        XCTAssertEqual(app.switches["lavender-toggle"].value as? String, "1")
        // Still on Settings after the whole app was redrawn.
        reveal(app.buttons["change-pin"], in: app)
        XCTAssertTrue(app.buttons["change-pin"].exists)
        snapshot("settings-lavender")
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["review-open"].waitForExistence(timeout: 5))
        snapshot("today-lavender")
        app.tabBars.buttons["Settings"].tap()
        reveal(app.switches["lavender-toggle"], in: app)
        app.switches["lavender-toggle"].switches.firstMatch.tap()
        // The whole app redraws; give it a moment, then look again.
        sleep(1)
        reveal(app.switches["lavender-toggle"], in: app)
        XCTAssertEqual(app.switches["lavender-toggle"].value as? String, "0")
    }

    func testSettingsIsATabAndNotAButtonOnToday() {
        let app = launch("ready")
        XCTAssertFalse(app.buttons["settings"].exists)
        app.tabBars.buttons["Settings"].tap()
        reveal(app.buttons["change-pin"], in: app)
        XCTAssertTrue(app.buttons["change-pin"].exists)
        XCTAssertFalse(app.buttons["settings-done"].exists)
    }

    func testTurningTheGratitudeCheckOffNeedsThePIN() {
        let app = launch("ready", extra: ["FOCUS_UITEST_GRATITUDE": "on"])
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["gratitude-toggle"]
        // Below the first screen of settings.
        for _ in 0..<4 where !toggle.exists { app.swipeUp() }
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForExistence(timeout: 5))
        type("1234567890", in: app)
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0")
        app.tabBars.buttons["Today"].tap()
        XCTAssertFalse(app.textFields["gratitude-field"].exists)
    }

    func testTurningTheTodoCheckOffNeedsThePIN() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "on"])
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["todo-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForExistence(timeout: 5))
        type("1234567890", in: app)
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0")
        app.tabBars.buttons["Today"].tap()
        XCTAssertFalse(app.staticTexts["Plan your day"].exists)
    }

    func testWithNotionAMissingToDoKeepsTheCard() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "on", "FOCUS_UITEST_NOTION": "noToDo"])
        XCTAssertTrue(app.buttons["todo-check"].waitForExistence(timeout: 5))
        let status = app.staticTexts["todo-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.hasSuffix("No to-do yet."), status.label)
        XCTAssertFalse(app.buttons["todo-pin"].exists)
        XCTAssertFalse(app.buttons["todo-confirm"].exists)
        snapshot("todo-missing")
    }

    func testWithNotionAWrittenToDoRemovesTheCardByItself() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "on", "FOCUS_UITEST_NOTION": "ready"])
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Plan your day"].waitForNonExistence(timeout: 5))
    }

    func testWhenNotionCannotBeReachedThePINUnblocks() {
        let app = launch("ready", extra: ["FOCUS_UITEST_BLOCKING": "on", "FOCUS_UITEST_NOTION": "unreachable"])
        XCTAssertTrue(app.buttons["todo-pin"].waitForExistence(timeout: 5))
        app.buttons["todo-pin"].tap()
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForExistence(timeout: 5))
        type("1234567890", in: app)
        XCTAssertTrue(app.staticTexts["Plan your day"].waitForNonExistence(timeout: 10))
    }

    func testABreakCanBeTakenAfterASessionAndEnded() {
        let app = launch("ready", extra: ["FOCUS_SECONDS_PER_MINUTE": "3"])
        app.buttons["preset-1"].tap()
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["take-break"].waitForExistence(timeout: 20))
        app.buttons["take-break"].tap()
        XCTAssertTrue(app.buttons["break-end"].waitForExistence(timeout: 3))
        app.buttons["break-end"].tap()
        XCTAssertTrue(app.buttons["break-end"].waitForNonExistence(timeout: 3))
    }

    func testEveryOpenToDoIsACardAndTappingOneMakesItNext() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
        XCTAssertEqual(app.staticTexts["next-title"].waitForExistence(timeout: 5) ? app.staticTexts["next-title"].label : "", "Send the proposal")
        let second = app.staticTexts["todo-card-Call the bank"]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        snapshot("todo-carousel")
        second.tap()
        XCTAssertTrue(app.staticTexts["todo-card-Send the proposal"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["next-title"].label, "Call the bank")
    }

    func testNextUpStartsASessionForThatToDo() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list", "FOCUS_SECONDS_PER_MINUTE": "3"])
        XCTAssertTrue(app.staticTexts["next-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["next-title"].label, "Send the proposal")
        snapshot("today")
        app.buttons["preset-1"].tap()
        app.buttons["start"].tap()
        XCTAssertEqual(app.staticTexts["countdown-task"].label, "Send the proposal")
        XCTAssertTrue(app.staticTexts["Done. 1 minute on Send the proposal."].waitForExistence(timeout: 20))
        app.buttons["done-button"].tap()
    }

    func testNotionIsConnectedInSettingsAndDisconnectingNeedsThePIN() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "new"])
        app.tabBars.buttons["Settings"].tap()
        app.buttons["notion-connect"].tap()
        app.textFields["notion-key"].tap()
        app.textFields["notion-key"].typeText("test-key")
        app.textFields["notion-link"].tap()
        app.textFields["notion-link"].typeText("0123456789abcdef0123456789abcdef")
        snapshot("notion-setup")
        app.buttons["notion-save"].tap()
        XCTAssertTrue(app.buttons["notion-disconnect"].waitForExistence(timeout: 5))
        app.buttons["notion-disconnect"].tap()
        XCTAssertTrue(app.staticTexts["Enter your PIN"].waitForExistence(timeout: 5))
        type("1234567890", in: app)
        XCTAssertTrue(app.buttons["notion-connect"].waitForExistence(timeout: 10))
    }

    func testToDosAreListedByGroupAndTakeAPriority() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
        app.tabBars.buttons["To-dos"].tap()
        XCTAssertTrue(app.staticTexts["Send the proposal"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["WORK"].exists)
        XCTAssertTrue(app.staticTexts["NEEDS CLARITY"].exists)
        XCTAssertTrue(app.staticTexts["Not needed"].exists)
        XCTAssertTrue(app.staticTexts["1 of 5 done"].exists)
        let chip = app.buttons["priority-Review the draft"]
        XCTAssertEqual(chip.label, "Set priority")
        chip.tap()
        app.buttons["P2 · Should do"].tap()
        XCTAssertEqual(chip.label, "P2")
        chip.tap()
        app.buttons["P1 · Must do today"].tap()
        XCTAssertEqual(chip.label, "P1")
        snapshot("todos")
        app.buttons["filter-p1"].tap()
        XCTAssertFalse(app.staticTexts["Call the bank"].exists)
        XCTAssertTrue(app.staticTexts["Review the draft"].exists)
    }

    func testSortingGivesEachToDoAPriority() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
        app.tabBars.buttons["To-dos"].tap()
        XCTAssertTrue(app.buttons["sort"].waitForExistence(timeout: 5))
        app.buttons["sort"].tap()
        XCTAssertTrue(app.staticTexts["1 of 3"].waitForExistence(timeout: 5))
        app.buttons["time-20"].tap()
        snapshot("sort")
        app.buttons["sort-p2"].tap()
        XCTAssertTrue(app.staticTexts["2 of 3"].waitForExistence(timeout: 5))
        app.buttons["sort-p1"].tap()
        XCTAssertTrue(app.staticTexts["3 of 3"].waitForExistence(timeout: 5))
        app.buttons["sort-skip"].tap()
        XCTAssertTrue(app.staticTexts["All sorted"].waitForExistence(timeout: 5))
        app.buttons["sort-close"].tap()
        XCTAssertEqual(app.buttons["priority-Call the bank"].label, "P2")
        XCTAssertEqual(app.buttons["priority-Review the draft"].label, "P1")
    }

    func testDailyRemindersCanBeSwitchedOff() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["reminders-toggle"]
        app.swipeUp()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "1")
        XCTAssertTrue(app.staticTexts["Plan tomorrow"].exists)
        snapshot("reminder-settings")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.staticTexts["Plan tomorrow"].exists)
    }

    func testProgressShowsTheStreakAndToDos() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list"])
        XCTAssertTrue(app.staticTexts["next-title"].waitForExistence(timeout: 5))
        openJourney("Progress", in: app)
        XCTAssertTrue(app.staticTexts["1-day streak"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 of 5 to-dos"].firstMatch.exists)
        snapshot("progress")
    }

    func testTheEveningWrapsUpAndStillStarts() {
        let app = launch("ready", extra: ["FOCUS_UITEST_NOTION": "list", "FOCUS_UITEST_HOUR": "21"])
        XCTAssertTrue(app.buttons["open-tomorrow"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 of 5 done"].exists)
        XCTAssertTrue(app.buttons["start"].exists)
        snapshot("wrapup")
    }

    private func type(_ digits: String, in app: XCUIApplication) {
        for digit in digits { app.buttons["key-\(digit)"].tap() }
    }

    private func launch(_ state: String, extra: [String: String] = [:]) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["FOCUS_UITEST": "1", "FOCUS_UITEST_STATE": state].merging(extra) { $1 }
        app.launch()
        return app
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    /// Replaces what is in a text field.
    func clearAndType(_ text: String) {
        guard let current = value as? String, !current.isEmpty else { return typeText(text) }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        typeText(text)
    }
}
