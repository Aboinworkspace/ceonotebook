import Foundation
import Testing
@testable import DocumentFormat

@Suite struct ManifestTests {
    private let created = Date(timeIntervalSince1970: 1_790_000_000)

    @Test func roundTrips() throws {
        let manifest = Manifest(title: "Chemistry", createdAt: created, pageOrder: [UUID(), UUID()], tags: ["neet"], paper: .dark)
        #expect(try Manifest.decode(manifest.encoded()) == manifest)
    }

    @Test func readsV1Fixture() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().appendingPathComponent("../../Fixtures/manifest-v1.json").standardized
        let manifest = try Manifest.decode(Data(contentsOf: url))
        #expect(manifest.title == "Physics — Kinematics")
        #expect(manifest.pageOrder.count == 2)
        #expect(manifest.tags == ["physics", "jee"])
        #expect(manifest.paper == .light)
    }

    @Test func toleratesFieldsFromNewerVersionsAndMissingOptionals() throws {
        let json = """
        {"schemaVersion": 1, "id": "6F9619FF-8B86-D011-B42D-00C04FC964FF",
         "createdAt": "2026-09-23T10:00:00Z", "paper": "sepia", "futureField": {"x": 1}}
        """
        let manifest = try Manifest.decode(Data(json.utf8))
        #expect(manifest.title.isEmpty)
        #expect(manifest.pageOrder.isEmpty)
        #expect(manifest.tags.isEmpty)
        #expect(manifest.paper == .light)
        #expect(manifest.updatedAt == manifest.createdAt)
    }

    @Test func refusesNewerSchema() {
        let json = """
        {"schemaVersion": 2, "id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "createdAt": "2026-09-23T10:00:00Z"}
        """
        #expect(throws: DocumentFormatError.newerSchema(2)) { try Manifest.decode(Data(json.utf8)) }
    }
}
