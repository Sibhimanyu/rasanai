import Foundation
import XCTest
@testable import StudioCore

final class CrewRolesTests: XCTestCase {
    func testEveryRoleHasOneOfTheSevenCharacters() {
        XCTAssertEqual(CrewRoles.roleCharacters.count, 32)
        for (role, key) in CrewRoles.roleCharacters { XCTAssertTrue(CrewRoles.keys.contains(key), role) }
        XCTAssertEqual(CrewRoles.character(forRole: "film-builder"), "laya")
        XCTAssertEqual(CrewRoles.character(forRole: "general-purpose"), nil)
        XCTAssertNil(CrewRoles.character(forRole: nil))
    }

    func testRoutesPanelsAndPhases() {
        XCTAssertEqual(CrewRoles.character(forRoute: .working), "ra")
        XCTAssertEqual(CrewRoles.character(forRoute: .brief), "tara")
        XCTAssertEqual(CrewRoles.character(forRoute: .story), "kavi")
        XCTAssertEqual(CrewRoles.character(forRoute: .look), "chitra")
        XCTAssertEqual(CrewRoles.character(forRoute: .animatic), "laya")
        XCTAssertEqual(CrewRoles.character(forRoute: .build), "laya")
        XCTAssertEqual(CrewRoles.character(forRoute: .final), "rasika")
        XCTAssertEqual(CrewRoles.character(forRoute: .panel("footage")), "mala")
        XCTAssertEqual(CrewRoles.character(forRoute: .panel("music")), "laya")
        XCTAssertEqual(CrewRoles.character(forStep: "storyboard"), "chitra")
        XCTAssertEqual(CrewRoles.character(forStep: "decisions"), "ra")
        let phases: [ProgressPhase: String] = [.research: "tara", .script: "kavi", .look: "chitra", .plan: "kavi",
                                               .animatic: "laya", .build: "laya", .check: "rasika", .render: "rasika"]
        for phase in ProgressPhase.allCases { XCTAssertEqual(CrewRoles.character(forPhase: phase), phases[phase], phase.rawValue) }
    }
}
