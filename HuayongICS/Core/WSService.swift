import Foundation
import Combine

/// 灯光控制台 WebSocket 通信服务。
///
/// 逆向自原版 APK：`ws://<控台IP>:25663`（不是 UDP）。
/// 所有控制指令均为 JSON 文本帧，形如：
///   {"cmd":"playback","act":0,"val":255,"no":1}
///
/// 关键命令族：
/// - `cues`        → 灯光程序（Cue）列表，返回 `{cmd:"cues", palyback:[...]}`
/// - `cuesctrl`    → 灯光控制页操作（getplayscene / getedit / filter / addtype / deltype）
/// - `playback`    → 推杆与播放控制（act:-2 停止 / act:0 val:0..255 推杆 / act:-8 速度 / opt:playscenestop 全停）
/// - `webdata`     → 持久化配置读写（arrallIndex / HideDisplayData / followSpot）
/// - `photo`       → 上传卡片背景图
/// - `scene`       → 智能场景
/// - `electrical`  → 电器控制
/// - `plan`        → 定时任务
/// - `alive`       → 心跳
final class WSService: NSObject, ObservableObject {

    static let shared = WSService()

    // MARK: - 状态

    @Published private(set) var connected = false
    /// 正在连接中（task 已 resume，但 didOpen 尚未回调）
    @Published private(set) var connecting = false
    @Published private(set) var currentHost: String = ""
    /// 最近一次连接失败的错误信息（展示在连接弹窗）
    @Published private(set) var lastError: String = ""

    /// 灯光程序列表（cmd:"cues" 的 palyback 数组）
    @Published var cues: [CueItem] = []

    /// 正在播放的场景编号（cuesctrl/getplayscene）
    @Published var playingScene: [Int] = []

    /// 手动追光配置（webdata/followSpot）。
    /// 原版 data 是 JSON 字符串 `{RecordID:0, data:[{id,name,startingpoint,endpoint,SliderValue,rise,end}]}`。
    /// 旧版误当作 Bool，现按完整追光数据模型解析。
    @Published var followSpotData: FollowSpotData = FollowSpotData()

    /// 手动追光是否开启（原版 ChasingLightState.flag，任一追光项存在即视为开启）
    var followSpot: Bool { !followSpotData.data.isEmpty }

    /// 隐藏显示（webdata/HideDisplayData）
    @Published var hideDisplay: Bool = false

    /// 最近一次收到的原始消息（调试用）
    @Published var lastMessage: String = ""

    /// 全局亮度 0..255（底栏左侧，对应原版 Bgt / solltype "F"）
    @Published var dimmer: Int = 255
    /// 全局速度 0..255（底栏右侧，对应原版 Sed / solltype "G"）
    @Published var allSpeed: Int = 255

    /// 推子顺序（webdata/arrallIndex，原版里用户在控制台上拖拽推子后的排列）。
    /// 元素为 cue 的 no。卡片应按此顺序排列（按推子号），而非按场景号。
    /// 为空时回退到 `faderOrderFromPhotos`（现场照片抄录的对应关系）。
    @Published var arrallIndex: [Int] = []

    /// 现场抄录的「推子顺序」（控制台 arrallIndex 读不到时的兜底）。
    ///
    /// 来源：2026-12-26 拍摄的调光台推子页照片（4 页共 40 个推子），
    /// 2026-12-27 由用户逐格核对确认。
    /// 白色小字 = 推子号，绿色小字 = 场景号（cue.no）。
    /// 数组 = 按推子号 1→40 依次排列的场景号；空推子（无场景）已跳过。
    static let faderOrderFromPhotos: [Int] = [
        // 第 1 页：推子 1…8（推子 9、10 为空）
        23, 24, 25, 26, 27, 29, 30, 1,
        // 第 2 页：推子 11…20
        34, 35, 36, 37, 38, 42, 41, 40, 33, 39,
        // 第 3 页：推子 21…30
        43, 44, 45, 46, 8, 7, 32, 28, 2, 3,
        // 第 4 页：推子 32、38、39（推子 31/33/34/35/36/37/40 为空）
        6, 5, 4,
    ]

    /// 实际生效的排列顺序：优先用控制台 arrallIndex，读不到则用照片抄录表
    var effectiveOrder: [Int] {
        arrallIndex.isEmpty ? Self.faderOrderFromPhotos : arrallIndex
    }

    /// **调音台固定 100 格槽位表**（下标 i 对应推子 i+1，值为该推子上的场景号；nil = 空推子）。
    ///
    /// 来源：2026-12-27 用户逐格核对确认的照片抄录，对应调音台 **10 页 × 10 推子 = 100 推子**。
    /// 用户确认：调光台一共有 10 页、100 个推子。
    ///   第 1 页 推子 1–10：23,24,25,26,27,29,30,1,空,空
    ///   第 2 页 推子 11–20：34,35,36,37,38,42,41,40,33,39
    ///   第 3 页 推子 21–30：43,44,45,46,8,7,32,28,2,3
    ///   第 4 页 推子 31–40：空,6,空,空,空,空,空,5,4,空
    ///   第 5–10 页 推子 41–100：用户未拍/为空白，全部空推子（nil），显示为空白页。
    /// 共 31 个非空推子。这张表是「程序块与调音台对齐」的基准：
    /// 分页时按 10 格/页切分，每格标注推子号，空推子也占位。
    static let faderSlots100: [Int?] = [
        23, 24, 25, 26, 27, 29, 30, 1,    nil, nil,            // 推子 1–10
        34, 35, 36, 37, 38, 42, 41, 40, 33, 39,                  // 推子 11–20
        43, 44, 45, 46,  8,  7, 32, 28,  2,  3,                 // 推子 21–30
         nil, 6, nil, nil, nil, nil, nil, 5, 4, nil,            // 推子 31–40
        // 推子 41–100（第 5–10 页）：用户确认调光台共 100 推子，其余为空白
        nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,       // 41–50
        nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,       // 51–60
        nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,       // 61–70
        nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,       // 71–80
        nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,       // 81–90
        nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,       // 91–100
    ]

    /// 调音台每页推子数
    static let fadersPerPage = 10

    /// 总页数（100 格 ÷ 10 = 10 页）
    static var faderPageCount: Int {
        (Self.faderSlots100.count + Self.fadersPerPage - 1) / Self.fadersPerPage
    }

    /// 取某页（0 起）的 10 格槽位：(推子号, 场景号?)。
    /// 优先用控制台 **arrallIndex**（动态推子顺序，可覆盖第 5–10 页真实场景号），
    /// 读不到时回退到照片抄录的固定 100 格表（第 5–10 页为空白）。
    func faderSlots(page: Int) -> [(fader: Int, sceneNo: Int?)] {
        // 动态槽位：arrallIndex 非空时按它构建（下标 i 对应推子 i+1）
        if !arrallIndex.isEmpty {
            let order = arrallIndex
            var slots = [Int?](repeating: nil, count: Self.faderSlots100.count)
            for (i, no) in order.enumerated() where i < slots.count {
                slots[i] = no
            }
            return slicePage(slots, page: page)
        }
        // 兜底：照片抄录固定表
        return slicePage(Self.faderSlots100, page: page)
    }

    /// 从给定槽位数组切出某页的 10 格
    private func slicePage(_ slots: [Int?], page: Int) -> [(fader: Int, sceneNo: Int?)] {
        let start = page * Self.fadersPerPage
        guard start < slots.count else { return [] }
        let end = min(start + Self.fadersPerPage, slots.count)
        var out: [(Int, Int?)] = []
        for i in start..<end {
            out.append((i + 1, slots[i]))
        }
        return out
    }

    /// 某个场景号（cue.no）对应的**推子号**（1–100）。
    /// 以调音台固定槽位表为准，与「白色推子号 + 绿色场景号」一一对应；找不到返回 nil。
    func faderNumber(for no: Int) -> Int? {
        Self.faderSlots100.firstIndex { $0 == no }.map { $0 + 1 }
    }

    /// arrallIndex 的**原始字符串**（未经解析），供调试页原样显示
    @Published var arrallIndexRaw: String = ""

    /// 最近一次收到的原始 webdata 响应（调试页显示）
    @Published var lastWebdataDebug: String = ""

    /// 调试用：收到过的最后若干条原始消息（调试页显示）
    @Published var debugLog: [String] = []
    private let debugLogMax = 30
    private func appendDebugLog(_ line: String) {
        debugLog.append(line)
        if debugLog.count > debugLogMax {
            debugLog.removeFirst(debugLog.count - debugLogMax)
        }
    }

    /// 调试用：强制重新拉一遍 cues + arrallIndex（并刷新）
    func debugRefetch() {
        send(["cmd": "cues"])
        requestArrallIndex()
    }

    /// 应用推子顺序（对照原版 arrallIndex watcher）：
    /// 先按推子顺序里的 no 取卡片，剩余未在顺序里的卡片追加到末尾（保持原顺序）。
    /// 顺序来源：控制台 arrallIndex 优先，读不到时用照片抄录的 `faderOrderFromPhotos`。
    private func applyArrallIndex() {
        let order = effectiveOrder
        guard !order.isEmpty else { return }

        var ordered: [CueItem] = []
        ordered.reserveCapacity(cues.count)
        var seen = Set<Int>()
        for no in order {
            guard !seen.contains(no) else { continue }
            if let c = cues.first(where: { $0.no == no }) {
                ordered.append(c)
                seen.insert(no)
            }
        }
        // 未在顺序里的（新增的推子/新场景）追加在后，保持控制台返回的原始顺序
        for c in cues where !seen.contains(c.no) {
            ordered.append(c)
            seen.insert(c.no)
        }
        // 用 no 去重，防止控制台返回重复项导致卡片重复
        if ordered.count == cues.count { cues = ordered }
    }

    /// 全局亮度百分比（原版：sollTip = dimmer / 255）
    var dimmerPercent: Int { Int((Double(dimmer) / 255.0 * 100.0).rounded()) }

    /// 全局速度百分比（原版：sollTip = allspeed / 255 * 2，
    /// 即 255 对应 2.0 倍速，127 对应 1.0 倍速 = 100%）
    var allSpeedPercent: Int { Int((Double(allSpeed) / 255.0 * 200.0).rounded()) }

    // MARK: - 私有

    private var task: URLSessionWebSocketTask?
    private var session: URLSession!
    private var retryCount = 0
    private let queue = DispatchQueue(label: "ws.huayong")

    /// 最近一次收到的二进制帧（卡片背景图）。
    /// 原版协议：先发 `{cmd:"download",file:文件名,no:编号}` 请求，
    /// 控制台回二进制帧 + `{cmd:"download",no:编号}` 文本帧（顺序不固定）。
    private var pendingImageData: Data?

    /// 已发出但尚未拿到图片的请求（no 队列），用于处理二进制先到的情况
    private var pendingImageRequests: [Int] = []

    /// 连接失败后最多重试次数
    private let maxRetry = 3

    private override init() {
        super.init()
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }

    // MARK: - 连接管理

    /// 连接控制台。默认端口 25663。
    /// 注意：真正的连接建立在 `didOpen` 回调之后。
    /// 这里只创建 task 并 resume，不提前置 connected=true、不发命令，
    /// 避免「连接失败但界面显示已连接」或「在连接真正建立前发命令被丢弃」。
    func connect(host: String, port: Int = 25663) {
        guard !host.isEmpty else { return }
        let urlStr = "ws://\(host):\(port)"
        guard let url = URL(string: urlStr) else { return }

        disconnect(silently: true)
        currentHost = host
        retryCount = 0
        // 置为「连接中」（区别于已连接/未连接）
        connecting = true
        lastError = ""

        let t = session.webSocketTask(with: url)
        task = t
        t.resume()
        // 连接超时保护：8 秒内 didOpen 未回调则视为失败（IP 可达但端口未开/被防火墙挡）
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            guard let self, self.connecting, !self.connected else { return }
            self.lastError = "连接超时（\(host):\(port) 无响应）"
            self.connecting = false
            self.connected = false
            self.task = nil
        }
        // 不在 connect 里启动 receiveLoop / 发送命令 —— 统一在 didOpen 里做
    }

    func disconnect(silently: Bool = false) {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        connected = false
        connecting = false
        if !silently {
            currentHost = ""
            cues = []
            playingScene = []
        }
    }

    /// 心跳（原版 cmd:"alive"）
    private func sendAlive() {
        send(["cmd": "alive"])
    }

    // MARK: - 发送

    /// 发送 JSON 字典
    func send(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let text = String(data: data, encoding: .utf8) else { return }
        sendRaw(text)
    }

    func sendRaw(_ text: String) {
        guard let task else { return }
        task.send(.string(text)) { [weak self] err in
            if let err {
                print("[WS] send error:", err.localizedDescription)
                self?.markDisconnected()
            }
        }
    }

    // MARK: - 灯光控制（对照原版 3a3ad385-legacy.js）

    /// 请求灯光程序列表（原版：点击「刷新」/ 页面进入）
    func requestCueList() {
        send(["cmd": "cues"])
    }

    /// 请求「正在播放」列表（cuesctrl/getplayscene）
    func requestPlayingScene() {
        send(["cmd": "cuesctrl", "opt": "getplayscene"])
    }

    /// 请求推子顺序（webdata/arrallIndex）—— 原版在 cues 返回后立刻读它
    func requestArrallIndex() {
        send(["cmd": "webdata", "opt": "read", "name": "arrallIndex"])
    }

    /// 调试页用：读任意 webdata 键的原始值
    func debugReadWebdata(_ name: String) {
        send(["cmd": "webdata", "opt": "read", "name": name])
    }

    /// 当前连接连续 ping 失败次数。单次失败不断开（部分控制台不响应 ping 帧），
    /// 连续 2 次才判定为僵尸连接并断开重连。
    private var pingFailStreak = 0

    /// 检测**当前连接**是否真的还活着（WS 协议级 ping）。
    ///
    /// 为什么需要它：`connected` 只是个标志，TCP 已断但 URLSession 还没回调失败时
    /// 它仍然是 true（僵尸连接）——这正是「没连接却显示在线」的根因。
    /// 只有 ping 得到回执才能证明控制台还在响应。
    func isCurrentConnectionAlive(timeout: TimeInterval = 2,
                                  completion: @escaping (Bool) -> Void) {
        guard connected, let task else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        let lock = NSLock()
        var done = false
        func finish(_ ok: Bool) {
            lock.lock(); let already = done; done = true; lock.unlock()
            if already { return }
            if ok {
                self.pingFailStreak = 0
            } else {
                self.pingFailStreak += 1
                // 连续 2 次 ping 无回执才断开，避免误伤不响应 ping 的控制台
                if self.pingFailStreak >= 2 { self.markDisconnected() }
            }
            DispatchQueue.main.async { completion(ok) }
        }
        task.sendPing { err in finish(err == nil) }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
            finish(false)
        }
    }

    /// 用**真实 WebSocket 握手**探测某台主机是否在线。
    ///
    /// 与 TCP 探测的区别：只有真正完成 WS 握手（控制台服务在跑、协议对得上）才算在线。
    /// 原版就是把「能打开 ws://ip:25663」当作在线依据（onopen 时 networkstatus=true）。
    ///
    /// - 完成回调在主线程；true = 在线。
    func probeHost(_ host: String, port: Int = 25663, timeout: TimeInterval = 3,
                   completion: @escaping (Bool) -> Void) {
        guard !host.isEmpty, let url = URL(string: "ws://\(host):\(port)") else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = timeout
        cfg.waitsForConnectivity = false
        let sess = URLSession(configuration: cfg)
        let task = sess.webSocketTask(with: url)

        let lock = NSLock()
        var finished = false
        func finish(_ ok: Bool) {
            lock.lock()
            let already = finished
            finished = true
            lock.unlock()
            if already { return }
            task.cancel(with: .goingAway, reason: nil)
            sess.invalidateAndCancel()
            DispatchQueue.main.async { completion(ok) }
        }

        task.resume()
        // 能发出首帧 = 握手成功（send 的 completion 在帧真正写出后回调）
        task.send(.string("{\"cmd\":\"alive\"}")) { err in
            finish(err == nil)
        }
        // 超时保护：控制台不在/端口不通时 send 会一直挂着
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
            finish(false)
        }
    }

    /// 重命名控制台上的工程文件（原版 typesOf:2）
    /// 原版：`{cmd:"renamefile", name:"新名"}` → 再发 `{cmd:"show"}` 刷新
    func renameProjectFile(_ name: String) {
        send(["cmd": "renamefile", "name": name])
        send(["cmd": "show"])
    }

    /// 重命名某个灯光场景（原版 typesOf:1）
    /// 原版：`{cmd:"cuesctrl", opt:"rename", no:N, name:"新名"}`
    func renameCue(no: Int, name: String) {
        send(["cmd": "cuesctrl", "opt": "rename", "no": no, "name": name])
    }

    /// 播放 / 停止某个灯光程序（原版 playTap）
    ///
    /// 原版逻辑：
    /// ```
    /// if (running === 1) → {cmd:"playback", act:0, val:0, no}     // 推杆归零 = 停止
    /// else               → {cmd:"playback", act:0, val:255, no}   // 推杆 100% = 播放
    /// ```
    /// 播放 / 停止某个灯光程序。
    ///
    /// 完整还原原版 `playTap` 分支：
    /// - `running == 1` → 停止：`{cmd:"playback", act:0, val:0, no}`
    /// - `running == 2` → 熄灭输出：`{cmd:"playback", act:-9, val:1, no}`
    /// - 其他（0）      → 播放：`{cmd:"playback", act:0, val:255, no}`
    ///
    /// 若开启「停止所有」模式（S.value），先发 `opt:"playscenestop"` 再发本条。
    func toggleCue(_ cue: CueItem, stopAllMode: Bool = false) {
        switch cue.running {
        case 1:
            if stopAllMode {
                send(["cmd": "playback", "opt": "playscenestop"])
            } else {
                send(["cmd": "playback", "act": 0, "val": 0, "no": cue.no])
            }

        case 2:
            send(["cmd": "playback", "act": -9, "val": 1, "no": cue.no])

        default:
            if stopAllMode {
                send(["cmd": "playback", "opt": "playscenestop"])
            }
            send(["cmd": "playback", "act": 0, "val": 255, "no": cue.no])
        }
    }

    /// 直接播放指定编号
    func play(no: Int) {
        send(["cmd": "playback", "act": 0, "val": 255, "no": no])
    }

    /// 停止指定编号
    func stop(no: Int) {
        send(["cmd": "playback", "act": 0, "val": 0, "no": no])
    }

    /// 停止所有（原版 opt:"playscenestop"）
    func stopAll() {
        send(["cmd": "playback", "opt": "playscenestop"])
    }

    /// 设置亮度 0..100（推杆值 = 255 * push / 100）
    func setBrightness(no: Int, percent: Int) {
        let val = Int(255.0 * Double(max(0, min(100, percent))) / 100.0)
        send(["cmd": "playback", "act": 0, "val": val, "no": no])
    }

    /// 设置播放速度（act:-8，单个程序）。
    /// 原版 SwitchSed：`sollValue = 255 * (100 * speed) / 400`，speed 取值 0..4。
    /// 即 val = 63.75 × speed，speed=4 时 val=255（100%），speed=1 时 63.75。
    /// 这里用 speedPercent（0..100，100% = speed 4.0 满速）换算：
    ///   val = 255 × speedPercent / 100
    func setSpeed(no: Int, percent: Int) {
        let p = Double(max(0, min(100, percent)))
        let val = 255.0 * p / 100.0
        send(["cmd": "playback", "act": -8, "val": val, "no": no])
    }

    // MARK: - 全局亮度 / 全局速度（底栏左右两端）
    //
    // 逆向自 ddd8bb47.js 的 Slider 组件：
    //   solltype "F" → {cmd:"playback", act:-5, val:X}   ← 全局亮度（无 no 字段）
    //   solltype "G" → {cmd:"playback", act:-4, val:X}   ← 全局速度（无 no 字段）
    // val 取值 0..255，界面显示百分比 = val / 255。

    /// 全局亮度（底栏左侧）
    func setGlobalBrightness(percent: Int) {
        let p = Double(max(0, min(100, percent)))
        let val = Int((255.0 * p / 100.0).rounded())
        dimmer = val
        send(["cmd": "playback", "act": -5, "val": val])
    }

    /// 全局速度（底栏右侧）
    /// percent 0..200，100 = 原速（对应 val 127），200 = 2 倍速（val 255）
    func setGlobalSpeed(percent: Int) {
        let p = Double(max(0, min(200, percent)))
        let val = Int((p / 200.0 * 255.0).rounded())
        allSpeed = val
        send(["cmd": "playback", "act": -4, "val": val])
    }

    /// 独显模式（act:-1 val:1）
    func soloDisplay(no: Int) {
        send(["cmd": "playback", "act": -1, "val": 1, "no": no])
    }

    /// 重置推杆（对照原版 ResetRotation 完整逻辑）：
    /// - 空闲（running==0）：act:-2 → 50ms 后 act:0,val:0（push=0）→ 100ms 后 act:-8,val:63.75（speed=1.0）
    /// - 播放中（running>=1）：50ms 后 act:0,val:255（push=1）→ 100ms 后 act:-8,val:63.75（speed=1.0）
    func resetFader(no: Int, running: Int = 0) {
        if running == 0 {
            send(["cmd": "playback", "act": -2, "val": 0, "no": no])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.send(["cmd": "playback", "act": 0, "val": 0, "no": no])
                if let idx = self?.cues.firstIndex(where: { $0.no == no }) {
                    self?.cues[idx].push = 0
                }
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.send(["cmd": "playback", "act": 0, "val": 255, "no": no])
                if let idx = self?.cues.firstIndex(where: { $0.no == no }) {
                    self?.cues[idx].push = 255
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.send(["cmd": "playback", "act": -8, "val": 63.75, "no": no])
            if let idx = self?.cues.firstIndex(where: { $0.no == no }) {
                self?.cues[idx].speed = 1.0
            }
        }
    }

    /// 读取手动追光配置（webdata/followSpot）
    func requestFollowSpot() {
        send(["cmd": "webdata", "opt": "read", "name": "followSpot"])
    }

    /// 写入完整追光数据（原版 webdata/write，data = JSON.stringify(FollowSpotData)）
    func saveFollowSpotData() {
        guard let data = try? JSONEncoder().encode(followSpotData),
              let json = String(data: data, encoding: .utf8) else { return }
        send(["cmd": "webdata", "opt": "write", "name": "followSpot", "data": json])
    }

    // MARK: - 追光 CRUD（对照原版 followspot 组件 X/U/N 方法）

    /// 添加追光（原版 X：RecordID+=1, data.push, write + read）
    func addFollowSpot(_ item: FollowSpotItem) {
        followSpotData.recordID += 1
        var it = item
        it.id = followSpotData.recordID
        followSpotData.data.append(it)
        saveFollowSpotData()
        requestFollowSpot()
    }

    /// 修改追光（原版 U：splice 替换，write + read）
    func updateFollowSpot(_ item: FollowSpotItem) {
        if let idx = followSpotData.data.firstIndex(where: { $0.id == item.id }) {
            followSpotData.data[idx] = item
        }
        saveFollowSpotData()
        requestFollowSpot()
    }

    /// 删除追光（原版 N：splice 删除，write + read）
    func deleteFollowSpot(id: Int) {
        followSpotData.data.removeAll { $0.id == id }
        saveFollowSpotData()
        requestFollowSpot()
    }

    /// 起点开关（原版：rise 切换 → playback act:0 val:255/0 no:startingpoint）
    func toggleFollowSpotRise(_ item: FollowSpotItem) {
        guard let idx = followSpotData.data.firstIndex(where: { $0.id == item.id }) else { return }
        followSpotData.data[idx].rise.toggle()
        let rise = followSpotData.data[idx].rise
        if let no = Int(item.startingpoint) {
            send(["cmd": "playback", "act": 0, "val": rise ? 255 : 0, "no": no])
        }
        // 原版：100ms 后写回（防抖）
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.saveFollowSpotData()
        }
    }

    /// 终点开关（原版：end 切换 → playback act:0 val:255/0 no:endpoint）
    func toggleFollowSpotEnd(_ item: FollowSpotItem) {
        guard let idx = followSpotData.data.firstIndex(where: { $0.id == item.id }) else { return }
        followSpotData.data[idx].end.toggle()
        let end = followSpotData.data[idx].end
        if let no = Int(item.endpoint) {
            send(["cmd": "playback", "act": 0, "val": end ? 255 : 0, "no": no])
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.saveFollowSpotData()
        }
    }

    /// 滑块调终点亮度（原版：playback act:0 val:SliderValue/100*255 no:endpoint）
    func setFollowSpotSlider(_ item: FollowSpotItem, value: Int) {
        guard let idx = followSpotData.data.firstIndex(where: { $0.id == item.id }) else { return }
        followSpotData.data[idx].sliderValue = max(0, min(100, value))
        if let no = Int(item.endpoint) {
            let val = Int(Double(followSpotData.data[idx].sliderValue) / 100.0 * 255.0)
            send(["cmd": "playback", "act": 0, "val": val, "no": no])
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.saveFollowSpotData()
        }
    }

    /// 读取隐藏显示（webdata/HideDisplayData）
    func requestHideDisplay() {
        send(["cmd": "webdata", "opt": "read", "name": "HideDisplayData"])
    }

    /// 切换隐藏显示
    func setHideDisplay(_ on: Bool) {
        send(["cmd": "webdata", "opt": "write", "name": "HideDisplayData", "data": on ? "1" : "0"])
    }

    // MARK: - 接收

    private func receiveLoop() {
        guard let task else { return }
        task.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let msg):
                switch msg {
                case .string(let text):
                    self.handle(text)
                case .data(let data):
                    // 控制台用二进制帧回传卡片背景图
                    // 能解成 JSON 的就是文本消息，否则视为图片二进制
                    if let text = String(data: data, encoding: .utf8),
                       text.hasPrefix("{") {
                        self.handle(text)
                    } else {
                        self.handleBinaryImage(data)
                    }
                @unknown default: break
                }
                self.receiveLoop()
            case .failure(let err):
                print("[WS] receive error:", err.localizedDescription)
                // 记录错误信息，方便在连接弹窗里展示（主动取消不算错误）
                if let urlErr = err as? URLError, urlErr.code == .cancelled {
                    // 主动取消，不记录
                } else {
                    lastError = err.localizedDescription
                }
                self.markDisconnected()
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cmd = obj["cmd"] as? String else { return }

        let opt = obj["opt"] as? String ?? ""

        // JSON 解析已在后台线程（receiveLoop 的 URLSession delegate queue）。
        // 这里只做轻量分支判断，重的数组构建放后台，仅 @Published 赋值切主线程。
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lastMessage = text
            switch cmd {

            // 灯光程序列表
            case "cues":
                if let arr = obj["palyback"] as? [[String: Any]] {
                    // 调试页：记录控制台返回的原始顺序（用于对照推子顺序）
                    let rawNos = arr.compactMap { $0["no"] as? Int }
                    let rawKeys = Set(arr.flatMap { $0.keys })
                        .sorted().joined(separator: ",")
                    self.appendDebugLog("cues ← 原始顺序 \(rawNos.map { "#\($0)" }.joined(separator: ","))  字段[\(rawKeys)]")
                    // 数组构建放后台线程，避免主线程卡顿
                    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                        guard let self else { return }
                        let fresh = arr.compactMap { CueItem(json: $0) }
                        DispatchQueue.main.async {
                            // 保留已下载过的图片，避免刷新时闪白
                            var old: [Int: Data] = [:]
                            for c in self.cues { if let d = c.imageData { old[c.no] = d } }
                            self.cues = fresh.map { c in
                                var x = c
                                if let d = old[c.no] { x.imageData = d }
                                return x
                            }
                            // 按推子顺序（arrallIndex）重排
                            self.applyArrallIndex()
                            // 逐条拉取手写标注图（节流，避免一次性打爆连接）
                            self.fetchCueImages()
                            // 总亮度 / 总速度（控制台在 cues 消息里附带）
                            if let d = obj["dimmer"] as? Int { self.dimmer = d }
                            if let s = obj["allspeed"] as? Int { self.allSpeed = s }
                        }
                    }
                }

            // 灯光控制页数据（无 opt 参数时为整表）
            case "cuesctrl":
                if let arr = obj["palyback"] as? [[String: Any]] {
                    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                        guard let self else { return }
                        let fresh = arr.compactMap { CueItem(json: $0) }
                        DispatchQueue.main.async {
                            var old: [Int: Data] = [:]
                            for c in self.cues { if let d = c.imageData { old[c.no] = d } }
                            self.cues = fresh.map { c in
                                var x = c
                                if let d = old[c.no] { x.imageData = d }
                                return x
                            }
                            self.applyArrallIndex()
                            self.fetchCueImages()
                        }
                    }
                } else if let arr = obj["playing"] as? [Int] {
                    self.playingScene = arr
                    for i in self.cues.indices {
                        self.cues[i].running = arr.contains(self.cues[i].no) ? 1 : 0
                    }
                }

            // 推杆 / 播放状态回推
            // 原版：a.running = o.act; a.push = (o.act === 0 ? 0 : 1)
            case "playback":
                if let no = obj["no"] as? Int {
                    if let idx = self.cues.firstIndex(where: { $0.no == no }) {
                        let act = obj["act"] as? Int ?? 0
                        if let val = obj["val"] as? Int {
                            self.cues[idx].push = val
                        }
                        self.cues[idx].running = (act != 0 ? act : (self.cues[idx].push > 0 ? 1 : 0))
                    }
                }

            // 背景图下载完成。
            // 原版流程：卡片 img 字段是文件名 → 图片加载失败触发请求
            //   {cmd:"download",file:"xxx.png",no:编号}
            // 控制台回：{cmd:"download",no:编号} 文本帧 + 紧随其后的二进制帧
            case "download":
                if let no = obj["no"] as? Int {
                    if obj["error"] != nil {
                        // 控制台取图失败
                        self.pendingImageRequests.removeAll { $0 == no }
                        if let idx = self.cues.firstIndex(where: { $0.no == no }) {
                            self.cues[idx].imageData = nil
                        }
                    } else if let data = self.pendingImageData,
                              let idx = self.cues.firstIndex(where: { $0.no == no }) {
                        // 二进制先到、文本帧后到：这里认领
                        self.cues[idx].imageData = data
                        self.pendingImageData = nil
                        self.pendingImageRequests.removeAll { $0 == no }
                    }
                    // 否则：文本帧先到，二进制还没来 —— 保持 no 在待处理队列里，
                    // 等 handleBinaryImage 收到二进制时再绑定（不能提前移除）
                }

            // 持久化读回
            case "webdata":
                if opt == "read" {
                    let name = obj["name"] as? String ?? ""
                    let val = obj["data"] as? String ?? ""
                    if name == "followSpot" {
                        // 原版 data 是 JSON 字符串 {RecordID, data:[...]}
                        if let d = val.data(using: .utf8),
                           let decoded = try? JSONDecoder().decode(FollowSpotData.self, from: d) {
                            self.followSpotData = decoded
                        } else if val == "1" || val == "true" {
                            // 兼容旧版布尔值：视为开启一条空追光
                            self.followSpotData = FollowSpotData(recordID: 1,
                                data: [FollowSpotItem(id: 1, name: "手动追光", rise: true)])
                        } else {
                            self.followSpotData = FollowSpotData()
                        }
                    }
                    if name == "HideDisplayData" { self.hideDisplay = (val == "1" || val == "true") }
                    if name == "arrallIndex" {
                        // 推子顺序：data 是 JSON 数组字符串，如 "[3,1,2]"
                        self.arrallIndexRaw = val
                        if let d = val.data(using: .utf8),
                           let arr = try? JSONDecoder().decode([Int].self, from: d) {
                            self.arrallIndex = arr
                        } else {
                            // 容错：逗号分隔
                            let arr = val.split(separator: ",").compactMap {
                                Int($0.trimmingCharacters(in: .whitespaces))
                            }
                            if !arr.isEmpty { self.arrallIndex = arr }
                        }
                        self.applyArrallIndex()
                        self.appendDebugLog("arrallIndex ← \(val.isEmpty ? "(空)" : val)")
                    }
                    // 记录所有 webdata 响应，方便调试页排查字段格式
                    if !name.isEmpty {
                        self.lastWebdataDebug = "name=\(name)  data=\(val.isEmpty ? "(空)" : val)"
                        if name != "arrallIndex" {
                            self.appendDebugLog("webdata[\(name)] ← \(val.isEmpty ? "(空)" : val)")
                        }
                    }
                }

            default:
                break
            }
        }
    }

    /// 逐条拉取卡片的背景图（调光台为每个程序画的手写标注图）。
    ///
    /// 原版流程（对照 3a3ad385 的 onImageError）：
    ///   卡片 img 字段是文件名 → <img src=文件名> 加载失败 → onError
    ///   → 发 {cmd:"download",file:文件名,no:编号}
    ///   → 控制台回 {cmd:"download",no:编号} 文本帧 + 二进制帧
    ///   → new Blob([data]) → ObjectURL → 赋给 cue.img
    ///
    /// 调度延迟放**后台队列**（避免主线程被几十个 asyncAfter 占满导致界面停顿），
    /// 但 pendingImageRequests 与 send 回主线程执行，避免与 handleBinaryImage 竞争。
    private func fetchCueImages() {
        // img 可能已是 URL（直接渲染），也可能是文件名（需要 download）
        let missing = cues.filter {
            !$0.imgFile.isEmpty && $0.imageData == nil && !$0.imgIsDirectURL
        }
        guard !missing.isEmpty else { return }

        for (i, cue) in missing.enumerated() {
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + Double(i) * 0.12) { [weak self] in
                guard let self, self.connected else { return }
                DispatchQueue.main.async {
                    guard self.connected else { return }
                    // 已请求过的不重复请求
                    if self.pendingImageRequests.contains(cue.no) { return }
                    self.pendingImageRequests.append(cue.no)
                    self.send(["cmd": "download", "file": cue.imgFile, "no": cue.no])
                }
            }
        }
    }

    /// 手动补拉单张卡片图片（点刷新或图片缺失时）
    func fetchImage(for no: Int) {
        guard let cue = cues.first(where: { $0.no == no }),
              cue.needsImageDownload else { return }
        pendingImageRequests.append(no)
        send(["cmd": "download", "file": cue.imgFile, "no": no])
    }

    /// 收到卡片背景图的二进制帧。
    ///
    /// 原版把二进制转成 Blob URL 存进 `wsimg`，随后的 `{cmd:"download",no}` 文本帧
    /// 再取 `wsimg` 赋值给对应卡片。这里做双向兜底：
    /// - 若队列里有等待中的请求，直接把图绑定到最早那个（处理二进制先到）
    /// - 否则暂存，等 download 文本帧到达时再绑定
    private func handleBinaryImage(_ data: Data) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            if let no = self.pendingImageRequests.first,
               let idx = self.cues.firstIndex(where: { $0.no == no }) {
                self.cues[idx].imageData = data
                self.pendingImageRequests.removeFirst()
                self.pendingImageData = nil
            } else {
                // 没有待处理的请求：暂存，等 download 文本帧来认领
                self.pendingImageData = data
            }
        }
    }

    private func markDisconnected() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.connected = false
            self.connecting = false
            self.task = nil
            // 自动重连
            if self.retryCount < self.maxRetry, !self.currentHost.isEmpty {
                self.retryCount += 1
                let host = self.currentHost
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                    self?.connect(host: host)
                }
            }
        }
    }
}

// MARK: - URLSessionWebSocketDelegate

extension WSService: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol protocol: String?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.connected = true
            self.connecting = false
            self.retryCount = 0
            self.lastError = ""
            // 连接真正建立后才启动接收循环 + 拉数据（原版在 onOpen 后 send cues）
            self.receiveLoop()
            self.sendAlive()
            self.requestCueList()
            self.requestArrallIndex()
            self.requestPlayingScene()
            self.requestFollowSpot()
            self.requestHideDisplay()
        }
    }

    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
                    reason: Data?) {
        markDisconnected()
    }

    /// 连接建立失败（主机不通 / 端口拒绝 / 超时）。
    /// 原版 WebView + JS 场景不会触发这里，但 iOS URLSession 会，
    /// 缺这个回调会导致「连接中」永远卡住。
    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didFailWithError error: Error) {
        let desc = error.localizedDescription
        print("[WS] connect failed:", desc)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.connected = false
            self.connecting = false
            self.lastError = desc
            // 连接失败也尝试自动重连（主机可能稍后才上线）
            if self.retryCount < self.maxRetry, !self.currentHost.isEmpty {
                self.retryCount += 1
                let host = self.currentHost
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                    self?.connect(host: host)
                }
            }
        }
    }
}

// MARK: - 灯光程序（Cue）模型

/// 一张灯光控制卡片（控制台里已编好的灯光程序）
struct CueItem: Identifiable, Equatable {
    var id: Int { no }

    /// 场景编号（卡片左上角数字，截图里为青色小号数字）
    var no: Int
    /// 场景名（卡片标题，白色）
    var name: String

    /// 播放状态。原版语义（对照 playTap 分支）：
    /// - `0`   空闲，点击 → 播放（act:0, val:255）
    /// - `1`   正在播放，点击 → 停止（act:0, val:0）
    /// - `2`   已熄灭输出，点击 → act:-9, val:1
    /// - `100` 正在重置推杆中（StopClicking 时置位）
    var running: Int

    /// 推杆值 0..255（100% = 255）
    var push: Int
    /// 播放速度（0..4，对应原版 speed 字段）
    var speed: Double

    /// 卡片背景图的来源标识（原版 `img` 字段）。
    /// 通常是**文件名**（如 "1712.png"），加载失败后再发 download 命令取二进制；
    /// 也可能是已可用的 URL（http/data/blob 前缀），此时直接渲染。
    var imgFile: String
    /// 已下载的图片二进制（收到二进制帧后填入）
    var imageData: Data?

    /// `img` 是否已是可直接使用的 URL
    var imgIsDirectURL: Bool {
        let lower = imgFile.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://")
            || lower.hasPrefix("data:") || lower.hasPrefix("blob:")
    }

    /// 是否需要向控制台请求图片二进制
    var needsImageDownload: Bool {
        !imgFile.isEmpty && !imgIsDirectURL && imageData == nil
    }

    /// 是否被选中
    var selected: Bool

    /// 是否处于播放中（用于 UI 判断）
    var isPlaying: Bool { running == 1 }
    /// 是否已熄灭输出
    var isBlackout: Bool { running == 2 }

    /// 程序块默认亮度（用户要求：所有程序块默认亮度 30%）。
    /// 控制台未启动时 push 为 0，此时按默认 30% 显示与下发。
    static let defaultBrightnessPercent = 30

    /// 亮度百分比（0..100），原版：100 * push / 255。
    /// push 为 0（未启动）时返回默认 30%，其余按实际推杆值换算。
    var brightnessPercent: Int {
        push == 0
            ? Self.defaultBrightnessPercent
            : Int((Double(push) / 255.0 * 100.0).rounded())
    }

    /// 速度百分比（0..100），原版：100 * speed / 4
    var speedPercent: Int {
        Int((speed / 4.0 * 100.0).rounded())
    }

    init(json: [String: Any]) {
        no = json["no"] as? Int ?? 0
        name = json["name"] as? String ?? ""
        if let r = json["running"] as? Int { running = r }
        else if let r = json["running"] as? Bool { running = r ? 1 : 0 }
        else { running = 0 }
        push = json["push"] as? Int ?? 0
        if let s = json["speed"] as? Double { speed = s }
        else if let s = json["speed"] as? Int { speed = Double(s) }
        else { speed = 0 }
        imgFile = json["img"] as? String ?? ""
        imageData = nil
        selected = json["selected"] as? Bool ?? false
    }

    init(no: Int, name: String, running: Int = 0, push: Int = 255, speed: Double = 1) {
        self.no = no
        self.name = name
        self.running = running
        self.push = push
        self.speed = speed
        self.imgFile = ""
        self.imageData = nil
        self.selected = false
    }
}
