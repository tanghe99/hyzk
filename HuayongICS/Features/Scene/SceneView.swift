import SwiftUI

/// 智能场景（底部 tab 1）
struct SceneView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter
    @State private var showCreate = false
    @State private var editing: SmartScene?
    @State private var renameText = ""

    var body: some View {
        ContentPanel(title: "智能场景") {
            AnyView(
                Button {
                    showCreate = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                        Text("新建")
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                }
            )
        } content: {
            if state.scenes.isEmpty {
                EmptyPanel(text: "暂无场景，点击右上角「新建」")
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 150), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(state.scenes) { scene in
                            sceneCard(scene)
                        }
                    }
                    .padding(14)
                }
            }
        }
        .sheet(isPresented: $showCreate) { SceneCreateView() }
        .sheet(item: $editing) { s in RenameSceneView(scene: s, text: renameText) }
    }

    private func sceneCard(_ scene: SmartScene) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "sparkles").foregroundStyle(Theme.accent)
                Text(scene.name)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer()
            }
            Text("\(scene.devices.count) 个点位")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        .contextMenu {
            Button("重命名") { renameText = scene.name; editing = scene }
            Button("删除", role: .destructive) {
                state.scenes.removeAll { $0.id == scene.id }
                state.saveScenes()
            }
        }
    }
}

/// 内容区空状态
struct EmptyPanel: View {
    let text: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 34))
                .foregroundStyle(Theme.textDim.opacity(0.6))
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textDim)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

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
            Form { TextField("场景名称", text: $text) }
                .navigationTitle("场景重命名")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            if let i = state.scenes.firstIndex(where: { $0.id == scene.id }) {
                                state.scenes[i].name = text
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

struct SceneCreateView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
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
            .navigationTitle("创建场景")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard !name.isEmpty else { return }
                        state.scenes.append(
                            SmartScene(name: name, serial: serial, createTime: Date(), devices: [])
                        )
                        state.saveScenes()
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
