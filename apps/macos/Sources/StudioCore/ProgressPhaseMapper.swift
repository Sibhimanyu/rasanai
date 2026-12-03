import Foundation

/// How a console step and a render command map to Studio's eight phases. Pure and unit-tested.
///
/// The film's phase while it runs comes from the engine's progress record (`ProgressRecord`, mapped by `ProgressRecord.phaseNames`).
/// The step mapping here is only the fallback for a film that has no record (made before it existed): the phase of the session's current step,
/// from the step list. Nothing here reads the director's transcript or wording.
public enum ProgressPhaseMapper {
    /// Phase of a console step name; nil for steps that do not map (so the engine ignores them).
    public static func phase(forStep step: String) -> ProgressPhase? {
        StepList.phase(of: step.lowercased()).flatMap(ProgressPhase.init(rawValue:))
    }

    /// The phase that begins when `step` is done, if any.
    public static func phaseStarted(whenDone step: String) -> ProgressPhase? {
        switch step.lowercased() {
        case "research": .script
        case "story", "concept": .look
        case "look", "films", "direction": .plan
        case "animatic": .build
        case "build": .render
        default: nil
        }
    }

    /// A render command: draft renders are `.draft`, anything else (`finish.mjs`, delivery quality) is `.final`; nil for a command that is no render.
    public static func renderKind(ofCommand command: String) -> RenderProgress.Kind? {
        let lower = command.lowercased()
        if lower.contains("finish.mjs") { return .final }
        guard lower.contains("hyperframes render") || lower.contains("hyperframes\" render") else { return nil }
        if lower.contains("--help") { return nil }
        let draft = lower.contains("--quality draft") || lower.contains("-q draft") || lower.contains("renders/draft")
        return draft ? .draft : .final
    }

    /// Typical working seconds per phase, calibrated on three real films (Oct 2026, work time only; used for "about N min left" until progress can be measured).
    public static func typicalSeconds(_ phase: ProgressPhase, quickResearch: Bool = false, filmSeconds: Double = 30) -> TimeInterval {
        switch phase {
        case .research: quickResearch ? 150 : 360
        case .script: 420
        case .look: 720
        case .plan: 720
        case .animatic: 120
        case .build: 1_500
        case .check: 1_200
        case .render: max(300, filmSeconds * 40)
        }
    }
}
