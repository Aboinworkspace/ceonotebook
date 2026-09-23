import Observation

/// Dependency container (CLAUDE.md §5). Every service is added as a protocol with a mock for tests.
@Observable
@MainActor
final class AppContainer {
    let featureFlags: FeatureFlags

    init(featureFlags: FeatureFlags = .v1) {
        self.featureFlags = featureFlags
    }
}

/// Local feature switches. Anything that needs the Phase 7 backend stays off in v1 (ADR 0002).
struct FeatureFlags: Sendable {
    var sharing: Bool
    var liveCollaboration: Bool
    var communityDecks: Bool
    var marketplace: Bool
    var accountSignIn: Bool

    static let v1 = FeatureFlags(
        sharing: false,
        liveCollaboration: false,
        communityDecks: false,
        marketplace: false,
        accountSignIn: false
    )
}
