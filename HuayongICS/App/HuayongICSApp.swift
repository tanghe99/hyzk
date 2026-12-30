import SwiftUI

@main
struct HuayongICSApp: App {
    @StateObject private var router = AppRouter.shared
    @StateObject private var state  = AppState.shared

    init() {
        // 后台保活：按持久化设置恢复（默认开启，后台/锁屏仍运行）
        BackgroundKeepAlive.shared.restore()
    }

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
        // 竖版：显示系统状态栏（灵动岛 / 时间 / 电量），内容自动避开安全区。
        // 横版时代是 statusBarHidden(true) + 负 padding 外扩，竖版不需要。
        MainShell()
        #else
        MainShell()
        #endif
    }
}
