import SwiftUI

/// 本地化管理（对应前端语言数据 / GlobalData.languageData）
/// 支持 简中 / 繁中 / 英文 三种语言。
final class LocaleManager: ObservableObject {
    static let shared = LocaleManager()
    @Published var languageIndex = 0  // 0=简中 1=繁中 2=英文
    private var initialized = false

    private let zhHant: [String: String] = [
        "app.name": "華用智控系統",
        "nav.console": "控臺",
        "nav.playback": "播放",
        "nav.mixer": "混音器",
        "nav.lights": "燈光",
        "nav.intelligence": "智能場景",
        "nav.electrical": "電器控制",
        "nav.music": "音樂",
        "nav.video": "視頻",
        "nav.central": "中控控制",
        "nav.scheduled": "定時任務",
        "nav.venue": "場地管理",
        "state.connected": "已連接",
        "state.connecting": "連接中",
        "state.error": "連接錯誤",
        "state.disconnected": "未連接",
        "console.title": "控臺連接頁面",
        "console.mode": "控 台 模 式",
        "console.host": "控臺主機",
        "console.password": "控台密碼",
        "console.connect": "連接控臺",
        "console.disconnect": "斷開連接",
        "console.auto": "下次自動連接",
        "scene.title": "新建和管理智能場景",
        "intelligence.title": "智能場景",
        "scene.create": "創建場景",
        "scene.rename": "場景重命名",
        "scene.delete": "刪除場景",
        "scene.save": "保存場景",
        "electrical.title": "新建和管理電器控制",
        "electrical.control": "電器控制",
        "mixer.title": "數字控台",
        "lights.title": "燈光控制",
        "music.title": "音樂播放",
        "video.title": "視頻播放",
        "picture.title": "圖片播放",
        "audio.title": "聲音播放",
        "playback.title": "播放控制",
        "transcribe.title": "轉寫播放",
        "scheduled.title": "定時任務",
        "venue.title": "場地管理",
        "venue.create": "新建場地",
        "venue.name": "場地名稱",
        "venue.code": "場地編碼",
        "venue.ip": "場地IP",
        "venue.shared": "與我共享的場地",
        "venue.mine": "我的場地",
        "venue.upload": "上傳場地",
        "common.confirm": "確定",
        "common.cancel": "取消",
        "common.delete": "刪除",
        "common.save": "保存",
        "common.edit": "編輯",
        "common.back": "返回",
        "common.search": "搜索",
        "common.empty": "暫無數據",
        "common.loading": "加載中...",
    ]

    private let en: [String: String] = [
        "app.name": "Huayong Smart Control",
        "nav.console": "Console",
        "nav.playback": "Playback",
        "nav.mixer": "Mixer",
        "nav.lights": "Lights",
        "nav.intelligence": "Scenes",
        "nav.electrical": "Electrical",
        "nav.music": "Music",
        "nav.video": "Video",
        "nav.central": "Central",
        "nav.scheduled": "Scheduled",
        "nav.venue": "Venue",
        "state.connected": "Connected",
        "state.connecting": "Connecting",
        "state.error": "Error",
        "state.disconnected": "Disconnected",
        "console.title": "Console Connect",
        "console.mode": "CONSOLE MODE",
        "console.host": "Console Host",
        "console.password": "Console Password",
        "console.connect": "Connect Console",
        "console.disconnect": "Disconnect",
        "console.auto": "Auto Connect Next Time",
        "scene.title": "Manage Smart Scenes",
        "intelligence.title": "Scenes",
        "scene.create": "Create Scene",
        "scene.rename": "Rename Scene",
        "scene.delete": "Delete Scene",
        "scene.save": "Save Scene",
        "electrical.title": "Manage Electrical Control",
        "electrical.control": "Electrical Control",
        "mixer.title": "Digital Console",
        "lights.title": "Light Control",
        "music.title": "Music Playback",
        "video.title": "Video Playback",
        "picture.title": "Picture Playback",
        "audio.title": "Audio Playback",
        "playback.title": "Playback Control",
        "transcribe.title": "Transcribe Playback",
        "scheduled.title": "Scheduled Tasks",
        "venue.title": "Venue Management",
        "venue.create": "New Venue",
        "venue.name": "Venue Name",
        "venue.code": "Venue Code",
        "venue.ip": "Venue IP",
        "venue.shared": "Shared Venues",
        "venue.mine": "My Venues",
        "venue.upload": "Upload Venue",
        "common.confirm": "OK",
        "common.cancel": "Cancel",
        "common.delete": "Delete",
        "common.save": "Save",
        "common.edit": "Edit",
        "common.back": "Back",
        "common.search": "Search",
        "common.empty": "No Data",
        "common.loading": "Loading...",
    ]

    func initIfNeeded() {
        if initialized { return }
        // 从系统语言推断
        if let lang = Locale.preferredLanguages.first {
            if lang.hasPrefix("zh") && lang.contains("Hant") {
                languageIndex = 1
            } else if lang.hasPrefix("en") {
                languageIndex = 2
            } else {
                languageIndex = 0
            }
        }
        initialized = true
    }

    func t(_ key: String) -> String {
        switch languageIndex {
        case 1: return zhHant[key] ?? key
        case 2: return en[key] ?? key
        default: return key
        }
    }

    func switchLanguage(_ idx: Int) {
        languageIndex = idx
        objectWillChange.send()
    }
}

/// 视图便捷扩展
extension View {
    func navTitle(_ key: String) -> some View {
        self.navigationTitle(LocaleManager.shared.t(key))
    }
}
