import Testing
@testable import Inkwell

@Suite struct FeatureFlagsTests {
    @Test func backendFeaturesAreOffInV1() {
        let flags = FeatureFlags.v1
        #expect(!flags.sharing && !flags.liveCollaboration && !flags.communityDecks && !flags.marketplace)
        #expect(!flags.accountSignIn)
    }
}
