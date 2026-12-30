import Foundation
import Combine
#if canImport(Network)
import Network
#endif

/// 应用全局状态（对应 window.ICSAPP.getUserData / setUserData 持久化）
final class AppState: ObservableObject {
    static let shared = AppState()

    // MARK: 资源数据（左列表 + 行卡片，对照原版 6 类）

    @Published var scenes:      [ResourceItem] = []
    @Published var devices:     [ResourceItem] = []
    @Published var lights:      [ResourceItem] = []
    @Published var lightShows:  [ResourceItem] = []
    @Published var musics:      [ResourceItem] = []
    @Published var videos:      [ResourceItem] = []

    // MARK: 节目 / 定时 / 场地 / 设置

    @Published var programs: [Program] = []
    @Published var tasks:    [TaskItem] = []
    @Published var venues:   [VenueInfo] = []
    @Published var settings: SettingsState = SettingsState()

    /// 节目时间轴页当前节目
    @Published var currentProgramName: String = "节目 1"

    // MARK: 设备库（77 种，电器控制页发十六进制指令）

    @Published var deviceLibrary: DeviceLibrary = DeviceLibrary()

    /// 当前场地
    @Published var activeVenue: VenueInfo?

    private let store = UserDataStore()

    init() {
        loadDefaults()
        deviceLibrary = DeviceLibraryLoader.load()
        startTaskScheduler()
    }

    // MARK: 默认数据（取自原版截图）

    private func loadDefaults() {
        scenes = [
            ResourceItem(kind: .scene, name: "婚庆1", ip: "192.168.1.88",
                         orderIndex: 1, playTime: 0, duration: 9),
            ResourceItem(kind: .scene, name: "婚庆2", ip: "192.168.1.88",
                         orderIndex: 2, playTime: 0, duration: 9),
        ]
        devices = [
            ResourceItem(kind: .device, name: "电箱 1", ip: "192.168.1.88", online: false),
        ]
        lights = [
            ResourceItem(kind: .light, name: "灯 1", ip: "192.168.1.88", online: false),
            ResourceItem(kind: .light, name: "灯 2", ip: "192.168.1.88", online: false),
        ]
        lightShows = [
            ResourceItem(kind: .lightShow, name: "灯光秀 1", ip: "192.168.1.88", online: false),
            ResourceItem(kind: .lightShow, name: "灯光秀 2", ip: "192.168.1.88", online: false),
            ResourceItem(kind: .lightShow, name: "灯光秀 3", ip: "192.168.1.88", online: false),
        ]
        musics = [
            ResourceItem(kind: .music, name: "音乐 00", ip: "192.168.1.88", online: false),
        ]
        videos = [
            ResourceItem(kind: .video, name: "视频 1", ip: "192.168.1.88", online: false),
            ResourceItem(kind: .video, name: "视频 2", ip: "192.168.1.88", online: false),
            ResourceItem(kind: .video, name: "视频 3", ip: "192.168.1.88", online: false),
        ]

        // 场地：优先取持久化数据（用户增删改后重启不恢复默认），否则用默认
        if let saved = store.get("venues", as: [VenueInfo].self), !saved.isEmpty {
            // 在线状态是运行时状态，重启后一律先置离线，等 probeVenues 重新识别
            venues = saved.map { v in var c = v; c.online = false; return c }
        } else {
            venues = [
                VenueInfo(name: "Patio露台", ip: "192.168.1.88", inUse: true, online: false),
                VenueInfo(name: "未知", ip: "192.168.11.88", inUse: false, online: false),
            ]
        }

        // 节目：优先取持久化数据，否则用默认
        if let saved = store.get("programs", as: [Program].self), !saved.isEmpty {
            programs = saved
            currentProgramName = programs.first?.name ?? "节目 1"
        } else {
            programs = [
                Program(
                    name: "节目 1",
                    duration: 120,
                    scenes: ["节目1", "节目2", "节目3"],
                    actions: [
                        TimelineAction(track: .music,     targetName: "音乐 00",  startTime: 0,  duration: 30),
                        TimelineAction(track: .lightShow, targetName: "灯光秀 1", startTime: 10, duration: 22),
                        TimelineAction(track: .video,     targetName: "视频 1",   startTime: 10, duration: 22),
                    ]
                )
            ]
            currentProgramName = "节目 1"
        }

        // 任务：优先取持久化数据（用户增删改后重启不丢），否则用默认
        if let savedTasks = store.get("tasks", as: [TaskItem].self), !savedTasks.isEmpty {
            tasks = savedTasks
        } else {
            tasks = [
                TaskItem(name: "任务 1", startTime: "00:00", playTime: 0,
                         duration: 9, programName: "节目 1", enabled: true)
            ]
        }

        activeVenue = venues.first { $0.inUse }
    }

    // MARK: 定时任务

    /// 持久化定时任务列表（增删改后调用，重启不丢失）
    func saveTasks() {
        store.set(tasks, forKey: "tasks")
    }

    // MARK: 场地管理

    /// 持久化场地列表（增删改后调用，重启不丢失）
    func saveVenues() {
        store.set(venues, forKey: "venues")
    }

    /// 持久化节目列表（改名/另存后调用，重启不丢失）
    func savePrograms() {
        store.set(programs, forKey: "programs")
    }

    /// 新建场地
    func addVenue() {
        let idx = venues.count + 1
        venues.append(VenueInfo(name: "场地 \(idx)", ip: "192.168.1.88"))
        saveVenues()
    }

    /// 删除场地。若删的是当前使用中的场地，自动把 activeVenue 让给下一个。
    func deleteVenue(_ v: VenueInfo) {
        venues.removeAll { $0.id == v.id }

        if activeVenue?.id == v.id {
            if let next = venues.first(where: { $0.inUse }) ?? venues.first {
                activeVenue = next
            } else {
                activeVenue = nil
            }
        }
        saveVenues()
    }

    /// 保存场地设置
    func updateVenue(_ v: VenueInfo) {
        if let i = venues.firstIndex(where: { $0.id == v.id }) {
            venues[i] = v
        }
        if v.inUse { activeVenue = v }
        saveVenues()
    }

    // MARK: 主机在线自动识别（原版：WebSocket onopen 时 networkstatus=true）

    /// 是否正在进行一轮探测（避免定时器叠加造成请求风暴）
    private var probing = false

    /// 自动探测所有场地主机是否在线。
    ///
    /// 原版判定方式：能打开 `ws://ip:25663`（onopen）即为在线。
    /// 这里同样用 **WebSocket 握手探测**（`WSService.probeHost`），
    /// 而不是只看 `connected` 标志——WS 是「僵尸连接」（TCP 已断但 URLSession 还没报错）
    /// 时 `connected` 仍为 true，会导致「没连接却显示在线」。
    func probeVenues() {
        guard !probing else { return }
        probing = true

        let ws = WSService.shared
        let targets = venues.map { ($0.id, $0.ip) }
        guard !targets.isEmpty else { probing = false; return }

        let group = DispatchGroup()
        var result: [UUID: Bool] = [:]
        let lock = NSLock()

        func record(_ id: UUID, _ ok: Bool) {
            lock.lock(); result[id] = ok; lock.unlock()
            group.leave()
        }

        for (id, ip) in targets {
            guard !ip.isEmpty else { continue }
            group.enter()
            // 当前已连接的那台：用协议级 ping（能识别僵尸连接）；
            // 其余：新建临时 WS 握手探测
            if ws.connected && ws.currentHost == ip {
                ws.isCurrentConnectionAlive { ok in record(id, ok) }
            } else {
                ws.probeHost(ip) { ok in record(id, ok) }
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            for i in self.venues.indices {
                if let ok = result[self.venues[i].id] {
                    self.venues[i].online = ok
                } else if self.venues[i].ip.isEmpty {
                    self.venues[i].online = false
                }
            }
            self.probing = false
        }

        // 兜底：万一某个探测的回调没回来，别让 probing 永久为 true（否则状态再也不刷新）
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
            self?.probing = false
        }
    }

    // MARK: 按类型取/存列表

    func items(for kind: ResourceKind) -> [ResourceItem] {
        switch kind {
        case .scene:     return scenes
        case .device:    return devices
        case .light:     return lights
        case .lightShow: return lightShows
        case .music:     return musics
        case .video:     return videos
        }
    }

    func setItems(_ list: [ResourceItem], for kind: ResourceKind) {
        switch kind {
        case .scene:     scenes = list
        case .device:    devices = list
        case .light:     lights = list
        case .lightShow: lightShows = list
        case .music:     musics = list
        case .video:     videos = list
        }
    }

    /// 新增一项（命名规则对照原版）
    func addItem(kind: ResourceKind) {
        var list = items(for: kind)
        let idx = list.count + 1
        let name: String
        switch kind {
        case .scene:     name = "婚庆\(idx)"
        case .device:    name = "电箱 \(idx)"
        case .light:     name = "灯 \(idx)"
        case .lightShow: name = "灯光秀 \(idx)"
        case .music:     name = "音乐 \(String(format: "%02d", idx))"
        case .video:     name = "视频 \(idx)"
        }
        list.append(ResourceItem(kind: kind, name: name, ip: "192.168.1.88",
                                 online: false, orderIndex: idx))
        setItems(list, for: kind)
    }

    func removeItem(kind: ResourceKind, name: String) {
        var list = items(for: kind)
        list.removeAll { $0.name == name }
        setItems(list, for: kind)
    }

    // MARK: 局域网下发（回放控制台编好的场景程序）

    /// 「发送智控」/「发送控台」
    @discardableResult
    func send(item: ResourceItem, toConsole: Bool) -> Bool {
        let host = item.ip.isEmpty ? (activeVenue?.ip ?? "192.168.1.88") : item.ip
        let cmd = toConsole
            ? "console \(item.kind.rawValue) \(item.name)"
            : "smart \(item.kind.rawValue) \(item.name)"
        return UDPService.shared.send(cmd, to: host, port: item.port)
    }

    /// 电器控制：向设备库发十六进制指令
    @discardableResult
    func sendSwitch(_ sw: ControlSwitch, on: Bool, host: String) -> Bool {
        UDPService.shared.sendHex(sw.arg.hex(forOn: on), to: host, port: sw.arg.port)
    }

    /// 节目时间轴「开始播放」：按起始时间下发全部动作
    func playProgram(_ program: Program) {
        let host = activeVenue?.ip ?? "192.168.1.88"
        for act in program.actions.sorted(by: { $0.startTime < $1.startTime }) {
            let cmd = "play \(act.track.rawValue) \(act.targetName) \(Int(act.startTime))"
            UDPService.shared.send(cmd, to: host, port: 8889)
        }
    }

    // MARK: - 定时任务调度（到点播放灯光程序块，到结束时间自动停止）

    /// 每秒检查一次任务是否在播放窗口内。任务在 `startTime`（HH:mm）进入，
    /// 通过 WSService 播放绑定的灯光程序块（cueNos）；到「开始 + 时长（分钟）」自动停止。
    /// 结束时间 = startTime + duration（分钟），跨零点自动 +24h。
    private var taskSchedulerTimer: Timer?
    private var taskLastMinute = -1

    private func startTaskScheduler() {
        taskSchedulerTimer?.invalidate()
        taskSchedulerTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.tickTaskScheduler() }
        }
        // 让 Timer 在 App 后台也继续跑（定时任务需在锁屏/切后台时仍触发）
        taskSchedulerTimer?.tolerance = 0.5
    }

    /// 当前分钟数（当天 00:00 起）
    private func nowMinutes(_ date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    /// 任务是否处于播放窗口：开始分钟 ≤ 当前分钟 < 结束分钟（跨零点自动 +24h）
    private func inPlayWindow(_ task: TaskItem, nowMin: Int) -> Bool {
        guard task.enabled, !task.startTime.isEmpty else { return false }
        let s = TaskItem.minutesOfDay(task.startTime)
        let e = task.endMinutesOfDay
        if e <= s { return nowMin >= s || nowMin < e }  // 跨零点（如 22:00~02:00）
        return nowMin >= s && nowMin < e
    }

    private func tickTaskScheduler() {
        let now = Date()
        let nowMin = nowMinutes(now)
        // 同一分钟只处理一次（避免 Timer 抖动重复触发）
        if nowMin == taskLastMinute { return }
        taskLastMinute = nowMin

        for i in tasks.indices {
            let t = tasks[i]
            guard t.enabled, t.hasCueTargets else {
                // 未绑定程序块的任务不参与调度
                continue
            }
            let playing = inPlayWindow(t, nowMin: nowMin)
            if playing && !t._triggered {
                // 进入窗口：播放绑定程序块
                for no in t.cueNos {
                    WSService.shared.play(no: no)
                }
                tasks[i]._triggered = true
                tasks[i]._stopped = false
            } else if !playing && t._triggered && !t._stopped {
                // 离开窗口：停止
                for no in t.cueNos {
                    WSService.shared.stop(no: no)
                }
                tasks[i]._stopped = true
                tasks[i]._triggered = false
                // 单次任务（非每日）：本轮结束后自动禁用，避免次日重复触发
                if !t.repeatDaily {
                    tasks[i].enabled = false
                    saveTasks()
                }
            }
        }
    }
}

/// UserDefaults 封装（对应 Android SharedPreferences）
final class UserDataStore {
    private let defaults = UserDefaults.standard

    func set<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    func get<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    func setString(_ value: String?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func getString(_ key: String) -> String? {
        defaults.string(forKey: key)
    }
}
