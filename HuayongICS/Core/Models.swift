import Foundation

// MARK: - 资源类型（对应左侧列表与底部功能）

enum ResourceKind: String, Codable, CaseIterable, Identifiable {
    case scene      = "场景"
    case device     = "电箱"
    case light      = "灯光"
    case lightShow  = "灯光秀"
    case music      = "音乐"
    case video      = "视频"

    var id: String { rawValue }

    /// 行内字段前缀，如「场景IP」「灯光IP」
    var ipPrefix: String { rawValue + "IP" }

    /// 默认端口（原版统一 8889）
    var defaultPort: Int { 8889 }
}

// MARK: - 一个可控资源（场景 / 电箱 / 灯光 / 灯光秀 / 音乐 / 视频）

struct ResourceItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: ResourceKind
    var name: String              // 婚庆1 / 电箱 1 / 灯 2 / 灯光秀 1
    var ip: String                // 192.168.1.88
    var port: Int = 8889          // 端口
    var serial: String = ""       // 设备编号
    var online: Bool = true       // 主机状态：在线 / 离线

    // 场景专用
    var orderIndex: Int = 1       // 场景序号
    var playTime: Double = 0      // 场景播放（秒）
    var duration: Double = 9      // 场景时长（秒）

    var statusText: String { online ? "在线" : "离线" }
}

// MARK: - 场地（对应「场地管理」）

struct VenueInfo: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String              // Patio露台
    var ip: String                // 192.168.1.88
    var inUse: Bool = false       // 正在使用 / 未使用
    var online: Bool = false      // 主机状态：在线 / 离线
}

// MARK: - 节目时间轴动作（轨道上的方块）

struct TimelineAction: Codable, Identifiable, Equatable {
    var id = UUID()
    var track: ResourceKind       // 音乐 / 灯光秀 / 视频
    var targetName: String        // 灯光秀 1 / 音乐 00 / 视频 1
    var startTime: Double         // 起始秒，如 10.0
    var duration: Double = 22     // 持续秒
}

// MARK: - 节目（节目管理）

struct Program: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String              // 节目 1
    var duration: Double = 120    // 节目总时长
    var scenes: [String] = []     // 关联场景名（场次 1/2/3）
    var actions: [TimelineAction] = []

    /// 场次标签
    var sceneLabel: String {
        scenes.isEmpty ? "—" : scenes.joined(separator: "/")
    }
}

// MARK: - 定时任务（定时任务页）

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String              // 任务 1
    var startTime: String = "00:00"   // 开始时间（HH:mm）
    /// 结束时间（HH:mm）。为空时用 startTime + duration（分钟）推算。
    var endTime: String = ""
    var playTime: Double = 0          // 播放
    /// 时长（**分钟**）。v3 起单位由秒改为分钟；endTime 非空时以 endTime 为准。
    var duration: Double = 10
    var programName: String = ""      // 绑定的节目
    /// 要定时播放的灯光控制程序块编号（控台 cues 的 no，非推子号）。
    /// 为空则回退到 programName（节目）。到点后逐个 play(no:)，到结束时间 stop(no:)。
    var cueNos: [Int] = []
    var enabled: Bool = true

    /// 已到点且正在播放（用于调度器去重，不持久化）
    var _triggered: Bool = false
    /// 已触发本轮是否已停止
    var _stopped: Bool = false

    /// 是否绑定了灯光程序块
    var hasCueTargets: Bool { !cueNos.isEmpty }

    /// 开始时间换算为「当天 00:00 起的分钟数」（解析失败返回 0）
    static func minutesOfDay(_ hhmm: String) -> Int {
        let parts = hhmm.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return 0 }
        return h * 60 + m
    }

    /// 结束时间（HH:mm）。endTime 为空则按 startTime + duration（分钟）推算。
    var endHHmm: String {
        let trimmed = endTime.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        let total = Self.minutesOfDay(startTime) + max(0, Int(duration.rounded()))
        let wrapped = ((total % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", wrapped / 60, wrapped % 60)
    }

    /// 实际时长（分钟）：endTime 非空按「结束 - 开始」算（跨零点自动 +24h），否则用 duration。
    var durationMinutes: Int {
        let trimmed = endTime.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            let s = Self.minutesOfDay(startTime)
            var e = Self.minutesOfDay(trimmed)
            if e <= s { e += 1440 }
            return max(0, e - s)
        }
        return max(0, Int(duration.rounded()))
    }

    /// 结束时刻（当天 00:00 起的分钟数，可能 >1440 表示跨零点）
    var endMinutesOfDay: Int {
        let s = Self.minutesOfDay(startTime)
        return s + durationMinutes
    }

    /// 时间范围文案：08:00~09:30（30 分钟）
    var timeRangeText: String {
        "\(startTime)~\(endHHmm)"
    }

    /// 排除运行时标记字段（_triggered/_stopped 不参与持久化）
    enum CodingKeys: String, CodingKey {
        case id, name, startTime, endTime, playTime, duration, programName, cueNos, enabled
    }

    /// 兼容旧数据：缺失 cueNos / endTime 时给默认值（而非解码失败）
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        startTime = try c.decodeIfPresent(String.self, forKey: .startTime) ?? "00:00"
        endTime = try c.decodeIfPresent(String.self, forKey: .endTime) ?? ""
        playTime = try c.decodeIfPresent(Double.self, forKey: .playTime) ?? 0
        duration = try c.decodeIfPresent(Double.self, forKey: .duration) ?? 10
        programName = try c.decodeIfPresent(String.self, forKey: .programName) ?? ""
        cueNos = try c.decodeIfPresent([Int].self, forKey: .cueNos) ?? []
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
    }

    init(id: UUID = UUID(), name: String, startTime: String = "00:00",
         endTime: String = "", playTime: Double = 0, duration: Double = 10,
         programName: String = "", cueNos: [Int] = [], enabled: Bool = true) {
        self.id = id
        self.name = name
        self.startTime = startTime
        self.endTime = endTime
        self.playTime = playTime
        self.duration = duration
        self.programName = programName
        self.cueNos = cueNos
        self.enabled = enabled
    }
}

// MARK: - 设置项（设置页）

struct SettingsState: Codable, Equatable {
    var debugMode: Bool = true        // 调试模式
    var refreshMode: Bool = false     // 刷新模式
    var firmwareVersion: String = "1.0.0"
}

// MARK: - 侧栏菜单（点「全部」后显示的 12 项）

struct SideMenuItem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let action: MenuAction
}

/// logo 下拉菜单 14 项（对照原版 ddd8bb47.js 的 la 数组 0001-0013 + 0218/0251/0252/0253）。
/// 顺序与原版一致：
///   0001 切换SPU / 0002 刷新 / 0003 演出另存 / 0004 修改工程名 / 0005 场地管理
///   0006 调试模式 / 0007 退出调试 / 0008 高级设置 / 0009 检查更新 / 0010 重启智控
///   0011 关闭智控 / 0218 智控列表 / 0251 切换演出 / 0252 软件更新 / 0253 固件更新
enum MenuAction: Equatable, CaseIterable {
    case switchSPU, refresh, saveAs, renameProject, venue, debugMode, exitDebug, advanced
    case checkUpdate, reboot, shutdown, consoleList, switchShow, appUpdate, fwUpdate

    var title: String {
        switch self {
        case .switchSPU:      return "切换SPU"
        case .refresh:        return "刷新"
        case .saveAs:         return "演出另存"
        case .renameProject:  return "修改工程名"
        case .venue:          return "场地管理"
        case .debugMode:      return "调试模式"
        case .exitDebug:      return "退出调试"
        case .advanced:       return "高级设置"
        case .checkUpdate:    return "检查更新"
        case .reboot:         return "重启智控"
        case .shutdown:       return "关闭智控"
        case .consoleList:    return "智控列表"
        case .switchShow:     return "切换演出"
        case .appUpdate:      return "软件更新"
        case .fwUpdate:       return "固件更新"
        }
    }

    /// 是否属于「打开独立弹窗」的操作（与「直接执行」区分）
    var opensDialog: Bool {
        switch self {
        case .saveAs, .renameProject, .debugMode, .exitDebug, .advanced,
             .checkUpdate, .reboot, .shutdown, .consoleList, .switchShow, .appUpdate, .fwUpdate:
            return true
        default:
            return false
        }
    }

    static var allItems: [SideMenuItem] {
        MenuAction.allCases.map { SideMenuItem(title: $0.title, action: $0) }
    }
}

// MARK: - 手动追光（对应原版 followspot 组件）

/// 单条追光配置（原版 followSpot 的 data 数组元素）
/// 字段对照原版：name / startingpoint / endpoint / SliderValue / rise / end / id
struct FollowSpotItem: Codable, Identifiable, Equatable {
    var id: Int
    var name: String
    /// 起点场景编号
    var startingpoint: String
    /// 终点场景编号
    var endpoint: String
    /// 滑块值 0..100（原版 SliderValue）
    var sliderValue: Int
    /// 起点是否开启（rise=true → 起点灯亮 val:255）
    var rise: Bool
    /// 终点是否开启（end=true → 终点灯亮 val:255）
    var end: Bool

    init(id: Int = 0, name: String = "", startingpoint: String = "",
         endpoint: String = "", sliderValue: Int = 0, rise: Bool = false, end: Bool = false) {
        self.id = id
        self.name = name
        self.startingpoint = startingpoint
        self.endpoint = endpoint
        self.sliderValue = sliderValue
        self.rise = rise
        self.end = end
    }

    /// 对照原版字段名（SliderValue 大写 S）
    enum CodingKeys: String, CodingKey {
        case id, name, startingpoint, endpoint
        case sliderValue = "SliderValue"
        case rise, end
    }
}

/// 追光集合（原版 webdata/followSpot 的完整 data：{RecordID, data:[...]}）
struct FollowSpotData: Codable, Equatable {
    var recordID: Int
    var data: [FollowSpotItem]

    init(recordID: Int = 0, data: [FollowSpotItem] = []) {
        self.recordID = recordID
        self.data = data
    }
}

// MARK: - 智控模式（顶栏下拉）
enum ControlMode: String, CaseIterable, Identifiable {
    case smart   = "智控模式"
    case console = "控台模式"

    var id: String { rawValue }
}

// MARK: - 设备库（对应 assets/dist/json/DeviceLibrary.json，77 种设备）

/// 控制方式：`act` 字段。"网络UDP" -> UDP，2 -> 串口 485
enum ControlAct: Codable, Equatable {
    case udp
    case serial

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) {
            self = s.contains("UDP") ? .udp : .serial
        } else {
            let n = try c.decode(Int.self)
            self = (n == 2) ? .serial : .udp
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        if self == .udp { try c.encode("网络UDP") } else { try c.encode(2) }
    }
}

/// 单个开关点位：`arg = [开指令hex, 关指令hex, 端口/波特率]`
struct ControlArg: Codable {
    var openHex: String
    var closeHex: String
    var port: Int

    init(open: String, close: String, port: Int) {
        self.openHex = open; self.closeHex = close; self.port = port
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let items = try c.decode([AnyCodable].self)
        guard items.count >= 3 else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "arg 长度不足")
        }
        openHex  = items[0].stringValue ?? ""
        closeHex = items[1].stringValue ?? ""
        port     = items[2].intValue ?? 23902
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode([AnyCodable(openHex), AnyCodable(closeHex), AnyCodable(port)])
    }

    func hex(forOn isOn: Bool) -> String { isOn ? openHex : closeHex }
}

/// 一个可控制的开关点（总开关 / 子开关）
struct ControlSwitch: Codable, Identifiable {
    var id = UUID()
    var name: String
    var arg: ControlArg
    var state: Bool = false

    enum CodingKeys: String, CodingKey { case name, arg, state }
}

/// 一台设备
struct Device: Codable, Identifiable {
    var id = UUID()
    var name: String
    var type: String
    var act: ControlAct
    var mainswitch: ControlSwitch?
    var mode: [ControlSwitch]?

    enum CodingKeys: String, CodingKey { case name, type, act, mainswitch, mode }

    var allSwitches: [ControlSwitch] {
        var arr = [ControlSwitch]()
        if let m = mainswitch { arr.append(m) }
        if let modes = mode { arr.append(contentsOf: modes) }
        return arr
    }
}

/// 设备库根结构（JSON 顶层为动态分类键）
struct DeviceLibrary: Codable {
    var devices: [String: [Device]] = [:]
    var version: String = ""
    var nextVersionNumber: Int = 0

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicKey.self)
        for key in container.allKeys {
            switch key.stringValue {
            case "version":
                version = (try? container.decode(String.self, forKey: key)) ?? ""
            case "NextVersionNumber":
                nextVersionNumber = (try? container.decode(Int.self, forKey: key)) ?? 0
            default:
                if let arr = try? container.decode([Device].self, forKey: key) {
                    devices[key.stringValue] = arr
                }
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (cat, list) in devices {
            try container.encode(list, forKey: DynamicKey(stringValue: cat)!)
        }
        try container.encode(version, forKey: DynamicKey(stringValue: "version")!)
        try container.encode(nextVersionNumber, forKey: DynamicKey(stringValue: "NextVersionNumber")!)
    }

    struct DynamicKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }
}

// MARK: - 通用可编码值

struct AnyCodable: Codable {
    let value: Any

    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { value = "" }
        else if let v = try? c.decode(String.self) { value = v }
        else if let v = try? c.decode(Double.self) { value = v }
        else if let v = try? c.decode(Bool.self) { value = v }
        else { value = "" }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case let s as String: try c.encode(s)
        case let i as Int: try c.encode(i)
        case let d as Double: try c.encode(d)
        case let b as Bool: try c.encode(b)
        default: try c.encode("")
        }
    }

    var stringValue: String? { value as? String }
    var intValue: Int? {
        if let i = value as? Int { return i }
        if let d = value as? Double { return Int(d) }
        return nil
    }
}
