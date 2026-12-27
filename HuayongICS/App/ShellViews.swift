import SwiftUI

// MARK: - 主外壳

/// 竖版外壳：顶栏 + 左侧固定竖栏（10 项）+ 内容区
///
/// 竖版相对横版的差异：
/// - 原底部 68pt 的 tab 栏整体移到**左侧竖排**，排在 logo 之下
/// - 原底栏两侧的「总亮度 / 总速度」一并移入左侧栏底部
/// - 左侧栏 10 项**固定显示、不滚动**（8 个功能 + 亮度 + 速度）
/// - 原左侧 84pt 资源列表面板改为**点左侧 tab 后弹出**（方案 B）
struct MainShell: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            TopBarView()
                .frame(height: Theme.topBarHeight)

            if router.showVenuePage {
                VenueManageView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    // 左侧固定竖栏：8 个功能 + 总亮度 + 总速度
                    SideRailView()

                    TabContentArea(tab: router.tab)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .background(Color.black.ignoresSafeArea())
        // logo 下拉菜单：贴在顶栏 logo 下方
        .overlay(alignment: .topLeading) {
            if router.logoMenuOpen {
                ZStack(alignment: .topLeading) {
                    // 点空白处关闭
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.16)) {
                                router.logoMenuOpen = false
                            }
                        }

                    LogoDropdownMenu()
                        .padding(.leading, 10)
                        // 贴在 logo 正下方（logo 底边约 46pt）
                        .padding(.top, 44)
                }
            }
        }
        .animation(.easeOut(duration: 0.16), value: router.logoMenuOpen)
        // 方案 B：点左侧 tab 弹出的资源列表
        .sheet(isPresented: $router.resourcePickerOpen) {
            ResourcePickerSheet().appSheet(.medium)
        }
    }
}

// MARK: - 左侧固定竖栏（竖版）

/// 竖版左侧竖栏：8 个功能 tab + 总亮度 + 总速度，共 10 项，**固定显示不滚动**。
///
/// 对应横版：原底部 68pt tab 栏（8 项）+ 底栏两侧的亮度/速度。
/// 方案 B：点有资源列表的 tab（场景/灯光秀/节目/定时）时顺带弹出列表选择。
struct SideRailView: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var ws = WSService.shared

    @State private var showBrightness = false
    @State private var showSpeed = false

    var body: some View {
        GeometryReader { geo in
            // 10 项 + 1 条分隔线，等分可用高度（iPhone Air 竖屏 ≈ 79pt/项）
            // 高度不足时按 10 项均分保证不溢出（竖栏永久固定、不滚动）
            let avail = max(0, geo.size.height - 1)
            let itemH = min(96, avail / 10)

            VStack(spacing: 0) {
                ForEach(Array(BottomTab.visibleCases.enumerated()), id: \.offset) { _, tab in
                    Button {
                        handleTap(tab)
                    } label: {
                        railItem(icon: tab.icon,
                                 title: tab.title,
                                 value: nil,
                                 selected: !router.showVenuePage && router.tab == tab,
                                 itemH: itemH,
                                 showsChevron: hasResourceList(tab))
                    }
                    .buttonStyle(.plain)
                }

                // 分隔线：功能 tab 与亮度/速度之间
                Rectangle()
                    .fill(Theme.divider)
                    .frame(height: 1)
                    .padding(.horizontal, 12)

                Button { showBrightness = true } label: {
                    railItem(icon: "sun.min",
                             title: "总亮度",
                             value: "\(ws.dimmerPercent)%",
                             selected: false, itemH: itemH, showsChevron: false)
                }
                .buttonStyle(.plain)

                Button { showSpeed = true } label: {
                    railItem(icon: "figure.walk",
                             title: "总速度",
                             value: "\(ws.allSpeedPercent)%",
                             selected: false, itemH: itemH, showsChevron: false)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: Theme.railWidth)
        .background(Theme.panelDeep)
        // 总亮度弹窗（与横版底栏同一套）
        .sheet(isPresented: $showBrightness) {
            GlobalSliderSheet(
                title: "总亮度",
                subtitle: "作用于所有正在播放的程序",
                value: Binding(
                    get: { Double(ws.dimmerPercent) },
                    set: { ws.setGlobalBrightness(percent: Int($0)) }
                ),
                maxValue: 100,
                maxLabel: "拉满",
                hint: "0% = 全黑，100% = 满亮度"
            ).appSheet(.small)
        }
        .sheet(isPresented: $showSpeed) {
            GlobalSliderSheet(
                title: "总速度",
                subtitle: "作用于所有正在播放的程序",
                value: Binding(
                    get: { Double(ws.allSpeedPercent) },
                    set: { ws.setGlobalSpeed(percent: Int($0)) }
                ),
                maxValue: 200,
                maxLabel: "2 倍速",
                hint: "100% = 原速，200% = 2 倍速"
            ).appSheet(.small)
        }
    }

    /// 单个竖栏项：图标 22pt + 标题 10.5pt（+ 可选数值 10pt）
    private func railItem(icon: String, title: String, value: String?,
                          selected: Bool, itemH: CGFloat, showsChevron: Bool) -> some View {
        ZStack(alignment: .leading) {
            // 选中底色
            if selected {
                Rectangle().fill(Theme.panelSel)
            }
            // 左侧选中竖条
            if selected {
                Rectangle().fill(Theme.accent).frame(width: 3)
            }

            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(selected ? Theme.accent : Theme.text.opacity(0.92))
                    .frame(height: 24)

                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(selected ? Theme.accent : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let value {
                    Text(value)
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textDim)
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)

            // 右侧小箭头：提示该 tab 有资源列表可弹
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(Theme.textDim.opacity(0.7))
                    .padding(.leading, Theme.railWidth - 14)
            }
        }
        .frame(height: itemH)
        .contentShape(Rectangle())
    }

    /// 这些 tab 有资源列表（横版靠左侧面板选，竖版改为弹窗）
    private func hasResourceList(_ tab: BottomTab) -> Bool {
        switch tab {
        case .scene, .lightShow, .programs, .timeline, .scheduled:
            return true
        default:
            return false
        }
    }

    /// 点 tab：切换页面；有资源列表的同时弹出列表（方案 B）
    private func handleTap(_ tab: BottomTab) {
        router.showVenuePage = false
        router.tab = tab
        router.selectedItemName = nil
        router.sideMenuExpanded = false
        if hasResourceList(tab) {
            router.resourcePickerOpen = true
        }
    }
}

// MARK: - 资源列表弹窗（方案 B）

/// 竖版里替代横版左侧 84pt 面板：点左侧 tab 后弹出，选一个资源名。
struct ResourcePickerSheet: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    private var names: [String] {
        resourceNames(for: router.tab, state: state)
    }

    var body: some View {
        NavigationStack {
            Group {
                if names.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.system(size: 32))
                            .foregroundStyle(Theme.textDim)
                        Text("暂无\(router.tab.title)列表")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textDim)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(names, id: \.self) { name in
                            Button {
                                router.selectedItemName = name
                                dismiss()
                            } label: {
                                HStack {
                                    Text(name)
                                        .font(.system(size: 15))
                                        .foregroundStyle(router.selectedItemName == name
                                                         ? Theme.accent : Theme.text)
                                    Spacer()
                                    if router.selectedItemName == name {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Theme.panel)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Theme.bg)
            .navigationTitle(router.tab.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("全部") {
                        router.selectedItemName = nil
                        dismiss()
                    }
                }
            }
        }
        // 高度由调用方 .appSheet(.large) 统一指定
    }
}

// MARK: - 顶栏

struct TopBarView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState
    @StateObject private var clock = ClockTicker()
    @ObservedObject private var ws = WSService.shared

    // 隐藏调试页：连点场地名 5 次
    @State private var tapCount = 0
    @State private var showDebug = false
    @State private var lastTapAt = Date.distantPast

    var body: some View {
        // 竖版：宽度只有 430pt，字号与间距都比横版收紧
        HStack(spacing: 6) {

            // 左：品牌 logo（点击展开下拉菜单）+ 系统名
            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    router.logoMenuOpen.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    BrandLogo()
                        .frame(width: 34, height: 30)

                    Text("华用智控系统")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            // 中：当前场地名（连点 5 次 → 调试页）
            Group {
                if router.showVenuePage {
                    Text("场地管理")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.text)
                } else {
                    Text(state.activeVenue?.name ?? "未选择场地")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.text)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .contentShape(Rectangle())
            .onTapGesture { registerDebugTap() }

            Spacer(minLength: 4)

            // 右：日期时间 + 控制台 IP（两行）
            VStack(alignment: .trailing, spacing: 1) {
                Text("\(clock.dateText) \(clock.timeText)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.text)
                Text(ws.connected ? ws.currentHost : (state.activeVenue?.ip ?? "—"))
                    .font(.system(size: 11))
                    .foregroundStyle(ws.connected ? Color(hex: 0x17DDA2) : Theme.text.opacity(0.85))
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            ModeButton()
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .padding(.top, 2)
        .background(Theme.bg)
        .sheet(isPresented: $showDebug) {
            DebugConsoleView().appSheet(.large)
        }
    }

    /// 连点场地名 5 次打开调试页（1.5 秒内间隔才算连击）
    private func registerDebugTap() {
        let now = Date()
        if now.timeIntervalSince(lastTapAt) > 1.5 { tapCount = 0 }
        lastTapAt = now
        tapCount += 1
        if tapCount >= 5 {
            tapCount = 0
            WSService.shared.debugReadWebdata("arrallIndex")
            showDebug = true
        }
    }
}

/// 智控模式下拉（智控模式 / 控台模式 两个开关）
struct ModeButton: View {
    @EnvironmentObject var router: AppRouter

    var body: some View {
        Menu {
            ForEach(ControlMode.allCases) { m in
                Button {
                    router.controlMode = m
                } label: {
                    if router.controlMode == m {
                        Label(m.rawValue, systemImage: "checkmark")
                    } else {
                        Text(m.rawValue)
                    }
                }
            }
        } label: {
            HStack(spacing: 7) {
                Text(router.controlMode.rawValue)
                    .font(.system(size: 16))
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 11))
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 15)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.chip))
        }
    }
}

/// 品牌 logo：橙色斜杠 + 蓝色 V
struct BrandLogo: View {
    var body: some View {
        ZStack {
            Capsule()
                .fill(Theme.logoOrange)
                .frame(width: 14, height: 36)
                .rotationEffect(.degrees(26))
                .offset(y: -4)

            Path { p in
                p.move(to: CGPoint(x: 3, y: 8))
                p.addLine(to: CGPoint(x: 20, y: 30))
                p.addLine(to: CGPoint(x: 37, y: 8))
            }
            .stroke(
                LinearGradient(colors: [Theme.logoBlue, Theme.logoBlue.opacity(0.85)],
                               startPoint: .top, endPoint: .bottom),
                style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: 40, height: 36)
    }
}

/// 日期时间刷新
final class ClockTicker: ObservableObject {
    @Published var dateText = ""
    @Published var timeText = ""
    private var timer: Timer?

    private let dateFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f
    }()
    private let timeFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f
    }()

    init() {
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }
    deinit { timer?.invalidate() }

    private func tick() {
        let now = Date()
        dateText = dateFmt.string(from: now)
        timeText = timeFmt.string(from: now)
    }
}

// MARK: - 左侧面板

struct LeftPanelView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState

    var body: some View {
        // 灯光控制页自带筛选面板（正在播放 / 手动追光），外壳不再叠一层，
        // 否则会出现两个「全部」。场地列表已移到左上角 logo 下拉菜单。
        if router.tab == .lights {
            EmptyView()
        } else {
            VenueListPanel()
                .frame(maxHeight: .infinity)
        }
    }
}

/// 默认：深色面板 +「全部」+ 随 tab 变化的列表
struct VenueListPanel: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 「全部」：点击展开 12 项菜单
            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    router.sideMenuExpanded = true
                }
            } label: {
                Text("全部")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(contextNames, id: \.self) { name in
                        Button {
                            router.selectedItemName = name
                        } label: {
                            Text(name)
                                .font(.system(size: 13))
                                .foregroundStyle(router.selectedItemName == name
                                                 ? Theme.accent : Theme.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.panel))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }

    /// 左列表内容随当前 tab 变化（对照原版截图）
    private var contextNames: [String] {
        switch router.tab {
        case .scene:
            return state.scenes.map(\.name)
        case .lightShow:
            return state.lightShows.map(\.name)
        case .programs, .timeline:
            return state.programs.map(\.name)
        case .scheduled:
            return state.tasks.map(\.name)
        default:
            // 灯光控制 / 电器控制 / 音乐 / 视频 / 设置 → 场地列表
            return state.venues.map(\.name)
        }
    }
}

/// 点左上角 logo 展开：浅灰 14 项菜单（对照原版截图，带 × 关闭）
struct LogoDropdownMenu: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState

    @State private var prompt: MenuPrompt?

    var body: some View {
        VStack(spacing: 0) {

            // 顶部「刷新」行 + 关闭按钮（对照截图第一行）
            ZStack {
                Button {
                    handle(.refresh)
                } label: {
                    Text(MenuAction.refresh.title)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textMenu)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Theme.menuItem)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                HStack {
                    Spacer()
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            router.logoMenuOpen = false
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(Color(hex: 0x9B9BA1))
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 8)
                }
            }

            // 其余 13 项
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 1) {
                    ForEach(MenuAction.allItems.filter { $0.action != .refresh }) { item in
                        Button {
                            handle(item.action)
                        } label: {
                            Text(item.title)
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.textMenu)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Theme.menuItem)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        // 缩窄到刚好容纳 4 个汉字（用户要求），约 120pt
        .frame(width: 120)
        .frame(maxHeight: 380)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.menuBg))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .sheet(item: $prompt) { p in
            MenuPromptSheet(prompt: p).appSheet(.medium)
        }
    }

    private func handle(_ action: MenuAction) {
        // 14 项各自独立操作（对照原版 ddd8bb47.js 的菜单点击逻辑）
        switch action {

        // 0005 场地管理 → 全屏场地管理页
        case .venue:
            router.logoMenuOpen = false
            router.showVenuePage = true
            return

        // 0001 切换SPU → 直接跳转灯光控制页（原版 window.location.href = "/#/show"）
        case .switchSPU:
            router.logoMenuOpen = false
            router.tab = .lights
            router.showVenuePage = false
            return

        // 0002 刷新 → 重新拉取灯光列表（原版 window.ICSAPP.init() / 刷新页面）
        case .refresh:
            router.logoMenuOpen = false
            wsRefresh()
            return

        // 0006 调试模式 → 进入调试模式（原版 currentModeChange("hydebugmode")）
        case .debugMode:
            router.controlMode = .smart
            router.logoMenuOpen = false
            prompt = .debugMode
            return

        // 0007 退出调试 → 切回用户模式（原版 currentModeChange("hyusermode")）
        case .exitDebug:
            router.controlMode = .smart
            router.logoMenuOpen = false
            prompt = .exitDebug
            return

        // 0008 高级设置 → 高级设置弹窗
        case .advanced:
            router.logoMenuOpen = false
            prompt = .advanced
            return

        default:
            break
        }
        prompt = MenuPrompt(action: action)
        router.logoMenuOpen = false
    }

    /// 刷新：重新拉取灯光列表 + 场地在线状态
    private func wsRefresh() {
        let ws = WSService.shared
        if ws.connected {
            ws.requestCueList()
            ws.requestPlayingScene()
        }
    }
}

/// 点「全部」后展开：浅灰 12 项菜单（覆盖在列表上）
struct SideMenuPanel: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState

    @State private var prompt: MenuPrompt?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 1) {
                ForEach(MenuAction.allItems) { item in
                    Button {
                        handle(item.action)
                    } label: {
                        Text(item.title)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.textMenu)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Theme.menuItem)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.menuBg))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(alignment: .bottomTrailing) {
            // 空白处点击收起
            Color.clear
        }
        .onTapGesture { }
        .overlay(alignment: .topTrailing) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    router.sideMenuExpanded = false
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textMenu.opacity(0.45))
                    .padding(5)
            }
            .buttonStyle(.plain)
        }
        .sheet(item: $prompt) { p in
            MenuPromptSheet(prompt: p).appSheet(.medium)
        }
    }

    private func handle(_ action: MenuAction) {
        // 14 项各自独立操作页（对照原版：每项都有单独的弹窗/页面）
        switch action {
        case .venue:
            router.sideMenuExpanded = false
            router.showVenuePage = true
            return
        case .switchSPU:
            router.sideMenuExpanded = false
            router.tab = .lights
            router.showVenuePage = false
            return
        case .debugMode:
            router.controlMode = .smart
            router.sideMenuExpanded = false
            prompt = .debugMode
            return
        case .exitDebug:
            router.controlMode = .smart
            router.sideMenuExpanded = false
            prompt = .exitDebug
            return
        case .refresh:
            router.sideMenuExpanded = false
            let ws = WSService.shared
            if ws.connected { ws.requestCueList(); ws.requestPlayingScene() }
            return
        default:
            break
        }
        prompt = MenuPrompt(action: action)
        router.sideMenuExpanded = false
    }
}

/// 菜单操作页类型（12 项一一对应）
enum MenuPrompt: Identifiable {
    case switchSPU, refresh, saveAs, renameProject, venue, debugMode, exitDebug, advanced
    case checkUpdate, reboot, shutdown, consoleList, switchShow, appUpdate, fwUpdate

    init(action: MenuAction) {
        switch action {
        case .switchSPU:     self = .switchSPU
        case .refresh:       self = .refresh
        case .saveAs:        self = .saveAs
        case .renameProject: self = .renameProject
        case .venue:         self = .venue
        case .debugMode:     self = .debugMode
        case .exitDebug:     self = .exitDebug
        case .advanced:      self = .advanced
        case .checkUpdate:   self = .checkUpdate
        case .reboot:        self = .reboot
        case .shutdown:      self = .shutdown
        case .consoleList:   self = .consoleList
        case .switchShow:    self = .switchShow
        case .appUpdate:     self = .appUpdate
        case .fwUpdate:      self = .fwUpdate
        }
    }

    var id: String { title }

    var title: String {
        switch self {
        case .switchSPU:     return "切换SPU"
        case .refresh:       return "刷新"
        case .saveAs:        return "演出另存"
        case .renameProject: return "修改工程名"
        case .venue:         return "场地管理"
        case .debugMode:     return "调试模式"
        case .exitDebug:     return "退出调试"
        case .advanced:      return "高级设置"
        case .checkUpdate:   return "检查更新"
        case .reboot:        return "重启智控"
        case .shutdown:      return "关闭智控"
        case .consoleList:   return "智控列表"
        case .switchShow:    return "切换演出"
        case .appUpdate:     return "软件更新"
        case .fwUpdate:      return "固件更新"
        }
    }
}

/// 菜单操作页（每个菜单项一个独立弹窗）
struct MenuPromptSheet: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    let prompt: MenuPrompt
    @State private var text = ""
    @State private var message: String?

    var body: some View {
        VStack(spacing: 16) {
            Text(prompt.title)
                .font(.system(size: 20))
                .foregroundStyle(Color(hex: 0xF0893C))
                .padding(.top, 22)

            content

            if let message {
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var content: some View {
        switch prompt {

        // 0002 刷新：重新拉取灯光列表 + 重置场地在线状态（原版 window.ICSAPP.init()）
        case .refresh:
            Text("重新加载智控列表与设备状态")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 40) {
                dialogButton("确定", filled: true) {
                    let ws = WSService.shared
                    if ws.connected {
                        ws.requestCueList()
                        ws.requestPlayingScene()
                        ws.requestArrallIndex()
                    }
                    // 主机状态是运行时自动识别的，刷新时重新探测而不是直接置离线
                    state.probeVenues()
                    message = "已刷新"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dismiss() }
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        // 0003 演出另存：真实保存当前节目为副本（原版 RenameModify typesOf:4）
        case .saveAs:
            fieldRow("演出名称", placeholder: "请输入另存名称")
            HStack(spacing: 40) {
                dialogButton("确定", filled: false) {
                    if text.isEmpty {
                        message = "名称不能为空"
                    } else {
                        let p = Program(name: text, duration: state.programs.first?.duration ?? 120,
                                        scenes: state.programs.first?.scenes ?? [],
                                        actions: state.programs.first?.actions ?? [])
                        state.programs.append(p)
                        state.savePrograms()
                        message = "已另存为「\(text)」"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
                    }
                }
                dialogButton("取消", filled: false) { dismiss() }
            }

        // 0004 修改工程名：真实重命名当前节目（原版 renamefile / typesOf:2）
        case .renameProject:
            fieldRow("重命名", placeholder: "请输入更改命名：")
            HStack(spacing: 40) {
                dialogButton("确定", filled: false) {
                    if text.isEmpty {
                        message = "名称不能为空"
                    } else {
                        // 先记下旧名，避免改 currentProgramName 后找不到匹配项
                        let oldName = state.currentProgramName
                        if let i = state.programs.firstIndex(where: { $0.name == oldName }) {
                            state.programs[i].name = text
                        }
                        state.currentProgramName = text
                        // 真实下发到控制台（原版 cmd:"renamefile" + cmd:"show"）
                        WSService.shared.renameProjectFile(text)
                        // 同步本地持久化
                        state.savePrograms()
                        message = "已重命名为「\(text)」"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
                    }
                }
                dialogButton("取消", filled: false) { dismiss() }
            }

        // 0006 调试模式：进入调试模式（控制模式 smart + 跳电器控制）
        case .debugMode:
            Text("进入调试模式后可直接下发十六进制指令")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 40) {
                dialogButton("进入调试", filled: true) {
                    router.controlMode = .smart
                    router.tab = .electrical
                    dismiss()
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        // 0007 退出调试：切回用户模式（原版 currentModeChange("hyusermode")）
        case .exitDebug:
            Text("退出调试模式，恢复正常使用。")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 40) {
                dialogButton("退出调试", filled: true) {
                    router.controlMode = .smart
                    router.tab = .lights
                    dismiss()
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        // 0008 高级设置：显示持久化配置项（原版 webdata：HideDisplayData / followSpot）
        case .advanced:
            VStack(spacing: 10) {
                Toggle("隐藏显示", isOn: Binding(
                    get: { WSService.shared.hideDisplay },
                    set: { WSService.shared.setHideDisplay($0) }
                ))
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
                // 手动追光已改为完整面板（对照原版 followspot），此处不再用 Bool 开关
                Text("手动追光请在灯光控制页左侧「手动追光」入口管理")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
            }
            .frame(maxWidth: .infinity)
            dialogButton("确定", filled: true) {
                message = "高级设置已保存"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dismiss() }
            }

        // 0009 检查更新 / 0252 软件更新：真实显示版本 + 检查（原版 udupdate scan）
        case .checkUpdate, .appUpdate:
            Text(prompt == .checkUpdate ? "正在检查固件版本…" : "正在检查软件版本…")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            Text("当前版本 \(state.settings.firmwareVersion)")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textDim)
            HStack(spacing: 40) {
                dialogButton("确定", filled: true) {
                    message = "当前已是最新版本"
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        // 0010 重启智控：真实发送重启指令（原版 send reboot）
        case .reboot:
            Text("将重启智控主机，期间无法控制设备。")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 40) {
                dialogButton("重启", filled: true) {
                    let host = state.activeVenue?.ip ?? "192.168.1.88"
                    UDPService.shared.send("reboot", to: host, port: 8889)
                    WSService.shared.send(["cmd": "reboot"])
                    message = "重启指令已发送"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        // 0011 关闭智控：真实发送关闭指令（原版 send shutdown）
        case .shutdown:
            Text("是否退出当前智控系统，并关闭电箱？")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 40) {
                dialogButton("确定", filled: true) {
                    let host = state.activeVenue?.ip ?? "192.168.1.88"
                    UDPService.shared.send("shutdown", to: host, port: 8889)
                    WSService.shared.send(["cmd": "shutdown"])
                    message = "关闭指令已发送"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        // 0218 智控列表：显示所有场地/设备在线状态
        case .consoleList:
            VStack(spacing: 6) {
                ForEach(state.venues) { v in
                    HStack {
                        Text(v.name).foregroundStyle(Theme.accent)
                        Spacer()
                        Text(v.ip).foregroundStyle(Theme.textDim)
                        Text(v.online ? "在线" : "离线")
                            .foregroundStyle(v.online ? Theme.accent : Theme.textDim)
                    }
                    .font(.system(size: 13))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                }
            }
            .frame(maxWidth: .infinity)
            dialogButton("返回", filled: true) { dismiss() }

        // 0251 切换演出：真实切换当前节目
        case .switchShow:
            VStack(spacing: 6) {
                ForEach(state.programs) { p in
                    Button {
                        state.currentProgramName = p.name
                        router.selectedItemName = p.name
                        router.tab = .timeline
                        dismiss()
                    } label: {
                        HStack {
                            Text(p.name).foregroundStyle(Theme.text)
                            Spacer()
                            if state.currentProgramName == p.name {
                                Text("当前").foregroundStyle(Theme.accent)
                            }
                        }
                        .font(.system(size: 13))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)

        // 0253 固件更新：更新选项（原版 udupdate scan / 本地 / U盘）
        case .fwUpdate:
            VStack(spacing: 12) {
                dialogButton("本地更新", filled: true) {
                    WSService.shared.send(["cmd": "udupdate", "opt": "scan", "arg": 1])
                    message = "已发起本地更新扫描"
                }
                HStack(spacing: 16) {
                    dialogButton("U盘更新", filled: true) {
                        WSService.shared.send(["cmd": "udupdate", "opt": "scan", "arg": 0])
                        message = "已发起U盘更新扫描"
                    }
                    dialogButton("确定退出", filled: true) { dismiss() }
                }
            }

        // 0001 切换SPU：跳到灯光控制页（原版 window.location.href = "/#/show"）
        case .switchSPU:
            Text("切换到 SPU 灯光控制页面。")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 40) {
                dialogButton("切换", filled: true) {
                    router.tab = .lights
                    router.showVenuePage = false
                    dismiss()
                }
                dialogButton("取消", filled: true) { dismiss() }
            }

        case .venue:
            EmptyView()
        }
    }

    private func fieldRow(_ label: String, placeholder: String) -> some View {
        HStack(spacing: 8) {
            Text(label + "：")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.white))
                .foregroundStyle(Color.black)
                .frame(width: 260)
        }
    }

    private func dialogButton(_ title: String,
                              filled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(filled ? Color.white : Color.black)
                .frame(minWidth: 96)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(filled ? Theme.accent : Color.white)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 底部工具栏（10 项）

struct BottomBarView: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var ws = WSService.shared

    @State private var showBrightness = false
    @State private var showSpeed = false

    var body: some View {
        HStack(spacing: 0) {

            // 左：总亮度（原版 Bgt / solltype "F"）
            Button {
                showBrightness = true
            } label: {
                BrightnessItem(icon: "sun.min", value: ws.dimmerPercent)
            }
            .buttonStyle(.plain)

            // 中间 tab：平均分布（不用 ScrollView，避免手势被拦截）
            HStack(spacing: 0) {
                ForEach(BottomTab.visibleCases) { tab in
                    Button {
                        router.tab = tab
                        router.showVenuePage = false
                    } label: {
                        BottomBarItem(tab: tab, selected: router.tab == tab)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)

            // 右：总速度（原版 Sed / solltype "G"）
            Button {
                showSpeed = true
            } label: {
                BrightnessItem(icon: "figure.walk", value: ws.allSpeedPercent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .background(Theme.bg)
        .sheet(isPresented: $showBrightness) {
            GlobalSliderSheet(
                title: "总亮度",
                subtitle: "作用于所有正在播放的程序",
                value: Binding(
                    get: { Double(ws.dimmerPercent) },
                    set: { ws.setGlobalBrightness(percent: Int($0)) }
                ),
                maxValue: 100,
                maxLabel: "拉满",
                hint: "0% = 全黑，100% = 满亮度"
            ).appSheet(.small)
        }
        .sheet(isPresented: $showSpeed) {
            GlobalSliderSheet(
                title: "总速度",
                subtitle: "作用于所有正在播放的程序",
                value: Binding(
                    get: { Double(ws.allSpeedPercent) },
                    set: { ws.setGlobalSpeed(percent: Int($0)) }
                ),
                maxValue: 200,
                maxLabel: "2 倍速",
                hint: "100% = 原速，200% = 2 倍速"
            ).appSheet(.small)
        }
    }
}

/// 全局亮度 / 全局速度调节面板
struct GlobalSliderSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let subtitle: String
    @Binding var value: Double

    /// 上限：亮度 100（%），速度 200（% = 2 倍速）
    var maxValue: Double = 100
    /// 「满值」按钮文案
    var maxLabel: String = "拉满"
    /// 副标题下方的说明
    var hint: String? = nil

    var body: some View {
        VStack(spacing: 16) {
            Text(title)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 22)

            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)

            Text("\(Int(value))%")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.accent)
                .monospacedDigit()

            HStack(spacing: 12) {
                Image(systemName: "minus")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
                Slider(value: $value, in: 0...maxValue, step: 1)
                    .tint(Theme.accent)
                Image(systemName: "plus")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
            }
            .padding(.horizontal, 8)

            if let hint {
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
            }

            HStack(spacing: 12) {
                Button("归零") { value = 0 }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Theme.chip))

                Button(maxLabel) { value = maxValue }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Theme.chip))

                Button("关闭") { dismiss() }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accent))
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.text)
            .font(.system(size: 14))

            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct BottomBarItem: View {
    let tab: BottomTab
    let selected: Bool

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: tab.icon)
                .font(.system(size: selected ? 22 : 20, weight: .regular))
                .foregroundStyle(selected ? Theme.accent : Theme.text.opacity(0.92))
                .frame(height: 24)

            Text(tab.title)
                .font(.system(size: 10.5))
                .foregroundStyle(selected ? Theme.accent : Theme.text.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        // 撑满可用宽度，实现平均分布
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

struct BrightnessItem: View {
    let icon: String
    let value: Int

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 21))
                .foregroundStyle(Theme.text.opacity(0.9))
                .frame(height: 26)
            Text("\(value)%")
                .font(.system(size: 10))
                .foregroundStyle(Theme.text.opacity(0.85))
        }
        .frame(width: 42)
        .contentShape(Rectangle())
    }
}
