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

    /// 亮度/速度防抖发送任务（拖动时只更新本地，停顿 250ms 后才真正下发）
    @State private var brightnessSendTask: Task<Void, Never>?
    @State private var speedSendTask: Task<Void, Never>?

    /// 连接设置弹窗
    @State private var showConnect = false
    @State private var hostInput = ""

    /// 当前分页页码（0 起，调音台 4 页 × 10 推子）
    @State private var faderPage = 0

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

    /// 当前页的 10 个调音台槽位（推子号, 场景号?），空推子也占位
    private var currentFaderSlots: [(fader: Int, sceneNo: Int?)] {
        WSService.faderSlots(page: faderPage)
    }

    /// 当前页里非空场景号对应的卡片（用于点击触发）
    private func cue(for sceneNo: Int?) -> CueItem? {
        guard let no = sceneNo else { return nil }
        return ws.cues.first { $0.no == no }
    }

    /// 竖版：内容区宽度 = 430 − 88（左侧竖栏）= 342pt，
    /// 5 列每列只有约 60pt 放不下卡片文字，改成 3 列（每列约 106pt）。
    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]

    /// 卡片高度。
    /// 竖版内容区高约 790pt，100pt + 8pt 间距 → 一屏可见约 7 行。
    private var cardHeight: CGFloat { 100 }

    // MARK: - Body

    var body: some View {
        // 竖版：宽度只有 342pt，原 86pt 竖排筛选栏会让卡片只剩 2 列，
        // 因此改成顶部横排筛选条（全部 / 正在播放 / 手动追光）
        VStack(spacing: 0) {

            filterBar

            mainPanel
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.content)
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .onAppear(perform: onAppear)
        // 页码变化时，保证快捷按钮窗口（5 个可见）始终覆盖当前页
        .onChange(of: faderPage) { p in
            if p < pagerWindowStart {
                pagerWindowStart = p
            } else if p >= pagerWindowStart + 5 {
                pagerWindowStart = max(0, p - 4)
            }
        }
        .sheet(item: $renamingCue) { cue in
            renameSheet(cue).appSheet(.small)
        }
        .sheet(item: $brightnessCue) { cue in
            brightnessSheet(cue).appSheet(.small)
        }
        .sheet(item: $speedCue) { cue in
            speedSheet(cue).appSheet(.small)
        }
        .sheet(isPresented: $showConnect) {
            connectSheet.appSheet(.medium)
        }
    }

    // MARK: - 顶部筛选条（全部 / 正在播放 / 手动追光）

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(LightFilter.allCases, id: \.self) { f in
                filterChip(f)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Theme.panelDeep)
    }

    private func filterChip(_ value: LightFilter) -> some View {
        Button {
            filter = value
            if value == .followSpot {
                // 原版：进入追光管理界面时拉取配置
                ws.requestFollowSpot()
            }
        } label: {
            HStack(spacing: 3) {
                Text(value.rawValue)
                    .font(.system(size: 12))
                    .foregroundStyle(filter == value ? Theme.accent : Theme.text)
                    .lineLimit(1)

                if value == .followSpot && ws.followSpot {
                    Circle()
                        .fill(Color(hex: 0xFF4D4F))
                        .frame(width: 5, height: 5)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Theme.accent, lineWidth: filter == value ? 1 : 0)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 右侧主面板（卡片网格）

    private var mainPanel: some View {
        ZStack(alignment: .topTrailing) {

            if filter == .followSpot {
                // 手动追光完整面板（对照原版 followspot 组件）
                FollowSpotPanel()
            } else if visibleCues.isEmpty {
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
            } else if filter == .playing {
                // 正在播放：普通卡片网格（无分页，只显示正在播放的）
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(visibleCues) { cue in
                            cueCard(cue, fader: ws.faderNumber(for: cue.no) ?? cue.no)
                        }
                    }
                    .padding(10)
                }
            } else {
                // 全部：调音台分页网格，每页 10 格（对应一页 10 个推子），空推子也占位
                VStack(spacing: 0) {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(currentFaderSlots, id: \.fader) { slot in
                                // 空推子：显示灰色空槽（与调音台对齐）
                                if let cue = cue(for: slot.sceneNo) {
                                    cueCard(cue, fader: slot.fader)
                                } else {
                                    emptyFaderCard(fader: slot.fader)
                                }
                            }
                        }
                        .padding(10)
                    }

                    // 底部翻页：‹ 推子 n–m ›
                    pagerBar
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

    // MARK: - 底部翻页条（5 个可见快捷按钮，每个=一页=10 个推子；超过 5 页用左右箭头滚动）

    /// 可见快捷按钮窗口的起始页（0 基）。固定显示 5 个槽位。
    @State private var pagerWindowStart = 0

    /// 每页显示 10 个推子，调音台共 10 页（100 推子）。按钮 = 页码快捷跳转。
    private var pagerBar: some View {
        HStack(spacing: 6) {
            // 左箭头：窗口前移（显示更小的页码）
            Button {
                if pagerWindowStart > 0 { pagerWindowStart -= 1 }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(pagerWindowStart > 0 ? Theme.accent : Theme.textDim.opacity(0.35))
            }
            .buttonStyle(.plain)

            // 5 个可见页码快捷按钮
            ForEach(0..<5, id: \.self) { k in
                let page = pagerWindowStart + k
                pageChip(page)
            }

            // 右箭头：窗口后移（显示更大的页码，第 6-10 页）
            Button {
                if pagerWindowStart + 5 < WSService.faderPageCount { pagerWindowStart += 1 }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(pagerWindowStart + 5 < WSService.faderPageCount ? Theme.accent : Theme.textDim.opacity(0.35))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.panelDeep)
    }

    /// 单个页码快捷按钮（第 page+1 页；超出总页数则禁用）
    private func pageChip(_ page: Int) -> some View {
        let valid = page < WSService.faderPageCount
        let active = page == faderPage
        return Button {
            if valid { faderPage = page }
        } label: {
            VStack(spacing: 1) {
                Text("\(page + 1)")
                    .font(.system(size: 13, weight: active ? .bold : .regular))
                    .foregroundStyle(active ? Theme.accent : (valid ? Theme.text : Theme.textDim.opacity(0.4)))
                // 该页对应的推子范围（每个按钮 10 个推子）
                Text("\(page * WSService.fadersPerPage + 1)–\(min((page + 1) * WSService.fadersPerPage, WSService.faderSlots100.count))")
                    .font(.system(size: 8))
                    .foregroundStyle(active ? Theme.accent.opacity(0.8) : Theme.textDim.opacity(0.5))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(active ? Theme.accent.opacity(0.16) : (valid ? Theme.panel : Theme.panel.opacity(0.5)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(active ? Theme.accent : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!valid)
    }

    // MARK: - 空推子占位卡（与调音台空格对齐）

    private func emptyFaderCard(fader: Int) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7)
                .fill(Theme.panel.opacity(0.5))
            VStack(spacing: 6) {
                Text("F\(fader)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.textDim.opacity(0.5))
                Text("空推子")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim.opacity(0.55))
            }
        }
        .frame(height: cardHeight)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.white.opacity(0.06), lineWidth: 0.7)
        )
    }

    // MARK: - 单张灯光卡片（对照截图）

    private func cueCard(_ cue: CueItem, fader: Int) -> some View {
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

                // 场景名（白）+ 推子号（白，F 前缀）+ 场景号（青）。
                // 与调音台单元格「白色推子号 + 绿色场景号」一一对应
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(cue.name.isEmpty ? "新场景" : cue.name)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    // 推子号（对应调音台每个格子的白色小字）
                    Text("F\(fader)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.95))

                    // 场景号（对应调音台绿色小字）
                    Text("\(cue.no)")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(hex: 0x00E5E5))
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
                        ws.resetFader(no: cue.no, running: cue.running)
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
            Button("重置推杆") { ws.resetFader(no: cue.no, running: cue.running) }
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
                // 防抖下发：拖动过程中不立即发送，停止 250ms 后才下发，
                // 避免频繁发送命令导致 WS 拥塞、弹窗关闭按钮点击不灵敏
                .onChange(of: brightnessValue) { v in
                    sendBrightnessDebounced(cue: cue, value: Int(v))
                }

            HStack(spacing: 12) {
                Button("关闭") { brightnessCue = nil }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
                    .contentShape(Rectangle())

                Button("重置推杆") {
                    ws.resetFader(no: cue.no, running: cue.running)
                    brightnessValue = 0
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.text)
            .font(.system(size: 14))

            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
                // 防抖下发：停止 250ms 后才发送，避免弹窗关闭不灵敏
                .onChange(of: speedValue) { v in
                    sendSpeedDebounced(cue: cue, value: Int(v))
                }

            Text("100% = 原速（控制台 speed 1.0）")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textDim)

            Button("关闭") { speedCue = nil }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                .foregroundStyle(Theme.text)
                .font(.system(size: 14))

            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

            // 连接状态反馈（连接中 / 已连接 / 失败）
            if ws.connecting {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.8)
                    Text("正在连接控制台…")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.accent)
                }
            } else if ws.connected {
                Text("✓ 已连接到 \(ws.currentHost)")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0x17DDA2))
            } else if !ws.lastError.isEmpty {
                Text("连接失败：\(ws.lastError)")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0xFF4D4F))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                Button("取消") { showConnect = false }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))

                Button(ws.connected ? "重新连接" : "连接") {
                    ws.connect(host: hostInput.trimmingCharacters(in: .whitespaces))
                    // 保留弹窗以便显示连接中状态；连接成功后自动关闭
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        if ws.connected { showConnect = false }
                    }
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - 逻辑

    /// 防抖发送亮度：拖动停止 250ms 后才真正下发，避免 WS 拥塞
    private func sendBrightnessDebounced(cue: CueItem, value: Int) {
        brightnessSendTask?.cancel()
        brightnessSendTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            ws.setBrightness(no: cue.no, percent: value)
        }
    }

    /// 防抖发送速度：拖动停止 250ms 后才真正下发，避免 WS 拥塞
    private func sendSpeedDebounced(cue: CueItem, value: Int) {
        speedSendTask?.cancel()
        speedSendTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            ws.setSpeed(no: cue.no, percent: value)
        }
    }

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

// MARK: - 手动追光面板（对照原版 followspot 组件）

/// 手动追光管理：每条追光 = 起点/终点场景 + 滑块调终点亮度 + 起止开关。
/// 原版协议（对照 3a3ad385 的 followspot）：
///  - 添加/修改/删除 → webdata/write followSpot = JSON.stringify({RecordID,data:[...]})
///  - 起点开关      → playback act:0 val:255/0 no:startingpoint
///  - 终点开关      → playback act:0 val:255/0 no:endpoint
///  - 滑块调亮度    → playback act:0 val:SliderValue/100*255 no:endpoint
struct FollowSpotPanel: View {
    @ObservedObject private var ws = WSService.shared

    /// 编辑弹窗（添加/修改）
    @State private var editingItem: FollowSpotItem?
    @State private var showEdit = false
    @State private var editName = ""
    @State private var editStart = ""
    @State private var editEnd = ""

    /// 删除确认
    @State private var deletingItem: FollowSpotItem?

    var body: some View {
        VStack(spacing: 0) {
            // 顶部：标题 + 添加按钮
            HStack {
                Text("手动追光")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button {
                    editingItem = FollowSpotItem()
                    showEdit = true
                    editName = ""
                    editStart = ""
                    editEnd = ""
                } label: {
                    Label("添加追光", systemImage: "plus")
                        .font(.system(size: 13))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accent))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider().background(Color.white.opacity(0.08))

            if ws.followSpotData.data.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "scope")
                        .font(.system(size: 34))
                        .foregroundStyle(Theme.textDim)
                    Text("暂无追光，点击右上角「添加追光」创建")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textDim)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(ws.followSpotData.data) { item in
                            FollowSpotRow(item: item) {
                                // 编辑：把该追光填入编辑弹窗
                                editingItem = item
                                showEdit = true
                                editName = item.name
                                editStart = item.startingpoint
                                editEnd = item.endpoint
                            }
                        }
                    }
                    .padding(14)
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            followSpotEditSheet.appSheet(.medium)
        }
        .sheet(item: $deletingItem) { item in
            deleteFollowSpotSheet(item).appSheet(.small)
        }
    }

    // MARK: - 单行追光

    private struct FollowSpotRow: View {
        @ObservedObject private var ws = WSService.shared
        let item: FollowSpotItem
        var onEdit: () -> Void = {}

        /// 实时从 ws 取滑块值（item 是值类型副本，直接读 item 会滞后）
        private var currentSliderValue: Int {
            if let cur = ws.followSpotData.data.first(where: { $0.id == item.id }) {
                return cur.sliderValue
            }
            return item.sliderValue
        }

        var body: some View {
            VStack(spacing: 8) {
                HStack {
                    // 名称
                    Text(item.name.isEmpty ? "未命名追光" : item.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer()
                    // 编辑 / 删除
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textDim)
                    }
                    .buttonStyle(.plain)
                    Button {
                        ws.deleteFollowSpot(id: item.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0xFF4D4F))
                    }
                    .buttonStyle(.plain)
                }

                // 起点 / 终点 场景编号 + 开关
                HStack(spacing: 12) {
                    followSpotToggle(
                        label: "起点 #\(item.startingpoint)",
                        isOn: item.rise,
                        color: Color(hex: 0x17DDA2)
                    ) {
                        ws.toggleFollowSpotRise(item)
                    }
                    followSpotToggle(
                        label: "终点 #\(item.endpoint)",
                        isOn: item.end,
                        color: Theme.accent
                    ) {
                        ws.toggleFollowSpotEnd(item)
                    }
                    Spacer()
                }

                // 滑块：调终点亮度
                HStack(spacing: 8) {
                    Image(systemName: "sun.min")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textDim)
                    Slider(value: Binding(
                        get: {
                            // 实时从 ws 取最新值（item 是值类型副本，直接读会滞后）
                            if let cur = ws.followSpotData.data.first(where: { $0.id == item.id }) {
                                return Double(cur.sliderValue)
                            }
                            return Double(item.sliderValue)
                        },
                        set: { v in
                            ws.setFollowSpotSlider(item, value: Int(v.rounded()))
                        }
                    ), in: 0...100, step: 1)
                    .tint(Theme.accent)
                    Text("\(currentSliderValue)%")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textDim)
                        .frame(width: 34, alignment: .trailing)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.panel))
        }

        private func followSpotToggle(label: String, isOn: Bool, color: Color,
                                      action: @escaping () -> Void) -> some View {
            Button(action: action) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(isOn ? color : Color.white.opacity(0.18))
                        .frame(width: 8, height: 8)
                    Text(label)
                        .font(.system(size: 12))
                        .foregroundStyle(isOn ? color : Theme.textDim)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(isOn ? color.opacity(0.15) : Theme.chip))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 编辑弹窗（添加 / 修改）

    private var followSpotEditSheet: some View {
        VStack(spacing: 14) {
            Text((editingItem?.id ?? 0) == 0 ? "添加追光" : "修改追光")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 18)

            TextField("追光名称", text: $editName)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 2)

            HStack(spacing: 8) {
                Text("起点场景：")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textDim)
                TextField("如 1", text: $editStart)
                    .textFieldStyle(.roundedBorder)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                Text("终点场景：")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textDim)
                TextField("如 2", text: $editEnd)
                    .textFieldStyle(.roundedBorder)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
            }

            HStack(spacing: 12) {
                Button("取消") { showEdit = false }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
                Button("确定") {
                    let item = FollowSpotItem(
                        id: editingItem?.id ?? 0,
                        name: editName,
                        startingpoint: editStart,
                        endpoint: editEnd,
                        sliderValue: editingItem?.sliderValue ?? 0,
                        rise: editingItem?.rise ?? false,
                        end: editingItem?.end ?? false
                    )
                    if (editingItem?.id ?? 0) == 0 {
                        ws.addFollowSpot(item)
                    } else {
                        ws.updateFollowSpot(item)
                    }
                    showEdit = false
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - 删除确认

    private func deleteFollowSpotSheet(_ item: FollowSpotItem) -> some View {
        VStack(spacing: 16) {
            Text("删除追光")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.top, 18)
            Text("确定删除「\(item.name.isEmpty ? "未命名追光" : item.name)」吗？")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            HStack(spacing: 12) {
                Button("取消") { deletingItem = nil }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.chip))
                Button("删除", role: .destructive) {
                    ws.deleteFollowSpot(id: item.id)
                    deletingItem = nil
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0xFF4D4F)))
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .font(.system(size: 14))
            Spacer()
        }
        .padding(18)
        .frame(width: 360, height: 220)
        .background(Theme.panelDeep)
    }
}
