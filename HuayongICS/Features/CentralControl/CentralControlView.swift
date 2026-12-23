import SwiftUI

/// 中控控制页面（对应 /centralControl /centralControl/contral）
/// 对应前端「中控控制 / 中控返回数据 / 控制开关 GX」。
struct CentralControlView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var isControlOn = false
    @State private var log: [String] = []

    var body: some View {
        VStack(spacing: 16) {
            // 控制总开关
            VStack(spacing: 8) {
                Image(systemName: isControlOn ? "power.circle.fill" : "power.circle")
                    .font(.system(size: 60))
                    .foregroundStyle(isControlOn ? .green : .gray)
                Toggle("控制开关 GX", isOn: $isControlOn)
                    .onChange(of: isControlOn) { v in
                        let cmd = v ? "20 15 10 29 01 02 50" : "20 15 10 29 01 03 50"
                        send(cmd, label: "中控总开关 \(v ? "开" : "关")")
                    }
                    .padding(.horizontal)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.15)))

            // 控制按钮网格
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(controlButtons, id: \.id) { btn in
                    Button {
                        send(btn.command, label: btn.name)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: btn.icon).font(.title2)
                            Text(btn.name).font(.caption)
                        }
                        .frame(maxWidth: .infinity, minHeight: 70)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()

            // 日志
            VStack(alignment: .leading) {
                Text("中控返回数据").font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(log.reversed(), id: \.self) { line in
                            Text(line).font(.caption2).foregroundStyle(.green)
                        }
                    }
                }
                .frame(height: 100)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.3)))
        }
        .padding()
        .navTitle("central.title")
        .navigationTitle(locale.t("nav.central"))
    }

    private func send(_ cmd: String, label: String) {
        guard let venue = state.currentVenue else {
            log.insert("未连接控台", at: 0)
            return
        }
        UDPService.shared.send(cmd, to: venue.ip, port: 23902)
        log.insert("\(label): \(cmd)", at: 0)
    }

    private var controlButtons: [CtrlButton] {
        [
            CtrlButton(id: 1, name: "总开关", icon: "power", command: "20 15 10 29 01 02 50"),
            CtrlButton(id: 2, name: "开关1", icon: "1.circle", command: "20 15 10 29 02 01 01 50"),
            CtrlButton(id: 3, name: "开关2", icon: "2.circle", command: "20 15 10 29 02 02 01 50"),
            CtrlButton(id: 4, name: "开关3", icon: "3.circle", command: "20 15 10 29 02 03 01 50"),
            CtrlButton(id: 5, name: "开关4", icon: "4.circle", command: "20 15 10 29 02 04 01 50"),
            CtrlButton(id: 6, name: "开关5", icon: "5.circle", command: "20 15 10 29 02 05 01 50"),
            CtrlButton(id: 7, name: "开关6", icon: "6.circle", command: "20 15 10 29 02 06 01 50"),
            CtrlButton(id: 8, name: "开关7", icon: "7.circle", command: "20 15 10 29 02 07 01 50"),
            CtrlButton(id: 9, name: "开关8", icon: "8.circle", command: "20 15 10 29 02 08 01 50"),
        ]
    }
}

struct CtrlButton: Identifiable {
    let id: Int
    let name: String
    let icon: String
    let command: String
}
