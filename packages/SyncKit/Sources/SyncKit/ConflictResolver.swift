import Foundation

/// One device's copy of a page, as far as sync is concerned.
public struct PageVersion: Equatable, Sendable {
    public var pageID: UUID
    public var modifiedAt: Date
    public var deviceName: String
    /// Hash of the page's files. Equal hashes mean equal content, whatever the timestamps say.
    public var contentHash: String

    public init(pageID: UUID, modifiedAt: Date, deviceName: String, contentHash: String) {
        self.pageID = pageID
        self.modifiedAt = modifiedAt
        self.deviceName = deviceName
        self.contentHash = contentHash
    }
}

/// Last-writer-wins per page, keeping the losing edit as a conflict copy so no ink is ever lost.
public enum ConflictResolver {
    public enum Resolution: Equatable, Sendable {
        case keepLocal
        case takeRemote
        /// Keep `winner` in place and save `loser` as a copy next to it ("Two versions of this page").
        case conflict(winner: PageVersion, loser: PageVersion)
    }

    /// - Parameter base: the version both sides last agreed on, if known.
    public static func resolve(local: PageVersion, remote: PageVersion, base: PageVersion?) -> Resolution {
        if local.contentHash == remote.contentHash { return .keepLocal }
        if let base {
            if local.contentHash == base.contentHash { return .takeRemote }
            if remote.contentHash == base.contentHash { return .keepLocal }
        }
        // Both changed. Newer wins; ties break on device name so every device picks the same winner.
        let remoteWins = (remote.modifiedAt, remote.deviceName) > (local.modifiedAt, local.deviceName)
        return remoteWins ? .conflict(winner: remote, loser: local) : .conflict(winner: local, loser: remote)
    }
}
