import Foundation

/// MIDI / 控台连接桥接。
/// 对应前端 `window.MIDI.connect / disconnect / info / getCues / playCue / saveCue / delCue / playUSB / playPush / pushMute`。
/// 在 iOS 上通过 CoreMIDI 发送实时控制消息（简化：本工程实现指令转发 + 状态机占位）。
final class MIDIBridge {
    static let shared = MIDIBridge()

    /// 对应 window.MIDI.connect(IP, password) -> 建立控台连接
    @discardableResult
    func connect(ip: String, password: String) -> Bool {
        guard !ip.isEmpty else { return false }
        MIDIClient.shared.start(host: ip, password: password)
        return true
    }

    /// 对应 window.MIDI.disconnect()
    func disconnect() {
        MIDIClient.shared.stop()
    }

    /// 对应 window.MIDI.info() -> base64 字符串（推子/通道状态快照）
    func info() -> String {
        let snapshot = MIDIClient.shared.snapshot()
        let json = try? JSONEncoder().encode(snapshot)
        return (json ?? Data()).base64EncodedString()
    }

    /// 对应 window.MIDI.getCues() -> JSON 字符串（场景列表）
    func getCues() -> String {
        let cues = SceneStore.shared.cues
        let json = try? JSONEncoder().encode(cues)
        return String(data: json ?? Data(), encoding: .utf8) ?? "[]"
    }

    /// 对应 window.MIDI.saveCue(serial)
    func saveCue(_ serial: String) {
        SceneStore.shared.saveCue(serial)
    }

    /// 对应 window.MIDI.delCue(serial)
    func delCue(_ serial: String) {
        SceneStore.shared.delCue(serial)
    }

    /// 对应 window.MIDI.playCue(index, serial)
    func playCue(_ index: Int, _ serial: String) {
        MIDIClient.shared.playCue(index, serial)
    }

    /// 对应 window.MIDI.playUSB(mode)
    func playUSB(_ mode: Int) {
        MIDIClient.shared.playUSB(mode)
    }

    /// 对应 window.MIDI.playPush(id, value)
    func playPush(_ id: Int, _ value: Float) {
        MIDIClient.shared.playPush(id, value)
    }

    /// 对应 window.MIDI.pushMute(id, quietIndex)
    func pushMute(_ id: Int, _ quietIndex: Int) {
        MIDIClient.shared.pushMute(id, quietIndex)
    }
}

/// CoreMIDI 客户端封装（简化占位实现，指令发送走 UDPService）
final class MIDIClient {
    static let shared = MIDIClient()
    private var running = false
    private var host: String = ""
    private var password: String = ""

    func start(host: String, password: String) {
        self.host = host
        self.password = password
        running = true
    }

    func stop() {
        running = false
    }

    func isRunning() -> Bool { running }

    struct Snapshot: Encodable {
        var host: String
        var connected: Bool
        var cues: Int
    }

    func snapshot() -> Snapshot {
        return Snapshot(host: host, connected: running, cues: SceneStore.shared.cues.count)
    }

    func playCue(_ index: Int, _ serial: String) {
        guard running else { return }
        // 播放 cue -> 通过 UDP 发送对应串口指令
        let cmd = "cue \(index) \(serial)"
        UDPService.shared.send(cmd, to: host, port: 23902)
    }

    func playUSB(_ mode: Int) {
        guard running else { return }
        UDPService.shared.send("usb \(mode)", to: host, port: 23902)
    }

    func playPush(_ id: Int, _ value: Float) {
        guard running else { return }
        UDPService.shared.send("push \(id) \(value)", to: host, port: 23902)
    }

    func pushMute(_ id: Int, _ quietIndex: Int) {
        guard running else { return }
        UDPService.shared.send("mute \(id) \(quietIndex)", to: host, port: 23902)
    }
}

/// 场景存储（对应 MIDI.getCues / saveCue / delCue）
final class SceneStore {
    static let shared = SceneStore()
    private(set) var cues: [Cue] = []

    struct Cue: Codable { var serial: String; var name: String }

    func saveCue(_ serial: String) {
        if !cues.contains(where: { $0.serial == serial }) {
            cues.append(Cue(serial: serial, name: "场景 \(cues.count + 1)"))
        }
    }

    func delCue(_ serial: String) {
        cues.removeAll { $0.serial == serial }
    }
}
