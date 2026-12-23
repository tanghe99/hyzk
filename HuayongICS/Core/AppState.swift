import Foundation
import Combine

/// 应用全局状态（对应前端 Vuex store + window.ICSAPP.setUserData/getUserData 持久化）
final class AppState: ObservableObject {
    static let shared = AppState()

    // 连接状态
    @Published var isConnected = false
    @Published var connectionState: ConnectionState = .disconnected
    @Published var currentVenue: Venue?

    // 场地列表（对应「场地管理」）
    @Published var venues: [Venue] = []
    @Published var myVenues: [Venue] = []
    @Published var sharedVenues: [Venue] = []

    // 智能场景
    @Published var scenes: [SmartScene] = []

    // 播放列表
    @Published var playlists: [PlayItem] = []

    // 定时任务
    @Published var scheduledTasks: [ScheduledTask] = []

    // 设备库（77 种设备）
    @Published var deviceLibrary: DeviceLibrary = DeviceLibrary()

    // 语言
    @Published var languageIndex = 0   // 0=简中 1=繁中 2=英文

    enum ConnectionState: String {
        case connecting, connected, disconnected, error
    }

    private let store = UserDataStore()

    init() {
        load()
    }

    // MARK: - 持久化（对应 window.ICSAPP.getUserData / setUserData）

    func saveVenues() {
        store.set(venues, forKey: "venues")
        store.set(myVenues, forKey: "myVenues")
        store.set(sharedVenues, forKey: "sharedVenues")
    }

    func saveScenes() { store.set(scenes, forKey: "scenes") }
    func savePlaylists() { store.set(playlists, forKey: "playlists") }
    func saveTasks() { store.set(scheduledTasks, forKey: "scheduledTasks") }

    private func load() {
        venues = store.get("venues", as: [Venue].self) ?? []
        myVenues = store.get("myVenues", as: [Venue].self) ?? []
        sharedVenues = store.get("sharedVenues", as: [Venue].self) ?? []
        scenes = store.get("scenes", as: [SmartScene].self) ?? []
        playlists = store.get("playlists", as: [PlayItem].self) ?? []
        scheduledTasks = store.get("scheduledTasks", as: [ScheduledTask].self) ?? []
        deviceLibrary = DeviceLibraryLoader.load()
    }

    // MARK: - 连接管理

    func connect(to venue: Venue) {
        connectionState = .connecting
        isConnected = false
        currentVenue = venue
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            // 对应 window.MIDI.connect(IP, password)
            if MIDIBridge.shared.connect(ip: venue.ip, password: venue.code) {
                self.connectionState = .connected
                self.isConnected = true
            } else {
                self.connectionState = .error
            }
        }
    }

    func disconnect() {
        MIDIBridge.shared.disconnect()
        connectionState = .disconnected
        isConnected = false
        currentVenue = nil
    }
}

/// 简单 UserDefaults 封装（对应 Android SharedPreferences 的 getUserData/setUserData）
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
