import SwiftUI

@main
struct HuayongICSApp: App {
    @StateObject private var router = AppRouter.shared
    @StateObject private var state  = AppState.shared

    var body: some SwiftUI.Scene {
        WindowGroup {
            rootView
                .environmentObject(router)
                .environmentObject(state)
                .preferredColorScheme(.dark)
        }
    }

    @ViewBuilder
    private var rootView: some View {
        #if os(iOS)
        MainShell()
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
        #else
        MainShell()
        #endif
    }
}
