import SwiftUI

@main
struct HuayongICSApp: App {
    @StateObject private var router = AppRouter.shared
    @StateObject private var state = AppState.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(router)
                .environmentObject(state)
                .preferredColorScheme(.dark)
                .tint(.blue)
        }
    }
}

/// 根视图：侧边栏导航（对应前端左侧菜单）
struct RootView: View {
    @EnvironmentObject var router: AppRouter
    @StateObject private var locale = LocaleManager.shared

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationTitle("华用智控系统")
        } detail: {
            NavigationStack(path: $router.path) {
                DetailView()
                    .navigationDestination(for: AppRoute.self) { route in
                        RouteView(route: route)
                    }
            }
        }
        .onAppear {
            locale.initIfNeeded()
        }
    }
}

/// 侧边栏
struct SidebarView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared

    var body: some View {
        List(AppMenu.items, id: \.id) { item in
            Button {
                router.navigate(to: item.route)
            } label: {
                Label(LocaleManager.shared.t(item.titleKey), systemImage: item.icon)
                    .foregroundStyle(item.route == router.current ? Color.blue : Color.primary)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Label(connectionText, systemImage: state.isConnected ? "checkmark.circle.fill" : "xmark.circle")
                    .foregroundStyle(state.isConnected ? .green : .red)
                    .font(.caption)
                Text("v1.0.3")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(10)
        }
    }

    private var connectionText: String {
        switch state.connectionState {
        case .connected: return LocaleManager.shared.t("state.connected")
        case .connecting: return LocaleManager.shared.t("state.connecting")
        case .error: return LocaleManager.shared.t("state.error")
        case .disconnected: return LocaleManager.shared.t("state.disconnected")
        }
    }
}

/// 详情内容（根据路由）
struct DetailView: View {
    @EnvironmentObject var router: AppRouter
    var body: some View {
        RouteView(route: router.current)
    }
}

/// 路由 -> 视图
struct RouteView: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case .console, .consoleHome:          ConsoleHomeView()
        case .connectPage:                   ConnectPageView()
        case .lockMachine:                   LockMachineView()
        case .intelligence, .intelligenceScene, .intelligenceCreate:
            SceneView()
        case .electrical, .electricalDcontrol:
            ElectricalControlView()
        case .centralControl, .centralControlContral:
            CentralControlView()
        case .mixer, .mixerMain, .mixerMain2:
            MixerView()
        case .lights, .lightsTaken:           LightsView()
        case .music, .musicShow:             MusicView()
        case .video, .videoPlay:             VideoView()
        case .picture, .picturePlay:         PictureView()
        case .audio, .audioPlay:             AudioView()
        case .playback, .playbackHcontrol:    PlaybackView()
        case .transcribePlay, .transcribe:   TranscribeView()
        case .scheduledTasks, .scheduledTasksTaken:
            ScheduledTasksView()
        case .venue:                         VenueView()
        }
    }
}
