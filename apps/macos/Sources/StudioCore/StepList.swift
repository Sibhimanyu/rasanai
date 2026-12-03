import Foundation
import os

/// What each Director's Console step means, read from `skills/rasanai/contract/steps.json` (the one owner of that list).
/// Studio ships the file inside the bundled engine (`Engine/rasanai/contract/steps.json`); a development build reads the
/// repo checkout instead. If the file is missing or unreadable, an embedded copy of the list keeps the app working.
public struct StepList: Sendable {
    public struct Step: Codable, Equatable, Sendable {
        public let id: String
        public let stage: String
        public let phase: String
        public let label: String
        public let crew: String
        public let screen: String
        public let awaits: Bool
    }

    public let steps: [Step]
    /// Step ids in console order.
    public let ids: [String]
    private let byID: [String: Step]

    init(steps: [Step]) {
        self.steps = steps
        self.ids = steps.map(\.id)
        self.byID = Dictionary(steps.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The list, decoded once on first use.
    public static let shared: StepList = load()

    public func step(_ id: String) -> Step? { byID[id] }

    // Conveniences on the shared list.
    public static var ids: [String] { shared.ids }
    public static func step(_ id: String) -> Step? { shared.step(id) }
    public static func stage(of id: String) -> String? { shared.step(id)?.stage }
    public static func phase(of id: String) -> String? { shared.step(id)?.phase }
    public static func label(of id: String) -> String? { shared.step(id)?.label }
    public static func crew(of id: String) -> String? { shared.step(id)?.crew }
    public static func screen(of id: String) -> String? { shared.step(id)?.screen }
    public static func awaits(_ id: String) -> Bool? { shared.step(id)?.awaits }

    // MARK: Loading

    private struct File: Decodable { let steps: [Step] }
    private static let log = Logger(subsystem: "app.rasanai.studio", category: "StepList")

    /// `steps.json` in the bundled engine, else in the repo checkout this source file lives in.
    static var fileURL: URL? {
        let fm = FileManager.default
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("Engine/rasanai/contract/steps.json"),
           fm.fileExists(atPath: bundled.path) { return bundled }
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../..", isDirectory: true).standardizedFileURL
            .appendingPathComponent("skills/rasanai/contract/steps.json")
        return fm.fileExists(atPath: source.path) ? source : nil
    }

    static func load(from url: URL? = StepList.fileURL) -> StepList {
        if let url {
            do {
                let steps = try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).steps
                if !steps.isEmpty { return StepList(steps: steps) }
                log.error("steps.json has no steps; using the embedded list")
            } catch {
                log.error("could not read steps.json (\(error.localizedDescription, privacy: .public)); using the embedded list")
            }
        } else {
            log.error("steps.json not found; using the embedded list")
        }
        return embedded
    }

    /// Today's list, for when the file cannot be read.
    static let embedded = StepList(steps: [
        ("brief", "brief", "research", "Brief", "tara", "brief", true),
        ("research", "brief", "research", "Research", "tara", "panel", false),
        ("brand", "brief", "research", "Brand", "chitra", "panel", true),
        ("route", "brief", "research", "Workflow", "tara", "panel", true),
        ("footage", "brief", "research", "Footage", "mala", "panel", true),
        ("story", "story", "script", "Story", "kavi", "story", true),
        ("direction", "look", "look", "Style", "chitra", "look", true),
        ("films", "look", "look", "Films", "chitra", "look", true),
        ("concept", "story", "script", "Story", "kavi", "panel", true),
        ("scenes", "animatic", "plan", "Scenes", "kavi", "panel", true),
        ("look", "look", "look", "Look", "chitra", "look", true),
        ("motion", "look", "plan", "Motion", "laya", "panel", true),
        ("styleframes", "look", "plan", "Style frames", "chitra", "panel", true),
        ("animatic", "animatic", "animatic", "Storyboard", "laya", "animatic", true),
        ("reel", "animatic", "plan", "Cut", "mala", "panel", true),
        ("transitions", "look", "plan", "Transitions", "laya", "panel", true),
        ("voice", "animatic", "plan", "Voice", "laya", "panel", true),
        ("music", "animatic", "plan", "Music", "laya", "panel", true),
        ("keyframes", "animatic", "plan", "Key poses", "chitra", "panel", true),
        ("storyboard", "animatic", "plan", "Storyboard", "chitra", "panel", true),
        ("plan", "animatic", "plan", "Plan", "kavi", "panel", true),
        ("build", "animatic", "build", "Build", "laya", "build", false),
        ("render", "final", "render", "Final", "rasika", "final", true),
        ("final", "final", "render", "Final", "rasika", "final", true)
    ].map { Step(id: $0.0, stage: $0.1, phase: $0.2, label: $0.3, crew: $0.4, screen: $0.5, awaits: $0.6) })
}
