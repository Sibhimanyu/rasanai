import Foundation

/// The brief handoff. A film started from Studio already has its brief (the New film box), so Studio puts it in the
/// run's `director-job.json` under `brief` (skills/rasanai/contract/payloads.md, "The director job"). The engine seeds
/// `session.json` from it on the run's first console command, so the web console never shows its "What's the video
/// about?" intake and the director never pushes `needs_source`. Studio never writes `session.json`.
///
/// Until that file exists Studio shows an in-memory session built from the same brief (`placeholder`), so "Reading your
/// brief" appears at once; the real file replaces it the moment it is written.
public enum BriefSeed {
    public static let activityMessage = "Reading your brief"

    public static func fields(for draft: FilmDraft) -> JSONValue {
        var fields: [String: JSONValue] = [
            "subject": .string(draft.brief.trimmingCharacters(in: .whitespacesAndNewlines)),
            "length_s": .number(Double(draft.duration)),
            "aspect": .string(draft.aspect),
        ]
        if let format = draft.format {
            fields["format"] = format.json
            if let kind = format.kind { fields["kind"] = .string(kind) }
        }
        if let brand = draft.brand, !brand.isEmpty {
            fields["brand_name"] = .string(brand)
            fields["use_brand"] = .bool(true)
        }
        if let sound = draft.sound {
            fields["sound"] = sound.json
            if sound.explicit.contains(SoundDirection.Key.voiceover) { fields["narration"] = sound.voiceover.narration }
        }
        return .object(fields)
    }

    /// The `brief` object for `director-job.json`: `{title, subject, length_s, aspect, format?, kind?, brand?, sound?, narration?}`.
    /// Without a draft it is only the title (the engine then starts a plain session). Built from `fields(for:)`, so it carries what the
    /// brief step would.
    public static func jobBrief(title: String, draft: FilmDraft?) -> JSONValue {
        var brief: [String: JSONValue] = ["title": .string(title)]
        guard let draft else { return .object(brief) }
        let fields = fields(for: draft).object
        brief["subject"] = fields["subject"]
        brief["length_s"] = fields["length_s"]
        brief["aspect"] = fields["aspect"]
        if let format = fields["format"] { brief["format"] = format }
        if let kind = fields["kind"] { brief["kind"] = kind }
        if let brand = fields["brand_name"] { brief["brand"] = brand }
        if let sound = fields["sound"] { brief["sound"] = sound }
        if let narration = fields["narration"] { brief["narration"] = narration }
        return .object(brief)
    }

    /// The session shown before the engine has written the real one, built from the job's `brief` the way the engine builds it.
    /// Never written to disk. Has no top-level `updated`, so the real file always replaces it.
    public static func placeholder(brief: JSONValue, now: Date) -> JSONValue {
        func text(_ value: JSONValue) -> String { (value.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        let title = text(brief["title"]).isEmpty ? "RasanAI" : text(brief["title"])
        var root: [String: JSONValue] = ["title": .string(title), "current": .string("brief"), "steps": .object([:])]
        let subject = text(brief["subject"])
        guard !subject.isEmpty else { return .object(root) }
        var fields: [String: JSONValue] = [
            "subject": .string(subject),
            "length_s": .number(brief["length_s"].number ?? BriefPayload.defaultLength),
            "aspect": .string(text(brief["aspect"]).isEmpty ? BriefPayload.defaultAspect : text(brief["aspect"])),
        ]
        if case .object = brief["format"] {
            fields["format"] = brief["format"]
            if !text(brief["kind"]).isEmpty { fields["kind"] = .string(text(brief["kind"])) }
        }
        if !text(brief["brand"]).isEmpty { fields["brand_name"] = .string(text(brief["brand"])); fields["use_brand"] = .bool(true) }
        if case .object = brief["sound"] {
            fields["sound"] = brief["sound"]
            if brief["narration"] != .null { fields["narration"] = brief["narration"] }
        }
        let stamp = iso(now)
        root["steps"] = .object(["brief": .object(["status": .string("working"), "fields": .object(fields), "updated": .string(stamp)])])
        root["activity"] = .array([.object(["t": .string(stamp), "msg": .string(activityMessage), "level": .string("info")])])
        root["working"] = .object(["msg": .string(activityMessage + "…"), "t": .string(stamp)])
        return .object(root)
    }

    private static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}
