import Foundation

// MARK: - 设备库模型（对应 assets/dist/json/DeviceLibrary.json）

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
        if self == .udp {
            try c.encode("网络UDP")
        } else {
            try c.encode(2)
        }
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

    /// 开启用开指令，关闭用关指令
    func hex(forOn isOn: Bool) -> String { isOn ? openHex : closeHex }
}

/// 一个可控制的开关点（总开关 / 子开关）
struct ControlSwitch: Codable, Identifiable {
    var id = UUID()   // 本地标识，不参与 JSON 编解码
    var name: String
    var arg: ControlArg
    var state: Bool = false

    enum CodingKeys: String, CodingKey {
        case name, arg, state
    }
}

/// 一台设备（如「华用智能云电箱HCS-0830A(UDP)」）
struct Device: Codable, Identifiable {
    var id = UUID()   // 本地标识，不参与 JSON 编解码
    var name: String
    var type: String
    var act: ControlAct
    var mainswitch: ControlSwitch?
    var mode: [ControlSwitch]?

    enum CodingKeys: String, CodingKey {
        case name, type, act, mainswitch, mode
    }

    var allSwitches: [ControlSwitch] {
        var arr = [ControlSwitch]()
        if let m = mainswitch { arr.append(m) }
        if let modes = mode { arr.append(contentsOf: modes) }
        return arr
    }
}

/// 设备库根结构（JSON 顶层为动态分类键："其他" / "NextVersionNumber" / "version"）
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

// MARK: - 场地（对应「场地管理」页面）

struct Venue: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var name: String
    var code: String
    var ip: String
    var serial: String
    var isShared: Bool = false
    var autoConnect: Bool = false
    var controlCategory: String = "网络UDP"

    enum CodingKeys: String, CodingKey {
        case name, code, ip, serial, isShared, autoConnect, controlCategory
    }
}

// MARK: - 智能场景（对应 /intelligence）
// 注意：不能命名为 Scene，会与 SwiftUI.Scene 协议冲突（App.body 返回类型）

struct SmartScene: Codable, Identifiable {
    var id = UUID()
    var name: String
    var serial: String
    var createTime: Date
    var devices: [SceneDeviceState]

    enum CodingKeys: String, CodingKey {
        case name, serial, createTime, devices
    }
}

struct SceneDeviceState: Codable, Identifiable {
    var id = UUID()
    var deviceName: String
    var switchName: String
    var state: Bool

    enum CodingKeys: String, CodingKey {
        case deviceName, switchName, state
    }
}

// MARK: - 播放项（对应 /music /video /picture /audio）

struct PlayItem: Codable, Identifiable, Equatable, Hashable {
    enum Kind: String, Codable { case music, video, picture, audio }
    var id = UUID()
    var kind: Kind
    var name: String
    var path: String
    var cueIndex: Int = 0

    enum CodingKeys: String, CodingKey {
        case kind, name, path, cueIndex
    }
}

// MARK: - 定时任务（对应 /scheduledTasks）

struct ScheduledTask: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var startTime: Date
    var endTime: Date
    var enabled: Bool = true
    var items: [PlayItem]

    enum CodingKeys: String, CodingKey {
        case name, startTime, endTime, enabled, items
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

// MARK: - 网络返回（对应 https://www.hyzn2017.host）

struct APIResult<T: Codable>: Codable {
    var code: Int
    var message: String
    var data: T?
}
