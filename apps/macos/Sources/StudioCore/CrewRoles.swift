import Foundation

/// Which crew character stands for which agent, step, panel or phase. Pure strings so it can be tested without any UI:
/// the app turns a key ("tara", "kavi", "chitra", "ra", "laya", "rasika", "mala") into a `CrewCharacter`.
/// Rasan, the mascot and the Director, is the answer for anything the crew do not own.
public enum CrewRoles {
    public static let keys = ["tara", "kavi", "chitra", "ra", "laya", "rasika", "mala"]

    /// The agent roles of `skills/rasanai/scripts/crew.mjs` (ROLES) and the character who presents each.
    public static let roleCharacters: [String: String] = [
        "product-researcher": "tara", "brand-researcher": "tara", "screens-researcher": "tara", "precedent-researcher": "tara",
        "local-scout": "tara", "research-lead": "tara", "design-researcher": "tara",
        "script-writer": "kavi", "treatment-writer": "kavi", "visual-writer": "kavi", "script-editor": "kavi", "lyricist": "kavi",
        "concept-critic": "kavi", "structure-critic": "kavi",
        "art-director": "chitra", "styleframe-designer": "chitra", "frame-designer": "chitra", "design-system-designer": "chitra",
        "frame-juror": "chitra", "ab-juror": "chitra", "brand-kit-builder": "chitra", "brand-film-analyst": "chitra",
        "motion-director": "laya", "move-inventor": "laya", "move-sketcher": "laya", "move-juror": "laya",
        "film-builder": "laya", "scene-animator": "laya",
        "critic": "rasika", "retrospective": "rasika",
        "footage-logger": "mala", "selects-producer": "mala", "footage-writer": "mala",
    ]

    /// Longest names first, so "script-writer" never loses to a shorter name that happens to be its prefix.
    private static let rolesByLength = roleCharacters.keys.sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }

    public static func character(forRole role: String?) -> String? {
        guard let role else { return nil }
        let name = role.lowercased()
        if let exact = roleCharacters[name] { return exact }
        // A keyed role ("critic-film-1", "script-writer-sure") belongs to its base role's character.
        if let base = rolesByLength.first(where: { name.hasPrefix($0 + "-") }) { return roleCharacters[base] }
        return nil
    }

    public static func character(forRoute route: StageRoute) -> String {
        switch route {
        case .working: "ra"
        case .brief: "tara"
        case .story: "kavi"
        case .look: "chitra"
        case .animatic, .build: "laya"
        case .final: "rasika"
        case .panel(let step): character(forStep: step)
        }
    }

    /// The character for a step name (the keys of the session's `steps`), "ra" for the ones nobody owns.
    public static func character(forStep step: String) -> String {
        let name = step.lowercased()
        return StepList.crew(of: name) ?? panelOnly[name] ?? "ra"
    }

    /// Panels that are not steps in the list.
    private static let panelOnly = ["local": "tara", "review": "rasika"]

    public static func character(forPhase phase: ProgressPhase) -> String {
        switch phase {
        case .research: "tara"
        case .script, .plan: "kavi"
        case .look: "chitra"
        case .animatic, .build: "laya"
        case .check, .render: "rasika"
        }
    }
}
