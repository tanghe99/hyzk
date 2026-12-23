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

    private var controlButtons: [(id: Int, name: String, icon: String, command: String)] {
        [
            (1, "总开关", "power", "20 15 10 29 01 02 50"),
            (2, "开关1", "1.circle", "20 15 10 29 02 01 01 50"),
            (3, "开关2", "2.circle", "20 15 10 29 02 02 01 50"),
            (4, "开关3", "3.circle", "20 15 10 29 02 03 01 50"),
            (5, "开关4", "4.circle", "20 15 10 29 02 04 01 50"),
            (6, "开关5", "5.circle", "20 15 10 29 02 05 01 50"),
            (7, "开关6", "6.circle", "20 15 10 29 02 06 01 50"),
            (8, "开关7", "7.circle", "20 15 10 29 02 07 01 50"),
            (9, "开关8", "8.circle", "20 15 10 29 02 08 01 50"),
        ]
    }
}
