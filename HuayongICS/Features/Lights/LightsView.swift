import SwiftUI

/// 灯光控制页面（对应 /lights /lights/taken）
/// 对应前端「播放灯光 / 播放的灯光效果 / 打开婚礼灯光音响」。
struct LightsView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared

    @State private var lights: [LightFixture] = LightFixture.presets()
    @State private var selectedId: UUID?

    var body: some View {
        List {
            ForEach(lights) { light in
                HStack {
                    Image(systemName: light.icon)
                        .foregroundStyle(light.isOn ? .yellow : .gray)
                        .frame(width: 30)
                    VStack(alignment: .leading) {
                        Text(light.name).font(.body)
                        Text(light.effect).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { light.isOn },
                        set: { v in
                            if let idx = lights.firstIndex(where: { $0.id == light.id }) {
                                lights[idx].isOn = v
                                // 发送灯光控制指令
                                sendLight(light, on: v)
                            }
                        }
                    ))
                    .labelsHidden()
                }
                .contentShape(Rectangle())
                .onTapGesture { selectedId = light.id }
            }
        }
        .toolbar {
            Button {
                lights.append(LightFixture(name: "新灯具", effect: "婚礼灯光", icon: "lightbulb"))
            } label: { Image(systemName: "plus") }
        }
        .sheet(item: Binding(get: { lights.first { $0.id == selectedId } }, set: { selectedId = $0?.id })) { light in
            LightDetailView(light: light)
        }
        .navTitle("lights.title")
        .navigationTitle(locale.t("lights.title"))
    }

    private func sendLight(_ light: LightFixture, on: Bool) {
        guard let venue = state.currentVenue else { return }
        let cmd = "light \(light.id.uuidString) \(on ? "01" : "00")"
        UDPService.shared.send(cmd, to: venue.ip, port: 23902)
    }
}

struct LightFixture: Identifiable {
    let id = UUID()
    var name: String
    var effect: String
    var icon: String
    var isOn: Bool = false
    var brightness: Double = 0.8

    static func presets() -> [LightFixture] {
        [
            LightFixture(name: "舞台聚光灯", effect: "播放的灯光秀", icon: "sun.max"),
            LightFixture(name: "婚礼追光灯", effect: "打开婚礼灯光音响", icon: "lightbulb.max"),
            LightFixture(name: "氛围灯带", effect: "播放的灯光效果", icon: "paintbrush"),
            LightFixture(name: "应急灯", effect: "应急灯", icon: "exclamationmark.triangle"),
        ]
    }
}

struct LightDetailView: View {
    @State var light: LightFixture
    @Environment(\.dismiss) var dismiss

    init(light: LightFixture) {
        _light = State(initialValue: light)
    }
    var body: some View {
        Form {
            TextField("灯具名称", text: $light.name)
            TextField("效果", text: $light.effect)
            Toggle("开启", isOn: $light.isOn)
            Slider(value: $light.brightness, in: 0...1) {
                Text("亮度")
            }
        }
        .navigationTitle("灯光设置")
        .toolbar { Button("完成") { dismiss() } }
    }
}
