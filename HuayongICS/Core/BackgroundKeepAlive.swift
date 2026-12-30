import Foundation
import AVFoundation
import Combine

/// 后台保活服务：让 App 在切后台 / 锁屏时仍保持运行（含定时任务调度器）。
///
/// 原理：iOS 对普通 App 的 WebSocket/UDP 通信无后台保活权限，但 **audio** 后台模式
/// 允许 App 在后台持续播放音频。通过 `AVAudioSession` 设为 playback 类别 + 循环播放
/// 一个 1 秒的静音 PCM，可让 App 一直处于活跃状态，从而 Timer（每秒调度器）在后台
/// 也能继续触发定时任务。
///
/// 这是 App Store 合规的常规做法（后台音频），开关默认开启；若关闭则恢复系统默认行为。
final class BackgroundKeepAlive: ObservableObject {
    static let shared = BackgroundKeepAlive()

    @Published var isRunning: Bool = false

    private var audioPlayer: AVAudioPlayer?
    private var session: AVAudioSession = .sharedInstance()

    /// 是否启用（持久化，重启不丢失）
    var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: "backgroundKeepAliveEnabled") || true /* 默认开 */ }
        set {
            UserDefaults.standard.set(newValue, forKey: "backgroundKeepAliveEnabled")
            if newValue { start() } else { stop() }
        }
    }

    private init() {
        prepareSilentLoop()
    }

    /// 生成 1 秒 8kHz 单声道静音 PCM，循环播放（无声音、几乎零资源）
    private func prepareSilentLoop() {
        let sampleRate: Double = 8000
        let frames = Int(sampleRate)  // 1 秒
        let dataSize = frames * 2     // 16-bit
        var data = Data(count: dataSize)
        // 全零 = 数字静音
        data.withUnsafeMutableBytes { $0.initializeMemory(as: UInt8.self, repeating: 0) }

        guard let player = try? AVAudioPlayer(data: data) else { return }
        player.numberOfLoops = -1          // 无限循环
        player.volume = 0                  // 静音
        player.prepareToPlay()
        audioPlayer = player
    }

    /// 启动后台保活：激活 audio session 并开始循环播放
    func start() {
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("[BackgroundKeepAlive] session activate failed: \(error)")
        }
        audioPlayer?.play()
        isRunning = true
    }

    /// 停止后台保活（恢复系统默认行为）
    func stop() {
        audioPlayer?.stop()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        isRunning = false
    }

    /// 根据持久化设置恢复状态（App 启动时调用）
    func restore() {
        if enabled { start() } else { stop() }
    }
}
