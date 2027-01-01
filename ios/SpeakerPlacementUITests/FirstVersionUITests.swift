import PlacementCore
import PlacementLink
import Vision
import XCTest

/// Drives the app in the simulator with a pretend speaker (`-demo`) and keeps a picture of
/// each screen. CI uploads them as the "screenshots" artifact.
@MainActor
final class FirstVersionUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        // A missing button makes every later step fail too, but a cut-off word doesn't.
        continueAfterFailure = true
        app.launchArguments = ["-demo"]
        app.launch()
    }

    private func shoot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func text(_ part: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// Looks once when it's already there: each look takes seconds on the test machine.
    private func scroll(to element: XCUIElement) {
        for _ in 0..<30 {
            if element.waitForExistence(timeout: 2), element.isHittable { return }
            app.swipeUp(velocity: .slow)
        }
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        scroll(to: button)
        guard button.isHittable else {
            continueAfterFailure = false
            return XCTFail(
                "No button \(label). On screen: \(app.buttons.allElementsBoundByIndex.map(\.label))", file: file,
                line: line)
        }
        button.tap()
    }

    /// The slow test machine can miss a tap on a menu that is still opening, which leaves it open.
    private func waitFiveSeconds() {
        tap("Wait before the sound")
        app.buttons["5 seconds"].tap()
        if !app.buttons["10 seconds"].waitForNonExistence(timeout: 3) { app.buttons["5 seconds"].tap() }
    }

    private func passTheWarning(dyslexic: Bool = false) {
        XCTAssertTrue(text("plays sound out loud").waitForExistence(timeout: 10))
        if dyslexic {
            let toggle = app.switches["Use the OpenDyslexic font"].firstMatch
            scroll(to: toggle)
            toggle.switches.firstMatch.tap()
        }
        tap("I've read this")
    }

    private func makeAQuickRoom() {
        tap("Add a room")
        let name = app.textFields["Room name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Living room\n")
        tap("Quick, 3 spots")
        tap("Create room")
        let room = app.staticTexts["Living room"].firstMatch
        scroll(to: room)
        room.tap()
    }

    /// Whether the element's last word shows in a picture of it. Cut-off text loses its end first.
    private func showsItsEnd(_ element: XCUIElement) -> Bool {
        guard let picture = element.screenshot().image.cgImage,
            let last = element.label.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).last
        else { return false }
        let request = VNRecognizeTextRequest()
        try? VNImageRequestHandler(cgImage: picture).perform([request])
        return (request.results ?? []).contains {
            $0.topCandidates(1).first?.string.lowercased().contains(last) ?? false
        }
    }

    /// A button can be tapped while its last line is still below the edge, so this scrolls on until it shows.
    private func scrollsToItsEnd(_ element: XCUIElement) -> Bool {
        scroll(to: element)
        for _ in 0..<3 {
            if showsItsEnd(element) { return true }
            app.swipeUp(velocity: .slow)
        }
        return showsItsEnd(element)
    }

    /// S6 and WCAG: nothing is cut off, in both fonts. The audit also guesses that some words "may be
    /// clipped at larger sizes". The picture settles this size, and `testTheLargestText` the largest.
    private func checkNothingIsCutOff(_ screen: String) throws {
        var problems: [String] = []
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription]) { issue in
            if issue.auditType == .textClipped, issue.element.map(self.showsItsEnd) ?? true { return true }
            problems.append("\(issue.compactDescription): \(issue.element?.label ?? "no element")")
            return true
        }
        XCTAssertEqual(problems, [], screen)
    }

    /// SPEC.md section 15: one device or two is the first choice, and each answer says what to do next.
    private func chooseDevices(_ font: String) throws {
        XCTAssertTrue(text("How many devices are you using?").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["This one stays at my seat"].exists)
        tap("Two devices")
        XCTAssertTrue(app.buttons["This one stays at my seat"].waitForExistence(timeout: 5))
        shoot("\(font) 1b two devices")
        try checkNothingIsCutOff("two devices")
        for (choice, words) in [
            ("This one starts the test", "Connect to the device at your seat"),
            ("This one stays at my seat", "Connect the other device"),
        ] {
            tap(choice)
            XCTAssertTrue(text(words).waitForExistence(timeout: 5))
            shoot("\(font) 1c \(choice)")
            try checkNothingIsCutOff(choice)
            app.navigationBars.buttons["Close"].tap()
        }
        tap("One device")
        XCTAssertTrue(app.buttons["This one stays at my seat"].waitForNonExistence(timeout: 5))
    }

    /// The whole way through, in both fonts.
    private func measureARoom(dyslexic: Bool) throws {
        let font = dyslexic ? "OpenDyslexic" : "Default"
        shoot("\(font) 1 warning")
        passTheWarning(dyslexic: dyslexic)
        try chooseDevices(font)
        makeAQuickRoom()
        shoot("\(font) 2 new room")
        try checkNothingIsCutOff("new room")

        tap("Measure Spot 1")
        XCTAssertTrue(text("Plays on: Demo speaker").waitForExistence(timeout: 5))
        shoot("\(font) 3 sound check")
        try checkNothingIsCutOff("sound check")
        waitFiveSeconds()
        tap("Start")
        XCTAssertTrue(text("You can leave the room now").waitForExistence(timeout: 3))
        shoot("\(font) 4 countdown")
        XCTAssertTrue(text("Tap anywhere to stop the sound").waitForExistence(timeout: 10))
        shoot("\(font) 5 playing")
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 20))
        shoot("\(font) 6 checked")
        tap("Continue")

        for next in ["Next: Spot 2", "Next: Spot 3", "See the results"] {
            tap("Start")
            XCTAssertTrue(app.buttons[next].waitForExistence(timeout: 30), next)
            if next == "See the results" { shoot("\(font) 7 score") }
            tap(next)
        }
        XCTAssertTrue(text("Best so far: Spot 1, facing your seat").waitForExistence(timeout: 5))
        XCTAssertTrue(text("Worth a try").exists)
        shoot("\(font) 8 results")
        try checkNothingIsCutOff("results")

        app.swipeUp()
        shoot("\(font) 9 spots")
        app.swipeDown()
        let spot = app.staticTexts["Spot 2"].firstMatch
        scroll(to: spot)
        spot.tap()
        XCTAssertTrue(text("Less certain: the bass changed").waitForExistence(timeout: 5))
        tap("Show the chart")
        shoot("\(font) 10 one spot")
        try checkNothingIsCutOff("one spot")
    }

    func testMeasuringARoomInTheDefaultFont() throws { try measureARoom(dyslexic: false) }

    func testMeasuringARoomInOpenDyslexic() throws { try measureARoom(dyslexic: true) }

    /// The largest text there is, in the wider font: the measuring screen still shows all its words.
    func testTheLargestText() {
        app.terminate()
        app.launchArguments += [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ]
        app.launch()
        passTheWarning(dyslexic: true)
        tap("Two devices")
        for choice in ["This one stays at my seat", "This one starts the test"] {
            XCTAssertTrue(scrollsToItsEnd(app.buttons[choice]), choice)
        }
        shoot("Largest 0 two devices")
        makeAQuickRoom()
        let measure = app.buttons["Measure Spot 1"]
        scroll(to: measure)
        shoot("Largest 1 new room")
        XCTAssertTrue(showsItsEnd(measure), "Measure Spot 1")
        measure.tap()
        XCTAssertTrue(app.staticTexts["Sound check"].waitForExistence(timeout: 5))
        shoot("Largest 2 sound check")
        for element in [app.staticTexts["Sound check"], text("Step 1 of 4"), app.buttons["Start"]] {
            XCTAssertTrue(element.isHittable && showsItsEnd(element), "\(element.label) \(element.frame)")
        }
        let skip = app.buttons["Skip the sound check"]
        XCTAssertTrue(scrollsToItsEnd(skip), "\(skip.frame)")
        shoot("Largest 3 skip")
    }

    /// SPEC.md section 3: one tap anywhere stops it, and nothing is kept.
    func testATapAnywhereStopsTheSound() {
        passTheWarning()
        makeAQuickRoom()
        tap("Measure Spot 1")
        tap("Skip the sound check")
        waitFiveSeconds()
        tap("Start")
        XCTAssertTrue(text("Tap anywhere to stop the sound").waitForExistence(timeout: 15))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(text("Step 1 of 4").waitForExistence(timeout: 2))
        tap("Close")
        XCTAssertTrue(app.buttons["Measure Spot 1"].waitForExistence(timeout: 5))
    }

    /// H14: while the phone's sound system is stuck, Stop works, and the app gives up by itself.
    func testAStuckPhoneNeverHoldsTheApp() {
        app.terminate()
        app.launchArguments += ["-stuck"]
        app.launch()
        passTheWarning()
        makeAQuickRoom()
        tap("Measure Spot 1")
        waitFiveSeconds()
        tap("Start")
        XCTAssertTrue(text("Please keep quiet").waitForExistence(timeout: 15))
        XCTAssertFalse(text("second left").exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 4))

        tap("Start")
        XCTAssertTrue(text("end that and try again").waitForExistence(timeout: 20))
        shoot("Stuck")
        tap("Try again")
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 5))
    }

    private func soon(_ happens: @escaping () -> Bool) -> Bool {
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in happens() }, object: nil)
        return XCTWaiter().wait(for: [expected], timeout: 20) == .completed
    }

    /// SPEC.md section 15: the app is at the seat, and this test is the other device.
    func testAnotherDeviceRunsTheTest() {
        Link.patience = .seconds(30)
        let invitation = Invitation(), remote = Remote(invitation)
        app.terminate()
        app.launchArguments += ["-invitation", invitation.link.absoluteString]
        app.launch()
        passTheWarning()
        tap("Two devices")
        tap("This one stays at my seat")
        remote.open()
        XCTAssertTrue(text("The other device is connected").waitForExistence(timeout: 20))
        XCTAssertTrue(soon { remote.screen?.step == "No test open yet" })
        makeAQuickRoom()
        tap("Measure Spot 1")
        tap("Skip the sound check")
        waitFiveSeconds()
        XCTAssertTrue(soon { remote.screen?.spots.count == 3 })

        remote.send(.start)
        XCTAssertTrue(text("You can leave the room now").waitForExistence(timeout: 10))
        remote.send(.stop)
        XCTAssertTrue(text("Step 1 of 4").waitForExistence(timeout: 10))

        remote.send(.start)
        XCTAssertTrue(soon { remote.screen?.step.contains("Step 2") ?? false })
        remote.close()
        XCTAssertTrue(text("The other device stopped answering").waitForExistence(timeout: 10))
        shoot("Seat 1 lost the other device")

        // The same code still works for the next test, until one device is picked again.
        remote.open()
        XCTAssertTrue(soon { remote.screen?.step == "Stopped" })
        tap("Close")
        XCTAssertTrue(soon { remote.screen?.step == "No test open yet" })
        app.navigationBars.buttons.firstMatch.tap()
        tap("One device")
        XCTAssertTrue(soon { remote.screen == nil })
    }

    /// The other way around: this test is at the seat, and the app is the other device.
    private func useTheOtherDevice(dyslexic: Bool) throws {
        Link.patience = .seconds(30)
        let font = dyslexic ? "OpenDyslexic" : "Default"
        let spots = (1...3).map { SeatScreen.Spot(id: UUID(), title: "Spot \($0)", score: $0 == 1 ? 78 : nil) }
        let ready = SeatScreen(
            title: "Spot 2", step: "Step 1 of 4: get ready",
            lines: ["Put the speaker at Spot 2, facing your seat.", "Plays on: Demo speaker"],
            presses: [.init("Start", .start)], spots: spots)
        var asked: [RemoteCommand] = []
        let seat = Seat(Invitation(), screen: ready) { asked.append($0) }
        seat.open()
        defer { seat.close() }

        // The warning still comes first.
        app.open(seat.invitation.link)
        passTheWarning(dyslexic: dyslexic)
        XCTAssertTrue(text("Put the speaker at Spot 2").waitForExistence(timeout: 20))
        shoot("\(font) 11 other device")
        try checkNothingIsCutOff("other device")
        tap("Start")
        XCTAssertTrue(soon { asked == [.start] }, "\(asked)")

        seat.screen = SeatScreen(
            title: "Spot 2", step: "Step 4 of 4: playing the hiss", headline: "Playing",
            lines: ["Tap anywhere to stop the sound."], presses: [.init("Stop", .stop)], busy: true)
        XCTAssertTrue(text("Tap anywhere to stop the sound").waitForExistence(timeout: 10))
        shoot("\(font) 12 other device playing")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(soon { asked == [.start, .stop] }, "\(asked)")

        seat.screen = ready
        XCTAssertTrue(text("Pick a spot").waitForExistence(timeout: 10))
        tap("Spot 3")
        XCTAssertTrue(soon { asked.last == .pick(spots[2].id) }, "\(asked)")

        seat.close()
        XCTAssertTrue(text("Looking for the device at your seat").waitForExistence(timeout: 10))
        shoot("\(font) 13 looking")
        try checkNothingIsCutOff("looking")
        tap("Close")
        XCTAssertTrue(app.buttons["Add a room"].waitForExistence(timeout: 5))
    }

    func testTheOtherDeviceInTheDefaultFont() throws { try useTheOtherDevice(dyslexic: false) }

    func testTheOtherDeviceInOpenDyslexic() throws { try useTheOtherDevice(dyslexic: true) }

    /// Settings and the guide open, and the guide has its text.
    func testSettingsAndTheGuide() throws {
        passTheWarning()
        app.buttons["Settings"].tap()
        shoot("Settings")
        try checkNothingIsCutOff("settings")
        tap("What you'll hear")
        XCTAssertTrue(text("like rain").waitForExistence(timeout: 5))
        shoot("Guide")
    }
}
