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
        for _ in 0..<6 {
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
        app.staticTexts["Living room"].firstMatch.tap()
    }

    /// What can really be read in the picture of an element.
    private func read(_ element: XCUIElement) -> String {
        guard let picture = element.screenshot().image.cgImage else { return "" }
        let request = VNRecognizeTextRequest()
        try? VNImageRequestHandler(cgImage: picture).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    }

    /// S6 and WCAG: nothing is cut off, in both fonts.
    private func checkNothingIsCutOff(_ screen: String) throws {
        var problems: [String] = []
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription]) { issue in
            problems.append(
                "\(issue.compactDescription): \(issue.element?.label ?? "no element") \(issue.element?.frame ?? .zero). Picture reads: \(issue.element.map(self.read) ?? "-"). \(issue.detailedDescription)"
            )
            return true
        }
        XCTAssertEqual(problems, [], screen)
    }

    /// The whole way through, in both fonts.
    private func measureARoom(dyslexic: Bool) throws {
        let font = dyslexic ? "OpenDyslexic" : "Default"
        shoot("\(font) 1 warning")
        passTheWarning(dyslexic: dyslexic)
        makeAQuickRoom()
        shoot("\(font) 2 new room")
        try checkNothingIsCutOff("new room")

        tap("Measure Spot 1")
        XCTAssertTrue(text("Plays on: Demo speaker").waitForExistence(timeout: 5))
        shoot("\(font) 3 sound check")
        try checkNothingIsCutOff("sound check")
        tap("Wait before the sound")
        app.buttons["5 seconds"].tap()
        tap("Start")
        XCTAssertTrue(text("You can leave the room now").waitForExistence(timeout: 3))
        shoot("\(font) 4 countdown")
        XCTAssertTrue(text("Tap anywhere to stop the sound").waitForExistence(timeout: 10))
        shoot("\(font) 5 playing")
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 10))
        shoot("\(font) 6 checked")
        tap("Continue")

        for next in ["Next: Spot 2", "Next: Spot 3", "See the results"] {
            tap("Start")
            XCTAssertTrue(app.buttons[next].waitForExistence(timeout: 20), next)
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
        tap("Show the chart")
        shoot("\(font) 10 one spot")
        try checkNothingIsCutOff("one spot")
    }

    func testMeasuringARoomInTheDefaultFont() throws { try measureARoom(dyslexic: false) }

    func testMeasuringARoomInOpenDyslexic() throws { try measureARoom(dyslexic: true) }

    /// SPEC.md section 3: one tap anywhere stops it, and nothing is kept.
    func testATapAnywhereStopsTheSound() {
        passTheWarning()
        makeAQuickRoom()
        tap("Measure Spot 1")
        tap("Skip the sound check")
        tap("Wait before the sound")
        app.buttons["5 seconds"].tap()
        tap("Start")
        XCTAssertTrue(text("Tap anywhere to stop the sound").waitForExistence(timeout: 15))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(text("Step 1 of 4").waitForExistence(timeout: 2))
        tap("Close")
        XCTAssertTrue(app.buttons["Measure Spot 1"].waitForExistence(timeout: 5))
    }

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
