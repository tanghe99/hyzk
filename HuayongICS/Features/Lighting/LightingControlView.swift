import SwiftUI

/// 灯光控制页（对照原版 `/playback/Hcontrol`，name = cuesctrl）
///
/// 功能定位：**通过局域网触发灯光控制台里已经编好的场景程序**。
/// App 本身不产生灯光效果，只做「远程触发 + 亮度/循环控制」。
///
/// 逆向协议（WebSocket ws://<控台IP>:25663，JSON 文本帧）：
/// - 拉列表   `{"cmd":"cues"}`
///                   ← `{"cmd":"cues","palyback":[{"no":1,"name":"按照灯","running":0,"push":255,"speed":1}]}`
/// - 播放     `{"cmd":"playback","act":0,"val":255,"no":1}`
/// - 停止     `{"cmd":"playback","act":0,"val":0,"no":1}`
/// - 全停     `{"cmd":"playback","opt":"playscenestop"}`
/// - 亮度     `{"cmd":"playback","act":0,"val":255*push/100,"no":1}`
/// - 独显     `{"cmd":"playback","act":-1,"val":1,"no":1}`
/// - 重置推杆 `{"cmd":"playback","act":-2,"val":0,"no":1}` → 50ms 后 `{"cmd":"playback","act":0,"val":0,"no":1}`
/// - 速度     `{"cmd":"playback","act":-8,"val":63.75,"no":1}`
/// - 正在播放 `{"cmd":"cuesctrl","opt":"getplayscene"}`
/// - 手动追光 `{"cmd":"webdata","opt":"read"/"write","name":"followSpot"}`
/// - 隐藏显示 `{"cmd":"webdata","opt":"read"/"write","name":"HideDisplayData"}`
struct LightingControlView: View {

    @EnvironmentObject var state: AppState
    @ObservedObject private var ws = WSService.shared

    /// 左侧筛选：全部 / 正在播放 / 手动追光
    @State private var filter: LightFilter = .all

    /// 是否进入多选模式（长按卡片）
    @State private var selecting = false
    @State private var selectedNos: Set<Int> = []

    /// 长按弹出「场景重命名」
    @State private var renamingCue: CueItem?
    @State private var renameText = ""

    /// 亮度调节弹窗
    @State private var brightnessCue: CueItem?
    @State private var brightnessValue: Double = 100

    /// 速度调节弹窗
    @State private var speedCue: CueItem?
    @State private var speedValue: Double = 100

    /// 连接设置弹窗
    @State private var showConnect = false
    @State private var hostInput = ""

    // MARK: - 计算属性

    /// 当前筛选后的卡片
    private var visibleCues: [CueItem] {
        switch filter {
        case .all:
            return ws.cues
        case .playing:
            return ws.cues.filter { $0.isPlaying }
        case .followSpot:
            return ws.cues
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]

    /// 卡片高度。
    /// 横屏内容区约 269pt，100pt + 8pt 间距 → 一屏可见约 2.5 行（与原版一致）。
    /// 宽度由 5 列均分决定（约 139pt），图片按 .fit 完整显示。
    private var cardHeight: CGFloat { 100 }

    // MARK: - Body

    var body: some View {
        HStack(spacing: 0) {

            // 左侧筛选面板（收窄到刚好容纳「正在播放」）
            filterPanel
                .frame(width: 86)

            // 右侧卡片网格
            mainPanel
        }
        .background(Theme.content)
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .onAppear(perform: onAppear)
        .sheet(item: $renamingCue) { cue in
            renameSheet(cue)
        }
        .sheet(item: $brightnessCue) { cue in
            brightnessSheet(cue)
        }
        .sheet(item: $speedCue) { cue in
            speedSheet(cue)
        }
        .sheet(isPresented: $showConnect) {
            connectSheet
        }
    }

    // MARK: - 左侧筛选面板（全部 / 正在播放 / 手动追光）

    private var filterPanel: some View {
        VStack(alignment: .leading, spacing: 0) {

            filterRow("全部", .all)
            filterRow("正在播放", .playing)
            filterRow("手动追光", .followSpot)

            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity)
        .background(Theme.panelDeep)
    }

    /// 单个筛选项（选中项青色 + 略亮的底）
    private func filterRow(_ title: String, _ value: LightFilter) -> some View {
        Button {
            filter = value
            if value == .followSpot {
                ws.setFollowSpot(!ws.followSpot)
                ws.requestFollowSpot()
            }
        } label: {
            HStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 14))
                    .foregroundStyle(filter == value ? Theme.accent : Theme.text)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                if value == .followSpot && ws.followSpot {
                    Circle()
                        .fill(Color(hex: 0xFF4D4F))
                        .frame(width: 5, height: 5)
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
            .background(filter == value ? Color.white.opacity(0.06) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 右侧主面板（卡片网格）

    private var mainPanel: some View {
        ZStack(alignment: .topTrailing) {

            if visibleCues.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: ws.connected ? "lightbulb.slash" : "wifi.slash")
                        .font(.system(size: 34))
                        .foregroundStyle(Theme.textDim)
                    Text(ws.connected
                         ? (filter == .playing ? "暂无正在播放的灯光程序" : "控制台暂无灯光程序")
                         : "未连接灯光控制台")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.textDim)

                    if !ws.connected {
                        Button("连接控制台") {
                            hostInput = state.activeVenue?.ip ?? "192.168.1.88"
                            showConnect = true
                        }
                        .font(.system(size: 14))
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.accent)
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(visibleCues) { cue in
                            cueCard(cue)
                        }
                    }
                    .padding(10)
                }
            }

            // 右上角刷新（轻量，不占版式）
            Button {
                ws.requestCueList()
                ws.requestPlayingScene()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.text.opacity(0.55))
                    .padding(6)
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("刷新列表") {
                    ws.requestCueList()
                    ws.requestPlayingScene()
                }
                Button("停止所有", role: .destructive) { ws.stopAll() }
                Divider()
                Button("重新连接") {
                    if let host = ws.currentHost.isEmpty ? state.activeVenue?.ip : ws.currentHost {
                        ws.connect(host: host)
                    }
                }
                Button("连接设置") {
                    hostInput = state.activeVenue?.ip ?? "192.168.1.88"
                    showConnect = true
                }
            }
        }
    }

    // MARK: - 单张灯光卡片（对照截图）

    private func cueCard(_ cue: CueItem) -> some View {
        ZStack(alignment: .topLeading) {

            // 背景：调光台为每个程序画的手写标注图
            Group {
                if let data = cue.imageData, let img = decodeImage(data) {
                    #if os(iOS)
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                    #else
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                    #endif
                } else if cue.imgIsDirectURL, let url = URL(string: cue.imgFile) {
                    AsyncImage(url: url) { phase in
                        if let img = phase.image {
                            img.resizable().aspectRatio(contentMode: .fit)
                        } else {
                            Color.black
                        }
                    }
                } else {
                    Color.black
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: cardHeight)
            .clipped()

            // 卡片内容
            VStack(alignment: .leading, spacing: 0) {

                // 场景名（白色）+ 编号（青色）
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(cue.name.isEmpty ? "新场景" : cue.name)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text("\(cue.no)")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(hex: 0x00E5E5))

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 5)
                .padding(.top, 4)

                Spacer(minLength: 0)

                // 播放按钮（居中）
                Button {
                    ws.toggleCue(cue)
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.20))
                            .frame(width: 28, height: 28)
                        Image(systemName: cue.isPlaying ? "pause.fill" : (cue.isBlackout ? "sun.min.fill" : "play.fill"))
                            .font(.system(size: 12))
                            .foregroundStyle(.white)
                            .offset(x: cue.isPlaying ? 0 : 1)
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)

                Spacer(minLength: 0)

                // 底部三段功能入口（对照原版 PlayControlList / PlayParameterList）：
                //   ☀ 亮度%  → 点击调亮度（SwitchBgt）
                //   ☀ 速度%  → 点击调速度（SwitchSed）
                //   ⟳ 重置   → 重置推杆（ResetRotation）
                HStack(spacing: 0) {

                    Button {
                        brightnessCue = cue
                        brightnessValue = Double(cue.brightnessPercent)
                    } label: {
                        HStack(spacing: 1) {
                            Image(systemName: "sun.min")
                                .font(.system(size: 9))
                            Text("\(cue.brightnessPercent)%")
                                .font(.system(size: 10))
                        }
                        .foregroundStyle(.white.opacity(0.92))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 2)

                    Button {
                        speedCue = cue
                        speedValue = Double(cue.speedPercent)
                    } label: {
                        HStack(spacing: 1) {
                            Image(systemName: "gauge.with.needle")
                                .font(.system(size: 9))
                            Text("\(cue.speedPercent)%")
                                .font(.system(size: 10))
                        }
                        .foregroundStyle(.white.opacity(0.92))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 2)

                    Button {
                        ws.resetFader(no: cue.no)
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0xFF5A2B))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 5)
                .padding(.bottom, 4)
            }
            .frame(height: cardHeight)

            // 选中标记
            if selecting && selectedNos.contains(cue.no) {
                RoundedRectangle(cornerRadius: 7)
                    .stroke(Theme.accent, lineWidth: 2)
                    .frame(height: cardHeight)
            }
        }
        .frame(height: cardHeight)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(cue.isPlaying ? Theme.accent.opacity(0.85) : Color.white.opacity(0.10),
                        lineWidth: cue.isPlaying ? 1.4 : 0.7)
        )
        .contentShape(Rectangle())
        // 长按 → 操作菜单（contextMenu 原生支持长按，不会拦截内部按钮点击）
        .contextMenu {
            Button("重命名") {
                renamingCue = cue
                renameText = cue.name
            }
            Button("亮度调节") {
                brightnessCue = cue
                brightnessValue = Double(cue.brightnessPercent)
            }
            Button("速度调节") {
                speedCue = cue
                speedValue = Double(cue.speedPercent)
            }
            Button("重置推杆") { ws.resetFader(no: cue.no) }
            Divider()
            Button("独显") { ws.soloDisplay(no: cue.no) }
            Button("停止", role: .destructive) { ws.stop(no: cue.no) }
        }
    }

    // MARK: - 弹窗

    /// 重命名场景
    private func renameSheet(_ cue: CueItem) -> some View {
        VStack(spacing: 16) {
            Text("场景重命名")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 18)

            HStack {
                Text("场景序号：\(cue.no)")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textDim)
                Spacer()
            }

            TextField("输入新名称", text: $renameText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 2)

            HStack(spacing: 12) {
                Button("取消") { renamingCue = nil }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))

                Button("确定") {
                    // 原版：{"cmd":"cuesctrl","opt":"renametype","data":{...}}
                    ws.send([
                        "cmd": "cuesctrl",
                        "opt": "renametype",
                        "data": ["no": cue.no, "name": renameText]
                    ])
                    renamingCue = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { ws.requestCueList() }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.accent))
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .font(.system(size: 14))

            Spacer()
        }
        .padding(18)
        .frame(width: 340, height: 230)
        .background(Theme.panelDeep)
    }

    /// 亮度调节
    private func brightnessSheet(_ cue: CueItem) -> some View {
        VStack(spacing: 14) {
            Text("亮度调节")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 18)

            Text("\(cue.name)  #\(cue.no)")
                .font(.system(size: 13))
                .foregroundStyle(Theme.accent)

            Text("\(Int(brightnessValue))%")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.text)

            Slider(value: $brightnessValue, in: 0...100, step: 1)
                .tint(Theme.accent)
                .padding(.horizontal, 4)
                .onChange(of: brightnessValue) { v in
                    // 实时下发（val = 255 * push / 100）
                    ws.setBrightness(no: cue.no, percent: Int(v))
                }

            HStack(spacing: 12) {
                Button("关闭") { brightnessCue = nil }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))

                Button("重置推杆") {
                    ws.resetFader(no: cue.no)
                    brightnessValue = 0
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.text)
            .font(.system(size: 14))

            Spacer()
        }
        .padding(18)
        .frame(width: 360, height: 270)
        .background(Theme.panelDeep)
    }

    /// 速度调节
    private func speedSheet(_ cue: CueItem) -> some View {
        VStack(spacing: 14) {
            Text("速度调节")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 18)

            Text("\(cue.name)  #\(cue.no)")
                .font(.system(size: 13))
                .foregroundStyle(Theme.accent)

            Text("\(Int(speedValue))%")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.text)

            Slider(value: $speedValue, in: 0...100, step: 1)
                .tint(Theme.accent)
                .padding(.horizontal, 4)
                .onChange(of: speedValue) { v in
                    ws.setSpeed(no: cue.no, percent: Int(v))
                }

            Text("100% = 原速（控制台 speed 1.0）")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textDim)

            Button("关闭") { speedCue = nil }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
                .buttonStyle(.plain)
                .foregroundStyle(Theme.text)
                .font(.system(size: 14))

            Spacer()
        }
        .padding(18)
        .frame(width: 360, height: 280)
        .background(Theme.panelDeep)
    }

    /// 连接控制台
    private var connectSheet: some View {
        VStack(spacing: 16) {
            Text("连接灯光控制台")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 18)

            HStack {
                Text("控制台 IP")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textDim)
                    .frame(width: 76, alignment: .leading)
                TextField("192.168.1.88", text: $hostInput)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Text("端口")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textDim)
                    .frame(width: 76, alignment: .leading)
                Text("25663（WebSocket，固定）")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text)
                Spacer()
            }

            Text("连接后即可触发控制台里已编好的灯光程序")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim.opacity(0.8))

            HStack(spacing: 12) {
                Button("取消") { showConnect = false }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))

                Button("连接") {
                    ws.connect(host: hostInput.trimmingCharacters(in: .whitespaces))
                    showConnect = false
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.accent))
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .font(.system(size: 14))

            Spacer()
        }
        .padding(18)
        .frame(width: 400, height: 260)
        .background(Theme.panelDeep)
    }

    // MARK: - 逻辑

    private func onAppear() {
        // 自动连接当前场地
        if !ws.connected {
            if let host = state.activeVenue?.ip, !host.isEmpty {
                ws.connect(host: host)
            }
        }
    }

    /// 解码调光台下发的手写标注图（WebSocket 二进制帧）
    private func decodeImage(_ data: Data) -> PlatformImage? {
        guard !data.isEmpty else { return nil }
        #if os(iOS)
        return UIImage(data: data)
        #else
        return NSImage(data: data)
        #endif
    }
}

#if os(iOS)
typealias PlatformImage = UIImage
#else
typealias PlatformImage = NSImage
#endif

// MARK: - 筛选枚举

enum LightFilter: String, CaseIterable {
    case all        = "全部"
    case playing    = "正在播放"
    case followSpot = "手动追光"
}
