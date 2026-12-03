import Foundation
import XCTest
@testable import StudioCore

/// `StepPayloads.swift` (the one place payload defaults live) against the example sessions the contract ships, and the brief Studio
/// puts in `director-job.json` against `contract/fixtures/seeded`.
final class StepPayloadsTests: XCTestCase {
    private var contract: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("skills/rasanai/contract")
    }
    private func fixture(_ name: String, _ file: String = "session.json") throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: contract.appendingPathComponent("fixtures/\(name)/\(file)")))
    }

    func testEveryFixtureSessionDecodesThroughEveryStepView() throws {
        let fixtures = contract.appendingPathComponent("fixtures")
        let folders = try FileManager.default.contentsOfDirectory(at: fixtures, includingPropertiesForKeys: nil)
            .filter { FileManager.default.fileExists(atPath: $0.appendingPathComponent("session.json").path) }
        XCTAssertFalse(folders.isEmpty)
        for folder in folders {
            let session = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: folder.appendingPathComponent("session.json")))
            for (_, payload) in session["steps"].object {
                // Every view accepts every payload; nothing may crash and the common fields read.
                _ = StepPayload(payload).recommendedTitle; _ = StepPayload(payload).warnings
                _ = BriefPayload(payload).sourceWasAsked; _ = BrandPayload(payload).fonts; _ = ResearchPayload(payload).findings
                _ = FootagePayload(payload).clips; _ = ScenesPayload(payload).transitions; _ = ReelPayload(payload).clipCatalog
                _ = LookPayload(payload).question; _ = StoryPayload(payload).question; _ = StyleframesStepPayload(payload).heroes
                _ = AnimaticPayload(payload).audioPath; _ = FinalPayload(payload).video
            }
        }
    }

    func testDefaultsMatchWhatTheEngineFillsInForAnEmptyPayload() {
        let empty = JSONValue.object([:])
        let scenes = ScenesPayload(empty)
        XCTAssertEqual(scenes.transitionDefault, "cut")
        XCTAssertTrue(scenes.narrated)
        XCTAssertTrue(scenes.scenes.isEmpty)
        XCTAssertNil(scenes.targetSeconds)
        XCTAssertEqual(BriefPayload(empty).lengthSeconds, 45)
        XCTAssertEqual(BriefPayload(empty).aspect, "16:9")
        XCTAssertTrue(BriefPayload(empty).sourceWasAsked)
        XCTAssertTrue(AnimaticPayload(empty).showsStory)
        XCTAssertEqual(AnimaticPayload(empty).musicOffset, 0)
        XCTAssertTrue(AnimaticPayload(empty).musicAlternatives.isEmpty)
        XCTAssertTrue(BrandPayload(empty).roles.isEmpty)
        XCTAssertFalse(BrandPayload(empty).hasBrand)
        XCTAssertEqual(LookPayload(empty).question, "Find the right feeling.")
        XCTAssertEqual(StoryPayload(empty).question, "Choose the story.")
        XCTAssertTrue(StepPayload(empty).options.isEmpty)
    }

    func testWronglyTypedFieldsFallBackToTheDefaults() {
        let bad = JSONValue.object(["narrated": .string("yes"), "transition_default": .number(3), "scenes": .string("x"), "angles": .number(0),
                                    "music": .string("loud"), "options": .object([:]), "videos": .string("a.mp4")])
        XCTAssertTrue(ScenesPayload(bad).narrated)
        XCTAssertEqual(ScenesPayload(bad).transitionDefault, "cut")
        XCTAssertTrue(ScenesPayload(bad).scenes.isEmpty)
        XCTAssertTrue(AnimaticPayload(bad).showsStory)
        XCTAssertNil(AnimaticPayload(bad).audioPath)
        XCTAssertTrue(StepPayload(bad).options.isEmpty)
        XCTAssertNil(FinalPayload(bad).video)
    }

    func testFixtureValuesAndFallbacksThatDependOnOtherKeys() throws {
        let scenes = ScenesPayload(try fixture("scenes")["steps"]["scenes"])
        XCTAssertFalse(scenes.scenes.isEmpty)
        XCTAssertEqual(scenes.transitionDefault, "cut")
        let animatic = AnimaticPayload(.object(["music": .object(["file": .string("m.mp3"), "offset": .number(2)])]))
        XCTAssertEqual(animatic.audioPath, "m.mp3", "audio falls back to the music file")
        XCTAssertEqual(AnimaticPayload(.object(["audio": .string("a.mp3"), "music": .object(["file": .string("m.mp3")])])).audioPath, "a.mp3")
        XCTAssertEqual(animatic.musicOffset, 2)
        XCTAssertFalse(AnimaticPayload(.object(["angles": .bool(false)])).showsStory)
        let final = FinalPayload(.object(["videos": .array([.string("v1.mp4"), .string("v2.mp4")]), "video": .string("v0.mp4")]))
        XCTAssertEqual(final.video, "v2.mp4")
        XCTAssertEqual(final.poster(fallback: "thumb.png"), "thumb.png")
        XCTAssertEqual(final.duration(fallback: 12), 12)
        let look = LookPayload(.object(["films": .array([.object(["id": .string("f1")])])]))
        XCTAssertTrue(look.isFilms)
        XCTAssertEqual(look.question, "Which film do you want?")
        XCTAssertEqual(look.hook(fallback: "the look's hook"), "the look's hook")
        XCTAssertEqual(StepPayload(.object(["warnings": .array([.string("scenes.scenes: missing")])])).warnings, ["scenes.scenes: missing"])
    }

    // MARK: The brief in director-job.json

    private func draftEquivalentToTheSeededFixture() -> FilmDraft {
        var draft = FilmDraft(brief: "A launch film for Atlas, the notes app that follows you across devices", duration: 30, aspect: "16:9", brand: "Atlas")
        draft.format = FormatPick(tile: "launch", option: "feature-launch", scope: "universal", kind: "feature launch")
        var sound = SoundDirection()
        sound.choose(voiceover: .with)
        draft.sound = sound
        return draft
    }

    func testTheJobBriefHasTheShapeOfTheSeededFixture() throws {
        let expected = try fixture("seeded", "director-job.json")["brief"]
        let brief = BriefSeed.jobBrief(title: "Atlas", draft: draftEquivalentToTheSeededFixture())
        XCTAssertEqual(Set(brief.object.keys), Set(expected.object.keys))
        for key in ["title", "subject", "length_s", "aspect", "format", "kind", "brand", "narration"] {
            XCTAssertEqual(brief[key], expected[key], key)
        }
        XCTAssertEqual(Set(brief["sound"].object.keys), Set(expected["sound"].object.keys))
        XCTAssertEqual(brief["sound"]["explicit"], expected["sound"]["explicit"])
        XCTAssertEqual(Set(brief["sound"]["choices"].object.keys).isSuperset(of: ["voiceover", "pace", "feeling", "effects", "music_source"]), true)
    }

    func testTheJobBriefIsOnlyATitleWithoutADraftAndNeverHasEmptyOptionalKeys() {
        XCTAssertEqual(BriefSeed.jobBrief(title: "T", draft: nil), .object(["title": .string("T")]))
        let plain = BriefSeed.jobBrief(title: "T", draft: FilmDraft(brief: "  A film "))
        XCTAssertEqual(plain["subject"].string, "A film")
        XCTAssertEqual(Set(plain.object.keys), ["title", "subject", "length_s", "aspect"])
    }

    func testThePlaceholderSessionIsBuiltFromTheBriefAndMatchesTheSeededFixture() throws {
        let job = try fixture("seeded", "director-job.json")
        let placeholder = BriefSeed.placeholder(brief: job["brief"], now: Date(timeIntervalSince1970: 0))
        let seeded = try fixture("seeded")
        XCTAssertEqual(placeholder["steps"]["brief"]["fields"], seeded["steps"]["brief"]["fields"])
        XCTAssertEqual(placeholder["steps"]["brief"]["status"], seeded["steps"]["brief"]["status"])
        XCTAssertEqual(placeholder["current"], seeded["current"])
        XCTAssertEqual(placeholder["title"], seeded["title"])
        XCTAssertEqual(placeholder["activity"].array.first?["msg"], seeded["activity"].array.first?["msg"])
        XCTAssertEqual(placeholder["working"]["msg"], seeded["working"]["msg"])
        XCTAssertNil(placeholder["updated"].string, "no top-level stamp: the real file always replaces it")
        XCTAssertEqual(BriefPayload(placeholder["steps"]["brief"]).subject, job["brief"]["subject"].string)
    }

    func testReadingASessionShowsThePlaceholderUntilTheRealFileAppears() throws {
        let run = FileManager.default.temporaryDirectory.appendingPathComponent("run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: run, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: run) }
        let transport = RunTransport(run: run)
        XCTAssertNil(transport.readSessionOrPlaceholder(), "no job, no session: nothing to show")
        let job = JSONValue.object(["brief": BriefSeed.jobBrief(title: "Tally", draft: FilmDraft(brief: "A film for Tally", duration: 30, aspect: "9:16", brand: nil))])
        try JSONEncoder().encode(job).write(to: run.appendingPathComponent("director-job.json"))
        let shown = try XCTUnwrap(transport.readSessionOrPlaceholder())
        XCTAssertFalse(shown.snapshot.isFresh)
        XCTAssertEqual(StageRouter.route(shown.snapshot), .working)
        XCTAssertEqual(shown.snapshot.step("brief")["fields"]["subject"].string, "A film for Tally")
        XCTAssertEqual(try XCTUnwrap(transport.readSessionOrPlaceholder()).data, shown.data, "stable until the real file appears")
        XCTAssertFalse(FileManager.default.fileExists(atPath: transport.sessionURL.path), "never written to disk")
        try Data(#"{"title":"Real","current":"story","steps":{}}"#.utf8).write(to: transport.sessionURL)
        XCTAssertEqual(transport.readSessionOrPlaceholder()?.snapshot.title, "Real")
    }
}
