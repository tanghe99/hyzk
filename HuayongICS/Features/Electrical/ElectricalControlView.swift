import SwiftUI

/// 电器控制（底部 tab 2）：设备库 → 总开关 + 子开关，UDP 发十六进制指令
struct ElectricalControlView: View {
    @EnvironmentObject var state: AppState
    @State private var selectedDeviceIndex = 0
    @State private var deviceStates: [String: Bool] = [:]

    private var devices: [Device] {
        state.deviceLibrary.devices.values.flatMap { $0 }.sorted { $0.name < $1.name }
    }

    var body: some View {
        ContentPanel(title: "电器控制") {
            AnyView(
                Menu {
                    ForEach(devices.indices, id: \.self) { i in
                        Button(devices[i].name) { selectedDeviceIndex = i }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(currentName)
                            .font(.system(size: 13))
                            .lineLimit(1)
                        Image(systemName: "arrowtriangle.down.fill").font(.system(size: 9))
                    }
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                }
            )
        } content: {
            if devices.isEmpty || selectedDeviceIndex >= devices.count {
                EmptyPanel(text: "无可用设备")
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        let d = devices[selectedDeviceIndex]
                        HStack(spacing: 8) {
                            Image(systemName: d.act == .udp ? "wifi" : "cable.connector")
                                .foregroundStyle(Theme.accent)
                            Text(d.name).font(.system(size: 14)).foregroundStyle(Theme.text)
                            Spacer()
                            Text(d.act == .udp ? "网络UDP" : "串口485")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(Theme.accent.opacity(0.15)))
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 12)

                        if let main = d.mainswitch {
                            switchRow(main, isMain: true, device: d)
                        }
                        if let modes = d.mode, !modes.isEmpty {
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 120), spacing: 10)],
                                spacing: 10
                            ) {
                                ForEach(modes) { sw in
                                    switchTile(sw, device: d)
                                }
                            }
                            .padding(.horizontal, 14)
                        }
                    }
                    .padding(.bottom, 14)
                }
            }
        }
    }

    private var currentName: String {
        guard selectedDeviceIndex < devices.count else { return "选择设备" }
        return devices[selectedDeviceIndex].name
    }

    private func switchRow(_ sw: ControlSwitch, isMain: Bool, device: Device) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(sw.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
                Text("端口 \(sw.arg.port)").font(.system(size: 11)).foregroundStyle(Theme.textDim)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { deviceStates[sw.name] ?? false },
                set: { v in
                    deviceStates[sw.name] = v
                    send(sw, on: v, device: device)
                }
            ))
            .labelsHidden()
            .tint(Theme.accent)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        .padding(.horizontal, 14)
    }

    private func switchTile(_ sw: ControlSwitch, device: Device) -> some View {
        let on = deviceStates[sw.name] ?? false
        return Button {
            deviceStates[sw.name] = !on
            send(sw, on: !on, device: device)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: on ? "power.circle.fill" : "power.circle")
                    .font(.system(size: 26))
                    .foregroundStyle(on ? Theme.accent : Theme.textDim)
                Text(sw.name).font(.system(size: 13)).foregroundStyle(Theme.text)
            }
            .frame(maxWidth: .infinity, minHeight: 74)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        }
        .buttonStyle(.plain)
    }

    private func send(_ sw: ControlSwitch, on: Bool, device: Device) {
        let hex = sw.arg.hex(forOn: on)
        let host = state.currentVenue?.ip ?? "192.168.1.100"
        UDPService.shared.sendHex(hex, to: host, port: sw.arg.port)
    }
}
