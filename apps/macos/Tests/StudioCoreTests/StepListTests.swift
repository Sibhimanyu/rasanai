import Foundation
import XCTest
@testable import StudioCore

/// The step list the app reads (`skills/rasanai/contract/steps.json`) against the example sessions the contract ships.
final class StepListTests: XCTestCase {
    private var contract: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("skills/rasanai/contract")
    }

    func testEveryFixtureSessionCurrentStepResolvesInTheList() throws {
        let fixtures = contract.appendingPathComponent("fixtures")
        let folders = try FileManager.default.contentsOfDirectory(at: fixtures, includingPropertiesForKeys: nil)
            .filter { FileManager.default.fileExists(atPath: $0.appendingPathComponent("session.json").path) }
        XCTAssertFalse(folders.isEmpty)
        for folder in folders {
            let snapshot = try SessionSnapshot(data: Data(contentsOf: folder.appendingPathComponent("session.json")))
            let step = try XCTUnwrap(StepList.step(snapshot.currentStep), "\(folder.lastPathComponent): current \(snapshot.currentStep) is not in the list")
            XCTAssertFalse(step.label.isEmpty)
            XCTAssertFalse(step.crew.isEmpty)
        }
    }

    func testTheEmbeddedFallbackEqualsTheFile() throws {
        let file = StepList.load(from: contract.appendingPathComponent("steps.json"))
        XCTAssertEqual(StepList.embedded.steps, file.steps)
    }

    func testAMissingFileFallsBackToTheEmbeddedList() {
        XCTAssertEqual(StepList.load(from: URL(fileURLWithPath: "/nonexistent/steps.json")).ids, StepList.embedded.ids)
    }
}
