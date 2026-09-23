import Foundation

/// `manifest.json` at the root of a `.inkwell` package (docs/FILE_FORMAT.md).
///
/// Readers must accept manifests from newer app versions: unknown keys are ignored and missing
/// optional keys fall back to defaults. Only a higher `schemaVersion` than we understand is refused.
public struct Manifest: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public enum Paper: String, Codable, Sendable {
        case light, dark
    }

    public var schemaVersion: Int
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var updatedAt: Date
    public var pageOrder: [UUID]
    public var tags: [String]
    /// Paper tone for the whole notebook. Light by default, even in dark mode (ADR 0003).
    public var paper: Paper

    public init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date,
        updatedAt: Date? = nil,
        pageOrder: [UUID] = [],
        tags: [String] = [],
        paper: Paper = .light
    ) {
        schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.pageOrder = pageOrder
        self.tags = tags
        self.paper = paper
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        guard schemaVersion <= Self.currentSchemaVersion else {
            throw DocumentFormatError.newerSchema(schemaVersion)
        }
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
        pageOrder = try container.decodeIfPresent([UUID].self, forKey: .pageOrder) ?? []
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        // An unknown paper value from a newer version falls back to light rather than failing the notebook.
        paper = (try? container.decodeIfPresent(Paper.self, forKey: .paper)) ?? .light
    }

    public func encoded() throws -> Data {
        try Self.encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> Manifest {
        try decoder.decode(Manifest.self, from: data)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

public enum DocumentFormatError: Error, Equatable, Sendable {
    /// Written by a newer app. Keep the file untouched and ask the user to update.
    case newerSchema(Int)
}
