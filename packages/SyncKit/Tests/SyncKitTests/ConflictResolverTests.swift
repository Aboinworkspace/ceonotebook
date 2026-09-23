import Foundation
import Testing
@testable import SyncKit

@Suite struct ConflictResolverTests {
    private let page = UUID()

    private func version(_ hash: String, at seconds: TimeInterval, on device: String = "iPad") -> PageVersion {
        PageVersion(pageID: page, modifiedAt: Date(timeIntervalSince1970: seconds), deviceName: device, contentHash: hash)
    }

    @Test func identicalContentNeedsNothing() {
        #expect(ConflictResolver.resolve(local: version("a", at: 1), remote: version("a", at: 9), base: nil) == .keepLocal)
    }

    @Test func onlyRemoteChangedTakesRemote() {
        let base = version("a", at: 0)
        #expect(ConflictResolver.resolve(local: version("a", at: 0), remote: version("b", at: 5), base: base) == .takeRemote)
    }

    @Test func onlyLocalChangedKeepsLocal() {
        let base = version("a", at: 0)
        #expect(ConflictResolver.resolve(local: version("b", at: 5), remote: version("a", at: 0), base: base) == .keepLocal)
    }

    @Test func bothChangedNewerWinsAndOlderIsKept() {
        let local = version("b", at: 14 * 3600 + 2 * 60, on: "iPad")
        let remote = version("c", at: 14 * 3600 + 5 * 60, on: "iPhone")
        #expect(ConflictResolver.resolve(local: local, remote: remote, base: version("a", at: 0))
                == .conflict(winner: remote, loser: local))
    }

    @Test func tieBreaksTheSameWayOnBothDevices() {
        let ipad = version("b", at: 100, on: "iPad")
        let iphone = version("c", at: 100, on: "iPhone")
        let fromIPad = ConflictResolver.resolve(local: ipad, remote: iphone, base: nil)
        let fromIPhone = ConflictResolver.resolve(local: iphone, remote: ipad, base: nil)
        guard case .conflict(let winnerA, _) = fromIPad, case .conflict(let winnerB, _) = fromIPhone else {
            Issue.record("expected conflicts")
            return
        }
        #expect(winnerA == winnerB)
    }
}
