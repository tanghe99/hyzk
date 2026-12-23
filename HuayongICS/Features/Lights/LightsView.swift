import SwiftUI

/// 灯光控制（底部 tab 3）：灯具列表 + 开关 + 亮度
struct LightsView: View {
    @EnvironmentObject var state: AppState
    @State private var lights: [LightFixture] = LightFixture.presets()
    @State private var selectedId: UUID?

    var body: some View {
        ContentPanel(title: "灯光控制") {
            AnyView(
                HStack(spacing: 8) {
                    Text("全部")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.accent)
                    Button {
                        lights.append(LightFixture(name: "新灯具", effect: "婚礼灯光", icon: "lightbulb"))
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                    }
                }
            )
        } content: {
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 132), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(lights) { light in
                        lightCard(light)
                    }
                }
                .padding(14)
            }
        }
        .sheet(item: Binding(
            get: { lights.first { $0.id == selectedId } },
            set: { selectedId = $0?.id }
        )) { light in
            LightDetailView(light: light)
        }
    }

    private func lightCard(_ light: LightFixture) -> some View {
        let idx = lights.firstIndex { $0.id == light.id }
        let on = light.isOn
        return VStack(spacing: 8) {
            Image(systemName: light.icon)
                .font(.system(size: 28))
                .foregroundStyle(on ? Theme.accent : Theme.textDim)

            Text(light.name)
                .font(.system(size: 13))
                .foregroundStyle(Theme.text)
                .lineLimit(1)

            Slider(value: Binding(
                get: { light.brightness },
                set: { v in
                    if let i = idx { lights[i].brightness = v }
                }
            ), in: 0...1)
            .tint(Theme.accent)

            Button {
                if let i = idx {
                    lights[i].isOn.toggle()
                    sendLight(lights[i], on: lights[i].isOn)
                }
            } label: {
                Text(on ? "开" : "关")
                    .font(.system(size: 12))
                    .foregroundStyle(on ? Theme.accent : Theme.textDim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(on ? Theme.accent.opacity(0.15) : Theme.content)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(on ? Theme.accent.opacity(0.5) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { selectedId = light.id }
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
        NavigationStack {
            Form {
                TextField("灯具名称", text: $light.name)
                TextField("效果", text: $light.effect)
                Toggle("开启", isOn: $light.isOn)
                Slider(value: $light.brightness, in: 0...1) { Text("亮度") }
            }
            .navigationTitle("灯光设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
