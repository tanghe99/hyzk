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
    @Published private(set) var currentHost: String = ""

    /// 灯光程序列表（cmd:"cues" 的 palyback 数组）
    @Published var cues: [CueItem] = []

    /// 正在播放的场景编号（cuesctrl/getplayscene）
    @Published var playingScene: [Int] = []

    /// 手动追光开关（webdata/followSpot）
    @Published var followSpot: Bool = false

    /// 隐藏显示（webdata/HideDisplayData）
    @Published var hideDisplay: Bool = false

    /// 最近一次收到的原始消息（调试用）
    @Published var lastMessage: String = ""

    // MARK: - 私有

    private var task: URLSessionWebSocketTask?
    private var session: URLSession!
    private var retryCount = 0
    private let queue = DispatchQueue(label: "ws.huayong")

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
    func connect(host: String, port: Int = 25663) {
        guard !host.isEmpty else { return }
        let urlStr = "ws://\(host):\(port)"
        guard let url = URL(string: urlStr) else { return }

        disconnect(silently: true)
        currentHost = host
        retryCount = 0

        let t = session.webSocketTask(with: url)
        task = t
        t.resume()
        connected = true
        receiveLoop()
        sendAlive()
        requestCueList()
    }

    func disconnect(silently: Bool = false) {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        connected = false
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

    /// 播放 / 停止某个灯光程序（原版 playTap）
    ///
    /// 原版逻辑：
    /// ```
    /// if (running === 1) → {cmd:"playback", act:0, val:0, no}     // 推杆归零 = 停止
    /// else               → {cmd:"playback", act:0, val:255, no}   // 推杆 100% = 播放
    /// ```
    func toggleCue(_ cue: CueItem) {
        if cue.running {
            // 停止
            send(["cmd": "playback", "act": 0, "val": 0, "no": cue.no])
        } else {
            // 播放：推杆推到 100%
            send(["cmd": "playback", "act": 0, "val": 255, "no": cue.no])
            // 原版同时下发速度（act:-8, val:63.75）
            if cue.speed > 0 {
                send(["cmd": "playback", "act": -8, "val": 63.75, "no": cue.no])
            }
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

    /// 独显模式（act:-1 val:1）
    func soloDisplay(no: Int) {
        send(["cmd": "playback", "act": -1, "val": 1, "no": no])
    }

    /// 重置推杆（原版 ResetRotation：act:-2 → act:0）
    func resetFader(no: Int) {
        send(["cmd": "playback", "act": -2, "val": 0, "no": no])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.send(["cmd": "playback", "act": 0, "val": 0, "no": no])
        }
    }

    /// 读取手动追光配置（webdata/followSpot）
    func requestFollowSpot() {
        send(["cmd": "webdata", "opt": "read", "name": "followSpot"])
    }

    /// 切换手动追光（webdata/write）
    func setFollowSpot(_ on: Bool) {
        send(["cmd": "webdata", "opt": "write", "name": "followSpot", "data": on ? "1" : "0"])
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
                case .string(let text): self.handle(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) { self.handle(text) }
                @unknown default: break
                }
                self.receiveLoop()
            case .failure(let err):
                print("[WS] receive error:", err.localizedDescription)
                self.markDisconnected()
            }
        }
    }

    private func handle(_ text: String) {
        lastMessage = text
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cmd = obj["cmd"] as? String else { return }

        let opt = obj["opt"] as? String ?? ""

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch cmd {

            // 灯光程序列表
            case "cues":
                if let arr = obj["palyback"] as? [[String: Any]] {
                    self.cues = arr.compactMap { CueItem(json: $0) }
                }

            // 灯光控制页
            case "cuesctrl":
                if opt == "getplayscene", let arr = obj["playing"] as? [Int] {
                    self.playingScene = arr
                    // 同步更新每张卡片的 running
                    for i in self.cues.indices {
                        self.cues[i].running = arr.contains(self.cues[i].no)
                    }
                }

            // 推杆 / 播放状态回推
            case "playback":
                if let no = obj["no"] as? Int, let act = obj["act"] as? Int {
                    if let idx = self.cues.firstIndex(where: { $0.no == no }) {
                        if act == 0, let val = obj["val"] as? Int {
                            self.cues[idx].push = val
                            self.cues[idx].running = val > 0
                        }
                    }
                }

            // 持久化读回
            case "webdata":
                if opt == "read" {
                    let name = obj["name"] as? String ?? ""
                    let val = obj["data"] as? String ?? ""
                    if name == "followSpot" { self.followSpot = (val == "1" || val == "true") }
                    if name == "HideDisplayData" { self.hideDisplay = (val == "1" || val == "true") }
                }

            default:
                break
            }
        }
    }

    private func markDisconnected() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.connected = false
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
            self?.connected = true
            self?.retryCount = 0
        }
        // 连接建立后拉取数据
        requestCueList()
        requestPlayingScene()
        requestFollowSpot()
        requestHideDisplay()
    }

    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
                    reason: Data?) {
        markDisconnected()
    }
}

// MARK: - 灯光程序（Cue）模型

/// 一张灯光控制卡片（控制台里已编好的灯光程序）
struct CueItem: Identifiable, Equatable {
    var id: Int { no }

    /// 场景编号（卡片左上角红色数字）
    var no: Int
    /// 场景名（卡片标题，青色）
    var name: String
    /// 是否正在播放
    var running: Bool
    /// 推杆值 0..255（100% = 255）
    var push: Int
    /// 播放速度
    var speed: Double
    /// 卡片背景图（base64，原版 photo 上传的截图）
    var imageBase64: String
    /// 是否被选中
    var selected: Bool

    /// 亮度百分比（0..100）
    var brightnessPercent: Int {
        Int((Double(push) / 255.0 * 100.0).rounded())
    }

    init(json: [String: Any]) {
        no = json["no"] as? Int ?? 0
        name = json["name"] as? String ?? ""
        let r = json["running"] as? Int ?? 0
        running = (r == 1 || r > 0)
        push = json["push"] as? Int ?? 0
        if let s = json["speed"] as? Double { speed = s }
        else if let s = json["speed"] as? Int { speed = Double(s) }
        else { speed = 0 }
        imageBase64 = json["img"] as? String ?? ""
        selected = json["selected"] as? Bool ?? false
    }

    init(no: Int, name: String, running: Bool = false, push: Int = 255, speed: Double = 1) {
        self.no = no
        self.name = name
        self.running = running
        self.push = push
        self.speed = speed
        self.imageBase64 = ""
        self.selected = false
    }
}
