import SwiftUI

/// 底部工具栏 10 个功能（对照原版 APK 底栏）
enum BottomTab: Int, CaseIterable, Identifiable {
    case scene      = 0   // 智能场景
    case electrical = 1   // 电器控制
    case lights     = 2   // 灯光控制
    case lightShow  = 3   // 灯光秀
    case music      = 4   // 音乐播放
    case video      = 5   // 视频播放
    case settings   = 6   // 设置
    case scheduled  = 7   // 定时任务
    case programs   = 8   // 节目管理
    case timeline   = 9   // 节目时间轴

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .scene:      return "智能场景"
        case .electrical: return "电器控制"
        case .lights:     return "灯光控制"
        case .lightShow:  return "灯光秀"
        case .music:      return "音乐播放"
        case .video:      return "视频播放"
        case .settings:   return "设置"
        case .scheduled:  return "定时任务"
        case .programs:   return "节目管理"
        case .timeline:   return "节目时间轴"
        }
    }

    var icon: String {
        switch self {
        case .scene:      return "sun.max"
        case .electrical: return "bolt.fill"
        case .lights:     return "figure.arms.open"
        case .lightShow:  return "waveform.path"
        case .music:      return "music.note"
        case .video:      return "film"
        case .settings:   return "gearshape.fill"
        case .scheduled:  return "list.bullet.rectangle"
        case .programs:   return "folder.fill"
        case .timeline:   return "rectangle.split.3x1"
        }
    }

    /// 该 tab 是否使用「列表 + 行卡片」的通用资源页
    var resourceKind: ResourceKind? {
        switch self {
        case .scene:      return .scene
        case .electrical: return .device
        case .lights:     return .light
        case .lightShow:  return .lightShow
        case .music:      return .music
        case .video:      return .video
        default:          return nil
        }
    }

    /// 底栏实际显示的项。
    /// 音乐播放与视频播放按要求隐藏（case 与页面代码保留，随时可恢复）。
    static var visibleCases: [BottomTab] {
        allCases.filter { $0 != .music && $0 != .video }
    }
}

/// 全局导航状态
final class AppRouter: ObservableObject {
    static let shared = AppRouter()

    @Published var tab: BottomTab = .lights
    @Published var brightness: Double = 100
    @Published var controlMode: ControlMode = .smart
    @Published var modeMenuOpen = false

    /// 左侧面板：true = 展开的 12 项菜单（点「全部」后）；false = 场地列表
    @Published var sideMenuExpanded = false

    /// 点左上角 logo 弹出的下拉菜单（场地列表 + 12 项）
    @Published var logoMenuOpen = false

    /// 左列表选中项名称（如「婚庆1」），右侧行卡片据此高亮
    @Published var selectedItemName: String?

    /// 场地管理页是否全屏显示
    @Published var showVenuePage = false

    /// 竖版：点左侧 tab 后弹出的资源列表（方案 B，替代横版的左侧 84pt 面板）
    @Published var resourcePickerOpen = false

    func select(_ t: BottomTab) {
        tab = t
        sideMenuExpanded = false
        selectedItemName = nil
    }
}

// MARK: - 资源列表名称（横版左面板与竖版弹窗共用）

/// 当前 tab 对应的可选资源名称。
/// 对照原版截图：场景 / 灯光秀 / 节目 / 定时任务各有自己的列表，
/// 灯光控制、电器控制、设置等回落到场地列表。
func resourceNames(for tab: BottomTab, state: AppState) -> [String] {
    switch tab {
    case .scene:
        return state.scenes.map(\.name)
    case .lightShow:
        return state.lightShows.map(\.name)
    case .programs, .timeline:
        return state.programs.map(\.name)
    case .scheduled:
        return state.tasks.map(\.name)
    default:
        return state.venues.map(\.name)
    }
}
