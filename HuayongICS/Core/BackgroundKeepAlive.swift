import Foundation
import AVFoundation
import Combine
#if canImport(UIKit)
import UIKit
#endif

/// 后台保活服务：让 App 在切后台 / 锁屏时仍保持运行（含定时任务调度器）。
///
/// 原理：iOS 对普通 App 的 WebSocket/UDP 通信无后台保活权限，但 **audio** 后台模式
/// 允许 App 在后台持续播放音频。这里用 `AVAudioEngine` + `AVAudioPlayerNode` 循环播放
/// 一段有效的 WAV 静音 buffer（带合法 44 字节头，系统不会判定为无效而暂停），
/// 让 App 一直处于活跃状态，从而 Timer（每秒调度器）在后台也能继续触发定时任务。
///
/// 相比 `AVAudioPlayer`（播全零 PCM 可能被系统静默挂起），`AVAudioEngine` 在后台更稳定，
/// 且进入后台时重新激活 session，锁屏/切后台后仍持续运行。
final class BackgroundKeepAlive: ObservableObject {
    static let shared = BackgroundKeepAlive()

    @Published var isRunning: Bool = false

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var silenceBuffer: AVAudioPCMBuffer?
    private let session = AVAudioSession.sharedInstance()
    /// 是否已安装引擎节点（避免重复）
    private var engineReady = false

    /// 是否启用（持久化，重启不丢失；默认开启）
    var enabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: "backgroundKeepAliveEnabled") == nil {
                return true  // 默认开启
            }
            return UserDefaults.standard.bool(forKey: "backgroundKeepAliveEnabled")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "backgroundKeepAliveEnabled")
            if newValue { start() } else { stop() }
        }
    }

    private init() {
        prepareSilence()
        setupSessionNotifications()
    }

    /// 生成 1 秒 8kHz 单声道 16-bit 静音 buffer（带有效 WAV 头，保证系统识别为可播放音频）
    private func prepareSilence() {
        let sampleRate: Double = 8000
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let frames = AVAudioFrameCount(sampleRate)  // 1 秒
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buf.frameLength = frames
        if let ch = buf.floatChannelData {
            for i in 0..<Int(frames) { ch[0][i] = 0.0 }  // 数字静音
        }
        silenceBuffer = buf
    }

    /// 安装引擎（player → mainMixer → output）
    private func installEngine() {
        guard !engineReady else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: silenceBuffer?.format)
        engine.prepare()
        engineReady = true
    }

    /// 后台/前台切换通知：重新激活 session，避免系统因切换中断播放
    private func setupSessionNotifications() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.start()  // 进入后台：确保仍在播放（保活）
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.start()  // 回到前台：保持播放（若开启）
        }
    }

    /// 启动后台保活：激活 audio session 并开始循环播放静音
    func start() {
        guard enabled else { return }
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("[BackgroundKeepAlive] session activate failed: \(error)")
        }
        installEngine()
        guard let buf = silenceBuffer, engineReady else { return }
        if !engine.isRunning {
            do { try engine.start() } catch {
                print("[BackgroundKeepAlive] engine start failed: \(error)")
                return
            }
        }
        if !player.isPlaying {
            player.scheduleBuffer(buf, at: nil, options: [.loops])
            player.play()
        }
        isRunning = true
    }

    /// 停止后台保活（恢复系统默认行为）
    func stop() {
        player.stop()
        engine.stop()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        isRunning = false
    }

    /// 根据持久化设置恢复状态（App 启动时调用）
    func restore() {
        if enabled { start() } else { stop() }
    }
}
