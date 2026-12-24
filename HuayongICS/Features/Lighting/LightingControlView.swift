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
            return ws.cues.filter { $0.running }
        case .followSpot:
            return ws.cues
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
    ]

    // MARK: - Body

    var body: some View {
        HStack(spacing: 0) {

            // 左侧筛选面板
            filterPanel
                .frame(width: 148)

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
        .sheet(isPresented: $showConnect) {
            connectSheet
        }
    }

    // MARK: - 左侧筛选面板（全部 / 正在播放 / 手动追光）

    private var filterPanel: some View {
        VStack(alignment: .leading, spacing: 0) {

            Button {
                filter = .all
            } label: {
                Text("全部")
                    .font(.system(size: 15))
                    .foregroundStyle(filter == .all ? Theme.accent : Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                filter = .playing
            } label: {
                Text("正在播放")
                    .font(.system(size: 15))
                    .foregroundStyle(filter == .playing ? Theme.accent : Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                filter = .followSpot
                ws.setFollowSpot(!ws.followSpot)
                ws.requestFollowSpot()
            } label: {
                HStack(spacing: 6) {
                    Text("手动追光")
                        .font(.system(size: 15))
                        .foregroundStyle(filter == .followSpot ? Theme.accent : Theme.text)
                    if ws.followSpot {
                        Circle()
                            .fill(Color(hex: 0xFF4D4F))
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider().background(Theme.divider)

            // 连接状态
            HStack(spacing: 6) {
                Circle()
                    .fill(ws.connected ? Color(hex: 0x17DDA2) : Theme.textDim)
                    .frame(width: 7, height: 7)
                Text(ws.connected ? "已连接" : "未连接")
                    .font(.system(size: 11))
                    .foregroundStyle(ws.connected ? Color(hex: 0x17DDA2) : Theme.textDim)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)

            Spacer(minLength: 0)

            // 停止所有
            Button {
                ws.stopAll()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 11))
                    Text("停止所有")
                        .font(.system(size: 12))
                }
                .foregroundStyle(Color(hex: 0xFF4D4F))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(hex: 0xFF4D4F).opacity(0.6), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .frame(maxHeight: .infinity)
        .background(Theme.panelDeep)
    }

    // MARK: - 右侧主面板（卡片网格）

    private var mainPanel: some View {
        VStack(spacing: 0) {

            // 顶栏：标题 + 操作
            HStack(spacing: 10) {
                Text("灯光控制")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.text)

                if ws.connected {
                    Text("\(ws.cues.count) 个程序")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textDim)
                }

                Spacer()

                if !ws.connected {
                    Button("连接控制台") { hostInput = state.activeVenue?.ip ?? "192.168.1.88"; showConnect = true }
                        .font(.system(size: 12))
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.accent)
                }

                Button {
                    ws.requestCueList()
                    ws.requestPlayingScene()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.text)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider().background(Theme.divider)

            if visibleCues.isEmpty {
                Spacer()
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
                        Text("请在「场地管理」确认控制台 IP 后连接")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textDim.opacity(0.7))
                    }
                }
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(visibleCues) { cue in
                            cueCard(cue)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    // MARK: - 单张灯光卡片（对照截图）

    private func cueCard(_ cue: CueItem) -> some View {
        ZStack(alignment: .topLeading) {

            // 背景：控制台截图缩略（原版 photo 上传），无图则纯黑
            Group {
                if let img = decodeImage(cue.imageBase64) {
                    #if os(iOS)
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                    #else
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                    #endif
                } else {
                    Color.black
                }
            }
            .frame(height: 132)
            .clipped()

            // 卡片内容
            VStack(alignment: .leading, spacing: 0) {

                // 场景名（青色）+ 编号（红色）
                HStack(alignment: .top, spacing: 4) {
                    Text(cue.name.isEmpty ? "新场景" : cue.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)

                    Text("\(cue.no)")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: 0xFF4D4F))
                        .padding(.top, 1)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .padding(.top, 7)

                Spacer(minLength: 0)

                // 播放按钮（居中）
                HStack {
                    Spacer()
                    Button {
                        ws.toggleCue(cue)
                        // 本地乐观更新
                        if let i = ws.cues.firstIndex(where: { $0.no == cue.no }) {
                            WSService.shared.cues[i].running.toggle()
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.22))
                                .frame(width: 38, height: 38)
                            Image(systemName: cue.running ? "pause.fill" : "play.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(.white)
                                .offset(x: cue.running ? 0 : 1)
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }

                Spacer(minLength: 0)

                // 底部：亮度区间 0% / 100% + 循环图标
                HStack(spacing: 0) {

                    // 左：亮度 0%
                    HStack(spacing: 2) {
                        Image(systemName: "sun.min")
                            .font(.system(size: 10))
                        Text("0%")
                            .font(.system(size: 11))
                    }
                    .foregroundStyle(.white.opacity(0.85))

                    Spacer()

                    // 中：当前推杆亮度（点击可调）
                    Button {
                        brightnessCue = cue
                        brightnessValue = Double(cue.brightnessPercent)
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "sun.max")
                                .font(.system(size: 10))
                            Text("\(cue.brightnessPercent)%")
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(cue.running ? Theme.accent : .white.opacity(0.85))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    // 右：循环 / 独显（红色）
                    Button {
                        ws.soloDisplay(no: cue.no)
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: 0xFF4D4F))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 7)
            }
            .frame(height: 132)

            // 选中标记
            if selecting && selectedNos.contains(cue.no) {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Theme.accent, lineWidth: 2)
                    .frame(height: 132)
            }
        }
        .frame(height: 132)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(cue.running ? Theme.accent.opacity(0.8) : Color.white.opacity(0.10),
                        lineWidth: cue.running ? 1.5 : 0.8)
        )
        .contentShape(Rectangle())
        // 长按 → 重命名 / 亮度
        .onLongPressGesture(minimumDuration: 0.5) {
            if selecting {
                if selectedNos.contains(cue.no) { selectedNos.remove(cue.no) }
                else { selectedNos.insert(cue.no) }
            } else {
                brightnessCue = cue
                brightnessValue = Double(cue.brightnessPercent)
            }
        }
        // 点卡片（非播放按钮区）→ 播放/停止
        .onTapGesture {
            if selecting {
                if selectedNos.contains(cue.no) { selectedNos.remove(cue.no) }
                else { selectedNos.insert(cue.no) }
            }
        }
        .contextMenu {
            Button("重命名") {
                renamingCue = cue
                renameText = cue.name
            }
            Button("亮度调节") {
                brightnessCue = cue
                brightnessValue = Double(cue.brightnessPercent)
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

    private func decodeImage(_ base64: String) -> PlatformImage? {
        guard !base64.isEmpty,
              let data = Data(base64Encoded: base64) else { return nil }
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
