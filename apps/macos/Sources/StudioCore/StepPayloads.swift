import Foundation

// Step payloads (skills/rasanai/contract/payloads.md): what a step carries in session.json under `steps.<id>`.
// The engine (`scripts/lib/payloads.mjs`) shapes every payload it stores and fills the defaults; this file is the
// matching read side and the ONLY place in Studio where payload defaults live. Each view is built from the step's
// JSONValue, is read-only, and is tolerant: a missing or wrongly typed field becomes the same default the engine
// uses, so films saved before the engine shaped payloads still open. A step view never throws.

/// The fields every step may carry (`status`, `question`, `context`, `decision`, `recommended`, `sent`, `warnings`),
/// and the `options` pick list used by route, concept, voice, music and the generic panel.
public struct StepPayload: Equatable, Sendable {
    public let raw: JSONValue
    public init(_ raw: JSONValue) { self.raw = raw }

    public var status: String? { raw["status"].string }
    public var question: String? { raw["question"].string }
    public var context: String? { raw["context"].string }
    public var decision: String? { raw["decision"].string }
    /// The id Claude recommends (text or number in the file).
    public var recommended: String? { raw["recommended"].identifier }
    /// What the person already sent for this step, until the director consumes it.
    public var sent: JSONValue { raw["sent"] }
    public var sentValue: JSONValue { raw["sent"]["value"] }
    public var chosen: String? { raw["sent"]["value"].identifier }
    /// What the engine had to fix when it stored this payload (`steps.<id>.warnings`). Exposed only; Studio shows nothing for it yet.
    public var warnings: [String] { raw["warnings"].strings }
    public var unavailable: String? { raw["unavailable"].string }
    /// `options: [{id, label, ...}]`; `[]` when missing.
    public var options: [JSONValue] { raw["options"].array }

    /// The id to preselect: what was already sent, else Claude's pick, else `fallback`, else the first.
    public func initialChoice(ids: [String], fallback: String? = nil) -> String? {
        if let sent = chosen, ids.contains(sent) { return sent }
        if let rec = recommended, ids.contains(rec) { return rec }
        return fallback.flatMap { ids.contains($0) ? $0 : nil } ?? ids.first
    }

    /// The title of the option Claude recommends, found in whichever list the payload carries.
    public var recommendedTitle: String? {
        guard let id = recommended, !id.isEmpty else { return nil }
        for key in ["options", "suggestions", "menu", "looks", "stories", "cells"] {
            for item in raw[key].array where item["id"].identifier == id {
                if let name = item["title"].string ?? item["label"].string ?? item["name"].string { return name }
            }
        }
        return id
    }
}

/// `brief`: `fields` (`subject length_s kind aspect destination narration brand_name use_brand ...`), `choices`, `captures`, `findings`, `needs_source`.
public struct BriefPayload: Equatable, Sendable {
    public static let defaultLength = 45.0
    public static let defaultAspect = "16:9"
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    public var raw: JSONValue { common.raw }

    public var fields: [String: JSONValue] { raw["fields"].object }
    public var choices: JSONValue { raw["choices"] }
    public var kindChoices: [JSONValue] { raw["choices"]["kind"].array }
    public var captures: [JSONValue] { raw["captures"].array }
    public var findings: [JSONValue] { raw["findings"].array }
    public var subject: String { (raw["fields"]["subject"].string ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
    public var lengthSeconds: Double { raw["fields"]["length_s"].number ?? Self.defaultLength }
    public var aspect: String { raw["fields"]["aspect"].string ?? Self.defaultAspect }
    public var needsSource: Bool { raw["needs_source"].bool ?? false }
    /// The director asked what the video is about: it said so, or there is no subject yet.
    public var sourceWasAsked: Bool { needsSource || subject.isEmpty }
    /// A format the director pushed beside `fields` (older flows).
    public var pushedFormat: JSONValue { raw["format"] }
}

/// `brand`: `brand` (`roles` `{}`, `fonts`, `warnings`, `logo`, `modes`), `board`.
public struct BrandPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    public var raw: JSONValue { common.raw }

    /// The brand object; `.null` when the project has no brand reference.
    public var brand: JSONValue { raw["brand"] }
    public var hasBrand: Bool { if case .object(let o) = raw["brand"] { return !o.isEmpty }; return false }
    public var roles: [String: String] { raw["brand"]["roles"].object.compactMapValues { $0.string } }
    /// Fonts as `{role: family}` (or `{role: {family}}`); the list form carries no roles and shows nothing here.
    public var fonts: [String: String] {
        raw["brand"]["fonts"].object.compactMapValues { $0.string ?? $0["family"].string }
    }
    public var modes: [String] { raw["brand"]["modes"].strings }
    public var logo: JSONValue { raw["brand"]["logo"] }
    public var warningNotes: [JSONValue] { raw["brand"]["warnings"].array }
    public var name: String? { raw["brand"]["name"].string }
    /// Where the brand came from; `DESIGN.md` when not said.
    public var source: String { raw["brand"]["source"].string ?? "DESIGN.md" }
    public var board: String? { raw["board"].string }
    public var image: String? { raw["image"].string }
    /// The board when it is itself a picture.
    public var boardImage: String? {
        if let image { return image }
        if let board, ["png", "jpg", "jpeg", "webp"].contains((board as NSString).pathExtension.lowercased()) { return board }
        return nil
    }
}

/// `research`: findings, falling back to the older `notes` list. No engine shape (passes through).
public struct ResearchPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    public var raw: JSONValue { common.raw }
    public var findings: [(text: String, source: String?)] {
        let list = raw["findings"].array.isEmpty ? raw["notes"].array : raw["findings"].array
        return list.compactMap { item in
            if let text = item.string { return (text, nil) }
            guard let text = item["text"].string ?? item["finding"].string ?? item["title"].string else { return nil }
            return (text, item["source"].string ?? item["url"].string)
        }
    }
}

/// `footage`: `clips` and what the person already included.
public struct FootagePayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    public var clips: [JSONValue] { common.raw["clips"].array }
    public var sentInclude: [JSONValue] { common.raw["sent"]["value"]["include"].array }
}

/// `scenes`: `scenes`, `target_s`, `transition_default` (`"cut"`), `narrated` (`true`), `transitions`.
public struct ScenesPayload: Equatable, Sendable {
    public static let defaultTransition = "cut"
    /// The transition menu when the director sent none (Studio's own list; payloads.mjs has no default for it).
    public static let defaultMenu = ["cut", "crossfade", "blur-crossfade", "push-slide LEFT", "push-slide UP", "zoom-through", "squeeze"]
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    private var raw: JSONValue { common.raw }
    public var scenes: [JSONValue] { raw["scenes"].array }
    public var targetSeconds: Double? { raw["target_s"].number }
    public var transitionDefault: String { raw["transition_default"].string ?? Self.defaultTransition }
    public var narrated: Bool { raw["narrated"].bool ?? true }
    public var transitions: [String] {
        let given = raw["transitions"].strings
        return given.isEmpty ? Self.defaultMenu : given
    }
}

/// `reel`: `timeline`, `overlays`, `clips`, `video`, `captions`, `cut`.
public struct ReelPayload: Equatable, Sendable {
    /// The transition menu when the director sent none (Studio's own list; payloads.mjs has no default for it).
    public static let defaultMenu = ["auto", "cut", "dissolve", "wipe"]
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    private var raw: JSONValue { common.raw }
    public var timeline: [JSONValue] { raw["timeline"].array }
    public var overlays: [JSONValue] { raw["overlays"].array }
    public var clips: [JSONValue] { raw["clips"].array }
    /// `(name, duration)` for every clip that has a name; duration 0 when absent.
    public var clipCatalog: [(name: String, duration: Double)] {
        clips.compactMap { clip in clip["name"].string.map { ($0, clip["duration"].number ?? 0) } }
    }
    public var captions: JSONValue { raw["captions"] }
    public var video: String? { raw["video"].string }
    public var cut: JSONValue { raw["cut"] }
    public var hasCut: Bool { !raw["cut"]["clips"].array.isEmpty }
    public var transitions: [String] {
        let given = raw["transitions"].strings
        return given.isEmpty ? Self.defaultMenu : given
    }
}

/// `look` (and the older single-step `films` flow): `styles`, `films`, `hook`, `sub`.
public struct LookPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    private var raw: JSONValue { common.raw }
    public var styles: [JSONValue] { raw["styles"].array }
    public var films: [JSONValue] { raw["films"].array }
    /// The screen shows films (the older flow) when there are films and no styles.
    public var isFilms: Bool { !films.isEmpty && styles.isEmpty }
    public var recommended: String? { common.recommended }
    public var question: String { common.question ?? (isFilms ? "Which film do you want?" : "Find the right feeling.") }
    public var context: String? { common.context ?? raw["sub"].string }
    /// The pushed hook line, if any.
    public var hook: String? { raw["hook"].string }
    /// The hook shown for a look: the step's own hook, else the look's.
    public func hook(fallback itemHook: String?) -> String? { raw["hook"].string ?? itemHook }
    public var sound: JSONValue { raw["sound"] }
}

/// `story`: `stories`, `boards` (derived by the engine from the stories' shots when not pushed).
public struct StoryPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    public var stories: [JSONValue] { common.raw["stories"].array }
    public var recommended: String? { common.recommended }
    public var question: String { common.question ?? "Choose the story." }
    public var context: String? { common.context }
}

/// `styleframes`: `frames` (or the older `images` + `captions`), `heroes`, `sheet`, `unplaced_moments`, `concepts`.
public struct StyleframesStepPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    private var raw: JSONValue { common.raw }
    public var frames: [JSONValue] { raw["frames"].array }
    public var images: [JSONValue] { raw["images"].array }
    public var captions: [JSONValue] { raw["captions"].array }
    public var heroes: [String] { raw["heroes"].array.compactMap(\.identifier) }
    public var sheet: String? { raw["sheet"].string }
    public var recommended: String? { common.recommended }
    public var unplacedMoments: [JSONValue] { raw["unplaced_moments"].array }
    public var concepts: [JSONValue] { raw["concepts"].array }
}

/// `animatic`: `scenes`, `music` and `voice` (with `alternatives`), `video`, `audio`, `angles`.
public struct AnimaticPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    private var raw: JSONValue { common.raw }
    public var music: JSONValue { raw["music"] }
    public var voice: JSONValue { raw["voice"] }
    public var musicAlternatives: [JSONValue] { raw["music"]["alternatives"].array }
    public var voiceAlternatives: [JSONValue] { raw["voice"]["alternatives"].array }
    /// The audio file to play: the step's `audio`, else the music's file.
    public var audioPath: String? { raw["audio"].string ?? raw["music"]["file"].string }
    public var musicOffset: Double { raw["music"]["offset"].number ?? 0 }
    /// "Try a different story" is offered unless the director pushed `angles: false`.
    public var showsStory: Bool { raw["angles"].bool ?? true }
}

/// `render` and `final`: `video` or `videos`, `poster`, `studio`, `scenes`, `versions`, `changes`, `duration`, `version`.
public struct FinalPayload: Equatable, Sendable {
    public let common: StepPayload
    public init(_ raw: JSONValue) { common = StepPayload(raw) }
    private var raw: JSONValue { common.raw }
    public var videos: [String] { raw["videos"].strings }
    /// The newest video: the last of `videos`, else `video`.
    public var video: String? { videos.last ?? raw["video"].string }
    /// `video` first, then the last of `videos` (the session-level reading, e.g. the film's cover).
    public var playableVideo: String? { raw["video"].string ?? videos.last }
    /// The poster; `firstSceneThumbnail` when the step names none.
    public func poster(fallback firstSceneThumbnail: String?) -> String? { raw["poster"].string ?? firstSceneThumbnail }
    public func duration(fallback: Double) -> Double { raw["duration"].number ?? fallback }
    public var isDone: Bool { common.status == "done" }
    public var versions: [JSONValue] { raw["versions"].array }
    public var version: String? { raw["version"].identifier }
    public var studio: String? { raw["studio"].string }
    public var changes: [String] { raw["changes"].strings }
}
