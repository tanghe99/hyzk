import Foundation
import SwiftUI

/// 对应前端 vue-router 的全部 31 条路由（从 08178af8-legacy.js 还原）
enum AppRoute: Hashable {
    case connectPage                     // /connectPage 连接页
    case console                         // /Console 控台连接页面
    case lockMachine                     // /LockMachine 锁机页面
    case consoleHome                     // /ConnectConsole 控台主页1
    case music                           // /music 播放音乐
    case musicShow                       // /music/show
    case video                           // /video 播放视频
    case videoPlay                       // /video/play
    case picture                         // /picture 播放图片
    case picturePlay                     // /picture/play
    case audio                           // /audio
    case audioPlay                       // /audio/play
    case playback                        // /playback 播放
    case playbackHcontrol                // /playback/Hcontrol 播放控制
    case transcribePlay                  // /transcribePlay 转写播放
    case transcribe                      // /transcribePlay/transcribe
    case mixer                           // /mixer 混音器
    case mixerMain                       // /mixer/MainInterface
    case mixerMain2                      // /mixer/MainInterface2
    case lights                          // /lights 灯光
    case lightsTaken                     // /lights/taken
    case electrical                      // /electricalEquipment 电器控制
    case electricalDcontrol              // /electricalEquipment/Dcontrol
    case intelligence                    // /intelligence 智能场景
    case intelligenceScene               // /intelligence/scene
    case intelligenceCreate              // /intelligence/create
    case centralControl                  // /centralControl 中控控制
    case centralControlContral           // /centralControl/contral
    case scheduledTasks                  // /scheduledTasks 定时任务
    case scheduledTasksTaken             // /scheduledTasks/taken
    case venue                           // 场地管理
}

/// 应用路由状态（Observable 单例，SwiftUI 全局导航）
final class AppRouter: ObservableObject {
    static let shared = AppRouter()
    @Published var current: AppRoute = .console
    @Published var path = NavigationPath()

    func navigate(to route: AppRoute) {
        current = route
        // 侧边栏切换时清空返回栈，由 DetailView 直接渲染 current
        path = NavigationPath()
    }

    func push(_ route: AppRoute) { path.append(route) }
    func pop() { if !path.isEmpty { path.removeLast() } }
    func reset() { path = NavigationPath(); current = .console }
}

/// 侧边栏菜单项（对应前端 meta.show 与左侧导航）
struct MenuItem: Identifiable, Hashable {
    let id = UUID()
    let titleKey: String
    let icon: String
    let route: AppRoute
    let showIndex: Int
}

enum AppMenu {
    /// 左侧主导航（按前端 meta.show 顺序）
    static let items: [MenuItem] = [
        MenuItem(titleKey: "nav.console", icon: "switch.2", route: .console, showIndex: 1),
        MenuItem(titleKey: "nav.playback", icon: "play.circle", route: .playback, showIndex: 2),
        MenuItem(titleKey: "nav.mixer", icon: "slider.horizontal.3", route: .mixer, showIndex: 3),
        MenuItem(titleKey: "nav.lights", icon: "lightbulb", route: .lights, showIndex: 4),
        MenuItem(titleKey: "nav.intelligence", icon: "sparkles", route: .intelligence, showIndex: 5),
        MenuItem(titleKey: "nav.electrical", icon: "powerplug", route: .electrical, showIndex: 6),
        MenuItem(titleKey: "nav.music", icon: "music.note", route: .music, showIndex: 7),
        MenuItem(titleKey: "nav.video", icon: "video", route: .video, showIndex: 8),
        MenuItem(titleKey: "nav.central", icon: "circle.grid.2x2", route: .centralControl, showIndex: 9),
        MenuItem(titleKey: "nav.scheduled", icon: "calendar", route: .scheduledTasks, showIndex: 10),
        MenuItem(titleKey: "nav.venue", icon: "building.2", route: .venue, showIndex: 11),
    ]
}
