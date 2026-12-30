import SwiftUI

/// 全局配色（对照原版 APK 深色主题）
enum Theme {
    // 背景
    static let bg        = Color(hex: 0x131315)   // 页面底色（近黑）
    static let content   = Color(hex: 0x232326)   // 中间内容面板
    static let panel     = Color(hex: 0x2A2A2D)   // 深色左面板 / 行卡片
    static let panelDeep = Color(hex: 0x1E1E21)   // 弹窗底色
    static let panelSel  = Color(hex: 0x33383D)   // 选中行
    static let chip      = Color(hex: 0x3A3A3D)   // 智控模式按钮
    static let menuBg    = Color(hex: 0x9B9BA1)   // 左侧浅灰菜单底板
    static let menuItem  = Color(hex: 0xF2F2F4)   // 菜单项底色
    static let divider   = Color.white.opacity(0.10)

    // 品牌色
    static let accent    = Color(hex: 0x00E5E5)   // 青色（选中）
    static let logoBlue  = Color(hex: 0x2E7CF6)
    static let logoOrange = Color(hex: 0xF0893C)

    // 文字
    static let text      = Color.white
    static let textDim   = Color(hex: 0x9A9AA0)
    static let textMenu  = Color(hex: 0x2A2A2D)

    // 尺寸
    static let topBarHeight: CGFloat = 56
    static let bottomBarHeight: CGFloat = 68
    /// 左侧面板宽度：收窄到刚好容纳「正在播放」四个字
    static let leftPanelWidth: CGFloat = 84
    static let corner: CGFloat = 12
    /// 左右各向外拓展的宽度 ≈ 4mm。
    /// iPhone Air 横屏：显示 1260×2736 px @3x → 420pt 宽，对应物理宽度约 69.6mm，
    /// 1mm ≈ 6.03pt → 4mm ≈ 24pt。用负 padding 把内容推进原本的黑色安全区。
    static let sideExpand: CGFloat = 24
    /// 左侧外拓量 = 右侧 - 1mm（≈6pt），即 24 - 6 = 18pt。
    /// 左侧挨着灵动岛，留出 1mm 余量避免顶到岛。
    static let sideExpandLeft: CGFloat = 18
    /// 顶栏 / 底栏横向内边距（两者一致，保证顶栏右上按钮与底栏右端对齐）
    static let barHorizontal: CGFloat = 8

    /// 竖版左侧固定栏宽度（10 项：8 个功能 tab + 总亮度 + 总速度）
    static let railWidth: CGFloat = 88
    /// 竖版左侧栏单项高度（栏高 ÷ 10，运行时由 GeometryReader 计算）
    static let railItemHeight: CGFloat = 79

    /// 当前屏幕宽度（弹窗自适应用：竖版 430，横版 932）
    static var screenWidth: CGFloat {
        #if os(iOS)
        return UIScreen.main.bounds.width
        #else
        return 430
        #endif
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue:  Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - 统一弹窗规范（所有弹窗共用，自动适配窗口）

/// 弹窗尺寸档位。全部用**屏高比例**而非固定像素，
/// 因此任何机型 / 任何窗口大小下都会自动适配。
enum SheetSize {
    /// 小：确认、单行输入（约 1/3 屏高）
    case small
    /// 中：滑块、单字段编辑（约 1/2 屏高）
    case medium
    /// 大：多字段表单、列表（约 4/5 屏高）
    case large

    /// 屏高比例（夹在安全范围内，避免超出可用高度）
    var fraction: CGFloat {
        switch self {
        case .small:  return 0.34
        case .medium: return 0.52
        case .large:  return 0.82
        }
    }

    /// 允许用户拖到的高度档位（当前档 + 全屏）
    var detents: Set<PresentationDetent> {
        [.fraction(fraction), .large]
    }
}

extension View {
    /// 所有弹窗统一外观：屏高比例高度 + 拖拽条 + 统一底色/圆角。
    /// 用比例而非固定像素，保证不同窗口尺寸下都协调。
    func appSheet(_ size: SheetSize = .medium) -> some View {
        self
            .presentationDetents(size.detents)
            .presentationDragIndicator(.visible)
            #if os(iOS)
            .presentationBackground(Theme.panelDeep)
            .presentationCornerRadius(Theme.corner)
            #endif
    }

    /// 直接以「上拉到顶」的满屏形态呈现，不提供半屏档位（任务设置等字段较多的表单）
    func appFullSheet() -> some View {
        self
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            #if os(iOS)
            .presentationBackground(Theme.panelDeep)
            .presentationCornerRadius(Theme.corner)
            #endif
    }
}
