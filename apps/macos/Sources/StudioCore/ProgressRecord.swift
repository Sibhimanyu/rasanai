import Foundation

/// The engine's progress record: `progress.json` in the run folder, beside `session.json` (shape in
/// `skills/rasanai/contract/progress.md`). `crew.mjs` writes it after plan, each brief and each check; Studio reads it
/// for the phase and the crew member at work and never guesses either from Claude's transcript.
///
/// The decoder is tolerant: unknown fields are ignored, a missing field is empty, an unknown state reads as `planned`.
public struct ProgressRecord: Equatable, Sendable {
    public enum MemberState: String, Sendable {
        case planned, working, done, needsWork = "needs-work", notNeeded = "not-needed"
    }
    public enum PhaseState: String, Sendable { case planned, working, done }

    public struct PhaseEntry: Equatable, Sendable {
        public var name: String
        public var state: PhaseState
    }

    public struct Member: Equatable, Sendable, Identifiable {
        public var role: String
        public var key: String?
        /// The engine's phase name (`crew/plan.json`), not a Studio phase: map it with `ProgressRecord.studioPhase(forName:)`.
        public var phase: String
        public var state: MemberState
        public var started: Date?
        public var finished: Date?

        public var id: String { role + "/" + (key ?? "") }
        /// The crew character who presents this member (a key of `CrewRoles.keys`), nil for a role the cast does not know.
        public var character: String? { CrewRoles.character(forRole: role) }
        /// "Script writer (Bold)": the role in plain words, then its key.
        public var title: String {
            let words = role.replacingOccurrences(of: "-", with: " ")
            let base = words.prefix(1).uppercased() + words.dropFirst()
            guard let key, !key.isEmpty else { return base }
            return "\(base) (\(key))"
        }
    }

    public var version = 1
    public var updated: Date?
    /// The engine's current phase name; nil when there is no plan.
    public var phase: String?
    public var phases: [PhaseEntry] = []
    public var members: [Member] = []

    public init() {}

    /// nil when `data` is not a JSON object.
    public init?(data: Data) {
        guard let root = try? JSONDecoder().decode(JSONValue.self, from: data), case .object = root else { return nil }
        version = root["version"].number.map(Int.init) ?? 1
        updated = root["updated"].string.flatMap(DirectorTelemetry.parseDate)
        phase = root["phase"].string.flatMap { $0.isEmpty ? nil : $0 }
        phases = root["phases"].array.compactMap { row in
            guard let name = row["phase"].string else { return nil }
            return PhaseEntry(name: name, state: row["state"].string.flatMap(PhaseState.init(rawValue:)) ?? .planned)
        }
        members = root["members"].array.compactMap { row in
            guard let role = row["role"].string else { return nil }
            return Member(role: role, key: row["key"].string.flatMap { $0.isEmpty ? nil : $0 }, phase: row["phase"].string ?? "",
                          state: row["state"].string.flatMap(MemberState.init(rawValue:)) ?? .planned,
                          started: row["started"].string.flatMap(DirectorTelemetry.parseDate),
                          finished: row["finished"].string.flatMap(DirectorTelemetry.parseDate))
        }
    }

    /// `<run>/progress.json`, or nil when it is absent (a film made before the record existed) or unreadable.
    public static func load(run: URL) -> ProgressRecord? {
        (try? Data(contentsOf: fileURL(run: run))).flatMap(ProgressRecord.init(data:))
    }
    public static func fileURL(run: URL) -> URL { run.appendingPathComponent("progress.json") }

    /// Every engine phase name (the phases of `crew.mjs`'s plan) and the Studio phase it belongs to. The one place the two vocabularies meet.
    public static let phaseNames: [String: ProgressPhase] = {
        let table: [(ProgressPhase, [String])] = [
            (.research, ["research", "research-lead", "design-research", "brand-film", "footage-audit", "footage-log", "selects"]),
            (.script, ["creative-brief", "references", "reference-jury", "concepts", "concept-jury", "story", "story-edit", "story-escalate",
                       "story-plan", "story-revise", "treatments", "visual-writers", "sound-mode", "lyrics", "moves", "moves-jury", "moves-roughs"]),
            (.look, ["creative-revise-story", "design-systems", "design-system", "look-auto", "look-heroes", "look-series"]),
            (.plan, ["creative-revise-look", "concept-gate", "thumbs", "art", "character-design", "styleframes", "style-frames", "styleframes-call",
                     "styleframes-show", "style-match-boards", "frames-jury", "keyframes", "keyframes-review", "boards", "moments", "music-map",
                     "score", "cut", "proposal", "stage3d-font"]),
            (.animatic, ["animatic-draft", "storyboard-record", "audio-direction"]),
            (.build, ["build", "lead", "spike", "animate", "animate-graphics", "seams", "style-match-draft"]),
            (.check, ["review", "review-film", "ab-review"]),
            (.render, ["retrospective"]),
        ]
        var map: [String: ProgressPhase] = [:]
        for (phase, names) in table { for name in names { map[name] = phase } }
        return map
    }()

    /// The Studio phase for an engine phase name; nil for a name the table does not know.
    public static func studioPhase(forName name: String) -> ProgressPhase? { phaseNames[name.lowercased()] }

    /// The engine phase names in this record the table does not know (the top phase, the phase list and every member's phase).
    public var unknownPhaseNames: [String] {
        var seen = Set<String>(), out: [String] = []
        for name in [phase].compactMap({ $0 }) + phases.map(\.name) + members.map(\.phase) where !name.isEmpty {
            if Self.studioPhase(forName: name) == nil, seen.insert(name).inserted { out.append(name) }
        }
        return out
    }
}
