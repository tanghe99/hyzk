import SwiftUI

// MARK: - 主外壳

/// 顶栏 + 左面板 + 内容区 + 底栏（横屏）
struct MainShell: View {
    @EnvironmentObject var router: AppRouter

    var body: some View {
        VStack(spacing: 0) {
            TopBarView()
                .frame(height: Theme.topBarHeight)

            HStack(spacing: 10) {
                LeftPanelView()
                    .frame(width: Theme.leftPanelWidth)

                TabContentArea(tab: router.tab)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 10)
            .frame(maxHeight: .infinity)

            BottomBarView()
                .frame(height: Theme.bottomBarHeight)
        }
        .background(Theme.bg)
        .ignoresSafeArea()
    }
}

// MARK: - 顶栏

struct TopBarView: View {
    @EnvironmentObject var router: AppRouter
    @StateObject private var clock = ClockTicker()

    var body: some View {
        HStack(spacing: 10) {
            BrandLogo()
                .frame(width: 42, height: 36)

            Text("华用智控系统")
                .font(.system(size: 20))
                .foregroundStyle(Theme.text)

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(clock.dateText)
                    .font(.system(size: 18))
                    .foregroundStyle(Theme.text)
                Text(clock.timeText)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.text.opacity(0.9))
            }
            .monospacedDigit()

            ModeButton()
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .background(Theme.bg)
    }
}

/// 智控模式下拉
struct ModeButton: View {
    @EnvironmentObject var router: AppRouter
    private let modes = ["智控模式", "调试模式", "控台模式", "锁机模式"]

    var body: some View {
        Menu {
            ForEach(modes, id: \.self) { m in
                Button(m) { router.controlMode = m }
            }
        } label: {
            HStack(spacing: 7) {
                Text(router.controlMode)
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

    var body: some View {
        Group {
            if router.showMenu {
                MenuPanelView()
            } else {
                FilterPanelView(title: "全部")
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// 图1：浅灰功能菜单
struct MenuPanelView: View {
    @EnvironmentObject var router: AppRouter

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 1) {
                ForEach(LeftMenuItem.all) { item in
                    Button {
                        handle(item)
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
        .background(
            RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.menuBg)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func handle(_ item: LeftMenuItem) {
        switch item.action {
        case .venue:
            router.showMenu = false
        case .debugMode:
            router.controlMode = "调试模式"
        default:
            break
        }
    }
}

/// 图2：深色筛选面板
struct FilterPanelView: View {
    let title: String

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                Spacer(minLength: 0)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.panel)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }
}

// MARK: - 底部工具栏

struct BottomBarView: View {
    @EnvironmentObject var router: AppRouter

    var body: some View {
        HStack(spacing: 0) {
            // 左端：亮度
            BrightnessItem(icon: "sun.min", value: Int(router.brightness), isLeft: true)
                .onTapGesture { router.brightness = 0 }

            Spacer(minLength: 4)

            // 中间 6 个功能
            ForEach(BottomTab.allCases) { tab in
                BottomBarItem(tab: tab, selected: router.tab == tab)
                    .onTapGesture { router.tab = tab }
                if tab != BottomTab.allCases.last {
                    Spacer(minLength: 4)
                }
            }

            Spacer(minLength: 4)

            // 右端：100%
            BrightnessItemRight()
                .onTapGesture { router.brightness = 100 }
        }
        .padding(.horizontal, 12)
        .background(Theme.bg)
    }
}

struct BottomBarItem: View {
    let tab: BottomTab
    let selected: Bool

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: tab.icon)
                .font(.system(size: selected ? 26 : 24, weight: .regular))
                .foregroundStyle(selected ? Theme.accent : Theme.text.opacity(0.92))
                .frame(height: 30)

            Text(tab.title)
                .font(.system(size: 12))
                .foregroundStyle(selected ? Theme.accent : Theme.text.opacity(0.92))
        }
        .frame(minWidth: 62)
        .contentShape(Rectangle())
    }
}

struct BrightnessItem: View {
    let icon: String
    let value: Int
    let isLeft: Bool

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundStyle(Theme.text.opacity(0.9))
                .frame(height: 28)
            Text("\(value)%")
                .font(.system(size: 11))
                .foregroundStyle(Theme.text.opacity(0.85))
        }
        .frame(width: 46)
        .contentShape(Rectangle())
    }
}

struct BrightnessItemRight: View {
    @EnvironmentObject var router: AppRouter

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: "figure.run")
                .font(.system(size: 22))
                .foregroundStyle(Theme.text.opacity(0.9))
                .frame(height: 28)
            Text("\(Int(router.brightness))%")
                .font(.system(size: 11))
                .foregroundStyle(Theme.text.opacity(0.85))
        }
        .frame(width: 46)
        .contentShape(Rectangle())
    }
}
