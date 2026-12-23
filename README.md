# 华用智控系统 · iOS 1:1 复刻

基于 `华用智控.apk` (v1.0.3, `com.example.huayongics`) 完整逆向分析后，用 SwiftUI 复刻的 iOS 应用。

## 功能框架（1:1 对应原始 APK）

原始 APK 是 WebView 混合架构（Vue3 + Element Plus + 原生 ICSAPP/MIDI 桥接），本工程用原生 SwiftUI 实现全部对应功能：

| 模块 | 对应原始路由 | 实现 |
|------|-------------|------|
| 控台连接 | `/Console` `/ConnectConsole` `/connectPage` `/LockMachine` | 主机 IP/密码连接、自动连接、锁机解锁、连接状态 |
| 智能场景 | `/intelligence` `/intelligence/scene` `/intelligence/create` | 场景列表、创建、重命名、删除、点位状态 |
| 电器控制 | `/electricalEquipment/Dcontrol` | 77 种设备库、总开关/子开关、UDP 十六进制指令发送 |
| 中控控制 | `/centralControl/contral` | 总开关 + 8 路控制按钮、指令日志 |
| 数字控台 | `/mixer/MainInterface` | 32 通道推子、静音、USB 模式、主控 |
| 灯光控制 | `/lights/taken` | 灯具预设、开关、亮度 |
| 音乐/视频/图片/音频 | `/music` `/video` `/picture` `/audio` | 播放列表管理与播放控制 |
| 播放控制 | `/playback/Hcontrol` | 播放/暂停/队列 |
| 转写播放 | `/transcribePlay/transcribe` | 转写界面 |
| 定时任务 | `/scheduledTasks/taken` | 定时任务创建、启停、删除 |
| 场地管理 | 场地管理页 | 我的场地/共享场地/新建/上传 |

### 原生桥接对应
- `window.ICSAPP.toggleUDP` → `UDPService`（UDP 指令发送）
- `window.ICSAPP.getUserData/setUserData` → `UserDataStore`
- `window.MIDI.connect/disconnect/info/getCues/saveCue/delCue/playCue/playUSB/playPush/pushMute` → `MIDIBridge`

### 设备库
完整内置原始 `DeviceLibrary.json`（77 种设备，包含 UDP 端口 23902 / RS485 波特率 9600 的十六进制指令）。

## 使用 GitHub 编译 IPA

1. 将本目录推送到 GitHub 仓库
2. 触发 `.github/workflows/build-ipa.yml`（push 到 main/master 或手动 Run workflow）
3. 等待 macOS runner 完成 xcodebuild 构建
4. 在 Actions 运行页面的 **Artifacts** 下载 `HuayongICS-ipa`

> 生成的 IPA 为**无签名版本**，可使用 AltStore、Sideloadly 或个人开发者证书重签后安装。

## 本地编译
```bash
xcodebuild build -project HuayongICS.xcodeproj -scheme HuayongICS \
  -configuration Release -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO
```
