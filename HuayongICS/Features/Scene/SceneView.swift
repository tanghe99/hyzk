import SwiftUI

/// 智能场景页面（对应 /intelligence /intelligence/scene /intelligence/create）
struct SceneView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter
    @StateObject private var locale = LocaleManager.shared

    @State private var showCreate = false
    @State private var editing: Scene?
    @State private var renameText = ""

    var body: some View {
        List {
            ForEach(state.scenes) { scene in
                NavigationLink { SceneDetailView(scene: scene) } label: {
                    HStack {
                        Image(systemName: "sparkles").foregroundStyle(.yellow)
                        VStack(alignment: .leading) {
                            Text(scene.name).font(.headline)
                            Text("\(scene.devices.count) 个点位 · \(scene.serial)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .contextMenu {
                        Button("重命名") { editing = scene; renameText = scene.name }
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
        .alert("场景重命名", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("场景名称", text: $renameText)
            Button("保存") {
                if let s = editing, let idx = state.scenes.firstIndex(where: { $0.id == s.id }) {
                    state.scenes[idx].name = renameText
                    state.saveScenes()
                }
                editing = nil
            }
            Button("取消", role: .cancel) { editing = nil }
        }
        .navTitle("intelligence.title")
        .navigationTitle(locale.t("intelligence.title"))
    }
}

struct SceneDetailView: View {
    @EnvironmentObject var state: AppState
    let scene: Scene
    @StateObject private var locale = LocaleManager.shared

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
            }
        }
    }
}

struct SceneCreateView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    @StateObject private var locale = LocaleManager.shared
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
                        let scene = Scene(name: name, serial: serial, createTime: .now, devices: [])
                        state.scenes.append(scene)
                        state.saveScenes()
                        dismiss()
                    }
                }
            }
        }
    }
}
