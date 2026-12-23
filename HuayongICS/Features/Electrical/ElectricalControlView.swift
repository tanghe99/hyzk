import SwiftUI

/// 电器控制页面（对应 /electricalEquipment/Dcontrol）
/// 核心功能：通过 UDP 发送设备库中的十六进制指令控制开关。
struct ElectricalControlView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared

    @State private var selectedDeviceIndex = 0
    @State private var deviceStates: [String: Bool] = [:]

    private var devices: [Device] {
        state.deviceLibrary.devices.values.flatMap { $0 }.sorted { $0.name < $1.name }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 设备选择
            Picker("设备", selection: $selectedDeviceIndex) {
                ForEach(devices.indices, id: \.self) { i in
                    Text(devices[i].name).tag(i)
                }
            }
            .pickerStyle(.menu)
            .padding()

            if devices.isEmpty {
                Spacer()
                EmptyStateView(text: "无设备", icon: "powerplug")
                Spacer()
            } else {
                devicePanel(devices[selectedDeviceIndex])
            }
        }
        .navTitle("electrical.title")
        .navigationTitle(locale.t("electrical.title"))
    }

    private func devicePanel(_ device: Device) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Text(device.name).font(.headline)
                    Spacer()
                    Text(device.act == .udp ? "网络UDP" : "串口485")
                        .font(.caption)
                        .padding(6)
                        .background(Capsule().fill(Color.blue.opacity(0.2)))
                        .foregroundStyle(.blue)
                }
                .padding(.horizontal)

                // 总开关
                if let main = device.mainswitch {
                    switchRow(main, isMain: true, device: device)
                }

                // 子开关
                if let modes = device.mode {
                    LazyVStack(spacing: 10) {
                        ForEach(modes) { sw in
                            switchRow(sw, isMain: false, device: device)
                        }
                    }
                }
            }
            .padding()
        }
    }

    private func switchRow(_ sw: ControlSwitch, isMain: Bool, device: Device) -> some View {
        let isOn = deviceStates[sw.name] ?? false
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(sw.name)
                    .font(isMain ? .headline : .body)
                Text("端口 \(sw.arg.port)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { deviceStates[sw.name] ?? false },
                set: { newVal in
                    deviceStates[sw.name] = newVal
                    sendSwitch(sw, state: newVal, device: device)
                }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(isMain ? .blue : .green)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.12)))
    }

    /// 发送 UDP 指令：开用开指令 hex，关用关指令 hex
    private func sendSwitch(_ sw: ControlSwitch, state isOn: Bool, device: Device) {
        guard let venue = state.currentVenue else {
            // 未连接时也支持本地指令发送（对应前端 toggleUDP 逻辑）
            sendToDevice(sw, isOn: isOn, device: device)
            return
        }
        sendToDevice(sw, isOn: isOn, device: device)
    }

    private func sendToDevice(_ sw: ControlSwitch, isOn: Bool, device: Device) {
        let hex = sw.arg.hex(forOn: isOn)
        let host = state.currentVenue?.ip ?? "192.168.1.100"
        let port = sw.arg.port
        if device.act == .udp {
            UDPService.shared.send(hex, to: host, port: port)
        } else {
            // 485 串口走 UDP 转发（Android 端 Serial 通过 tty 设备）
            UDPService.shared.send(hex, to: host, port: port)
        }
    }
}
