import SwiftUI

@main
struct InkwellApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(container)
        }
    }
}

/// Placeholder until the Library feature lands (Phase 3). Phase 1 work happens in packages/InkEngine.
struct RootView: View {
    var body: some View {
        VStack(spacing: DesignTokens.Space.s3) {
            Text("library.empty.title")
                .font(DesignTokens.Font.notebookTitle)
                .foregroundStyle(DesignTokens.Color.ink)
            Text("library.empty.body")
                .font(DesignTokens.Font.body)
                .foregroundStyle(DesignTokens.Color.muted)
        }
        .padding(DesignTokens.Space.s6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.Color.background)
    }
}
