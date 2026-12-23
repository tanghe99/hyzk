import SwiftUI

/// 底部工具栏功能入口（对照截图底部 6 个功能项）
enum BottomTab: Int, CaseIterable, Identifiable {
    case scene      = 0   // 智能场景
    case electrical = 1   // 电器控制
    case lights     = 2   // 灯光控制
    case lightShow  = 3   // 灯光秀
    case music      = 4   // 音乐播放
    case video      = 5   // 视频播放

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .scene:      return "智能场景"
        case .electrical: return "电器控制"
        case .lights:     return "灯光控制"
        case .lightShow:  return "灯光秀"
        case .music:      return "音乐播放"
        case .video:      return "视频播放"
        }
    }

    /// 图标（贴近原版线框图标）
    var icon: String {
        switch self {
        case .scene:      return "doc.on.doc"
        case .electrical: return "bolt.fill"
        case .lights:     return "figure.arms.open"
        case .lightShow:  return "waveform.path"
        case .music:      return "music.note"
        case .video:      return "film"
        }
    }
}

/// 左侧面板菜单项（图1 的 12 项）
struct LeftMenuItem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let action: MenuAction

    static let all: [LeftMenuItem] = [
        LeftMenuItem(title: "刷新",      action: .refresh),
        LeftMenuItem(title: "演出另存",   action: .saveAs),
        LeftMenuItem(title: "修改工程名", action: .renameProject),
        LeftMenuItem(title: "场地管理",   action: .venue),
        LeftMenuItem(title: "调试模式",   action: .debugMode),
        LeftMenuItem(title: "检查更新",   action: .checkUpdate),
        LeftMenuItem(title: "重启智控",   action: .reboot),
        LeftMenuItem(title: "关闭智控",   action: .shutdown),
        LeftMenuItem(title: "智控列表",   action: .consoleList),
        LeftMenuItem(title: "切换演出",   action: .switchShow),
        LeftMenuItem(title: "软件更新",   action: .appUpdate),
        LeftMenuItem(title: "固件更新",   action: .fwUpdate),
    ]
}

enum MenuAction: Equatable {
    case refresh, saveAs, renameProject, venue, debugMode, checkUpdate
    case reboot, shutdown, consoleList, switchShow, appUpdate, fwUpdate
}

/// 全局导航状态
final class AppRouter: ObservableObject {
    static let shared = AppRouter()

    @Published var tab: BottomTab = .lights
    @Published var brightness: Double = 0
    @Published var controlMode: String = "智控模式"
    /// true = 图1 功能菜单；false = 图2 深色筛选面板
    @Published var showMenu: Bool = true

    func select(_ t: BottomTab) { tab = t }
}
