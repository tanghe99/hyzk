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

        tasks = [
            TaskItem(name: "任务 1", startTime: "00:00", playTime: 0,
                     duration: 9, programName: "节目 1", enabled: true)
        ]

        activeVenue = venues.first { $0.inUse }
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

    /// 自动探测所有场地主机是否在线。
    /// 原版通过 WebSocket 连接 `ws://ip:25663`，能握手 = 在线。
    /// 这里用 TCP 连接 25663 端口判断（最快且贴近 WS 握手，不依赖协议细节）。
    func probeVenues() {
        for i in venues.indices {
            let ip = venues[i].ip
            let id = venues[i].id
            // 已连接的主机直接判定在线，无需再探测
            if WSService.shared.connected, WSService.shared.currentHost == ip {
                venues[i].online = true
                continue
            }
            probe(ip: ip, id: id)
        }
    }

    /// 探测单个场地主机（TCP 连接 25663，超时 1.5s）。
    /// 结果回主线程写入 `venues[i].online`，供场地管理列表实时显示。
    private func probe(ip: String, id: UUID) {
        #if canImport(Network)
        guard !ip.isEmpty else { return }
        let host = NWEndpoint.Host(ip)
        let port = NWEndpoint.Port(rawValue: 25663) ?? 25663
        let conn = NWConnection(host: host, port: port, using: .tcp)
        let done = DispatchSemaphore(value: 0)
        var isUp = false
        conn.stateUpdateHandler = { state in
            switch state {
            case .ready:
                isUp = true
                conn.cancel()
                done.signal()
            case .failed, .cancelled:
                conn.cancel()
                done.signal()
            case .waiting:
                // 等待网络路径（IP 不可达时通常几秒内转 .failed）
                conn.cancel()
                done.signal()
            default:
                break
            }
        }
        conn.start(queue: DispatchQueue.global(qos: .utility))

        // 探测在后台队列等待结果，超时 1.5s；不阻塞主线程
        DispatchQueue.global(qos: .utility).async { [weak self] in
            _ = done.wait(timeout: .now() + 1.5)
            let up = isUp
            conn.cancel()
            DispatchQueue.main.async {
                guard let self,
                      let i = self.venues.firstIndex(where: { $0.id == id }) else { return }
                self.venues[i].online = up
            }
        }
        #endif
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
