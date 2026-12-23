import SwiftUI

/// 智能场景页面（对应 /intelligence /intelligence/scene /intelligence/create）
struct SceneView: View {
    @EnvironmentObject var state: AppState
    @ObservedObject private var locale = LocaleManager.shared

    @State private var showCreate = false
    @State private var editing: SmartScene?
    @State private var renameText = ""

    var body: some View {
        List {
            ForEach(state.scenes) { scene in
                NavigationLink {
                    SceneDetailView(scene: scene)
                } label: {
                    HStack {
                        Image(systemName: "sparkles").foregroundStyle(.yellow)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(scene.name).font(.headline)
                            Text("\(scene.devices.count) 个点位 · \(scene.serial)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .contextMenu {
                        Button("重命名") {
                            renameText = scene.name
                            editing = scene
                        }
                        Button(locale.t("common.delete"), role: .destructive) {
                            state.scenes.removeAll { $0.id == scene.id }
                            state.saveScenes()
                        }
                    }
                }
            }
            if state.scenes.isEmpty {
                EmptyStateView(text: locale.t("common.empty"), icon: "sparkles")
            }
        }
        .toolbar {
            Button { showCreate = true } label: { Image(systemName: "plus") }
        }
        .sheet(isPresented: $showCreate) {
            SceneCreateView()
        }
        .sheet(item: $editing) { scene in
            RenameSceneView(scene: scene, text: renameText)
        }
        .navigationTitle(locale.t("intelligence.title"))
    }
}

/// 场景重命名
struct RenameSceneView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    let scene: SmartScene
    @State private var text: String

    init(scene: SmartScene, text: String) {
        self.scene = scene
        _text = State(initialValue: text)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("场景名称", text: $text)
            }
            .navigationTitle("场景重命名")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let idx = state.scenes.firstIndex(where: { $0.id == scene.id }) {
                            state.scenes[idx].name = text
                            state.saveScenes()
                        }
                        dismiss()
                    }
                    .disabled(text.isEmpty)
                }
            }
        }
    }
}

struct SceneDetailView: View {
    @EnvironmentObject var state: AppState
    let scene: SmartScene
    @ObservedObject private var locale = LocaleManager.shared

    var body: some View {
        List {
            Section("场景信息") {
                LabeledContent("名称", value: scene.name)
                LabeledContent("串口", value: scene.serial)
            }
            Section("设备点位") {
                ForEach(scene.devices) { d in
                    HStack {
                        Text(d.deviceName)
                        Text(d.switchName).foregroundStyle(.secondary)
                        Spacer()
                        Text(d.state ? "开" : "关")
                            .foregroundStyle(d.state ? .green : .gray)
                    }
                }
                if scene.devices.isEmpty {
                    Text(locale.t("common.empty")).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(scene.name)
    }
}

struct SceneCreateView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var locale = LocaleManager.shared
    @State private var name = ""
    @State private var serial = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("场景信息") {
                    TextField("场景名称", text: $name)
                    TextField("控台编号", text: $serial)
                }
            }
            .navigationTitle(locale.t("scene.create"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard !name.isEmpty else { return }
                        let scene = SmartScene(name: name, serial: serial,
                                               createTime: Date(), devices: [])
                        state.scenes.append(scene)
                        state.saveScenes()
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
