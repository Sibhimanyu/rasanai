import XCTest
@testable import StudioCore

/// The progress record (`progress.json`) as the engine writes it: `skills/rasanai/contract/fixtures/progress/progress.json`.
final class ProgressRecordTests: XCTestCase {
    private func fixtureData() throws -> Data {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../..", isDirectory: true).standardizedFileURL
        return try Data(contentsOf: repo.appendingPathComponent("skills/rasanai/contract/fixtures/progress/progress.json"))
    }

    private func fixtureRecord() throws -> ProgressRecord { try XCTUnwrap(ProgressRecord(data: fixtureData())) }

    /// Shortly after the fixture's `updated`.
    private let fixtureNow = DirectorTelemetry.parseDate("2026-12-03T10:15:00.000Z")!
    private let session = #"{"title":"T","current":"research","steps":{}}"#

    func testDecodesTheContractFixture() throws {
        let record = try fixtureRecord()
        XCTAssertEqual(record.version, 1)
        XCTAssertEqual(record.phase, "concepts")
        XCTAssertEqual(record.phases.map(\.name), ["research", "concepts", "story"])
        XCTAssertEqual(record.phases.map(\.state), [.done, .working, .planned])
        XCTAssertEqual(record.members.count, 5)
        XCTAssertNil(record.members[0].key)
        let sure = record.members[1]
        XCTAssertEqual(sure.role, "script-writer")
        XCTAssertEqual(sure.key, "Sure")
        XCTAssertEqual(sure.state, .working)
        XCTAssertNotNil(sure.started)
        XCTAssertNil(sure.finished)
        XCTAssertEqual(sure.title, "Script writer (Sure)")
        XCTAssertEqual(sure.character, "kavi")
        XCTAssertEqual(record.members.map(\.state), [.done, .working, .needsWork, .planned, .notNeeded])
        XCTAssertTrue(record.unknownPhaseNames.isEmpty, "every phase name in the fixture is in the Studio mapping")
    }

    func testPhaseNamesMapToStudioPhases() {
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "research"), .research)
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "concepts"), .script)
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "story"), .script)
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "design-systems"), .look)
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "styleframes"), .plan)
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "animate"), .build)
        XCTAssertEqual(ProgressRecord.studioPhase(forName: "review"), .check)
        XCTAssertNil(ProgressRecord.studioPhase(forName: "no-such-phase"))
    }

    func testDecoderIsTolerant() throws {
        let record = try XCTUnwrap(ProgressRecord(data: Data(#"{"version":2,"extra":true,"phase":"mystery","members":[{"role":"critic","state":"weird"},{"state":"done"}]}"#.utf8)))
        XCTAssertEqual(record.members.count, 1, "a member with no role is dropped")
        XCTAssertEqual(record.members[0].state, .planned)
        XCTAssertEqual(record.unknownPhaseNames, ["mystery"])
        XCTAssertNil(ProgressRecord(data: Data("[]".utf8)))
        XCTAssertNil(ProgressRecord(data: Data("not json".utf8)))
    }

    func testSnapshotShowsTheRecordsPhaseAndMember() throws {
        let now = fixtureNow
        var engine = FilmProgressEngine()
        // The session's step says Research; the record says the Story concepts are being written, and the record wins.
        engine.update(session: try SessionSnapshot(data: Data(session.utf8)), now: now)
        engine.update(record: try fixtureRecord(), now: now)
        let snap = engine.snapshot(now: now)
        XCTAssertEqual(snap.currentPhase, .script)
        XCTAssertEqual(snap.summary(.research).state, .done)
        XCTAssertEqual(snap.summary(.script).state, .active)
        XCTAssertEqual(snap.summary(.look).state, .upcoming)
        let working = snap.crew.filter { $0.state == .running }
        XCTAssertEqual(working.map(\.name), ["Script writer (Sure)"])
        XCTAssertEqual(working.first?.role, "script-writer")
        XCTAssertEqual(snap.crew.first { $0.name == "Script writer (Bold)" }?.state, .failed, "needs-work")
        XCTAssertFalse(snap.crew.contains { $0.name == "Script writer (Wild)" }, "planned members are not crew yet")
        XCTAssertEqual(snap.now.detail, "Kavi · Script writer (Sure)")
        XCTAssertTrue(snap.activity.contains { $0.title == "Started: Script writer (Sure)" && $0.phase == .script })
        XCTAssertTrue(snap.activity.contains { $0.title == "Started: Product researcher" && $0.phase == .research })
    }

    func testAMissingRecordFallsBackToTheSessionStepsPhase() throws {
        let json = """
        {"title":"T","current":"look","steps":{"brief":{"status":"done","updated":"2026-10-06T08:31:13.687Z"},"research":{"status":"done","updated":"2026-10-06T08:38:22.877Z"},
         "story":{"status":"done","updated":"2026-10-06T08:48:34.000Z"},"look":{"status":"working","updated":"2026-10-06T08:49:00.000Z"}}}
        """
        var engine = FilmProgressEngine()
        let now = ProgressFixture.date("09:00:00.000")
        engine.update(session: try SessionSnapshot(data: Data(json.utf8)), now: now)
        engine.update(record: nil, now: now)
        let snap = engine.snapshot(now: now)
        XCTAssertEqual(snap.currentPhase, .look)
        XCTAssertTrue(snap.crew.isEmpty)
    }

    func testAnUnknownPhaseNameKeepsTheLastKnownPhase() throws {
        let now = fixtureNow
        var engine = FilmProgressEngine()
        engine.update(session: try SessionSnapshot(data: Data(session.utf8)), now: now)
        engine.update(record: try fixtureRecord(), now: now)
        engine.update(record: ProgressRecord(data: Data(#"{"version":1,"updated":"2026-12-03T10:20:00.000Z","phase":"mystery","members":[]}"#.utf8)), now: now)
        XCTAssertEqual(engine.snapshot(now: now).currentPhase, .script)
        XCTAssertEqual(engine.loggedUnknownPhases, ["mystery"])
    }
}
