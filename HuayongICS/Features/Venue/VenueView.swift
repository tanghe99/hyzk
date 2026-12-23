import SwiftUI

/// 场地管理页面（对应前端「场地管理 / 新建场地 / 场地IP / 场地名称 / 场地编码」）
/// 支持「我的场地」「与我共享的场地」「上传场地」「删除场地」。
struct VenueView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared

    @State private var tab = 0
    @State private var showCreate = false
    @State private var showUpload = false

    var body: some View {
        List {
            Section(locale.t("venue.mine")) {
                ForEach(state.myVenues) { venue in
                    venueRow(venue, shared: false)
                }
                if state.myVenues.isEmpty {
                    Text(locale.t("common.empty")).foregroundStyle(.secondary)
                }
            }

            Section(locale.t("venue.shared")) {
                ForEach(state.sharedVenues) { venue in
                    venueRow(venue, shared: true)
                }
                if state.sharedVenues.isEmpty {
                    Text(locale.t("common.empty")).foregroundStyle(.secondary)
                }
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button { showUpload = true } label: { Image(systemName: "square.and.arrow.up") }
                Button { showCreate = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showCreate) { VenueCreateView(isShared: false) }
        .sheet(isPresented: $showUpload) { VenueCreateView(isShared: true) }
        .navTitle("venue.title")
        .navigationTitle(locale.t("venue.title"))
    }

    private func venueRow(_ venue: Venue, shared: Bool) -> some View {
        HStack {
            Image(systemName: shared ? "person.2" : "building.2")
                .foregroundStyle(.blue)
            VStack(alignment: .leading) {
                Text(venue.name).font(.headline)
                Text("IP: \(venue.ip) · 编码: \(venue.code)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("删除") {
                state.myVenues.removeAll { $0.id == venue.id }
                state.sharedVenues.removeAll { $0.id == venue.id }
                state.saveVenues()
            }
            .buttonStyle(.bordered)
            .tint(.red)
        }
        .contextMenu {
            Button(locale.t("common.delete"), role: .destructive) {
                state.myVenues.removeAll { $0.id == venue.id }
                state.sharedVenues.removeAll { $0.id == venue.id }
                state.saveVenues()
            }
        }
    }
}

struct VenueCreateView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    @StateObject private var locale = LocaleManager.shared

    let isShared: Bool
    @State private var name = ""
    @State private var code = ""
    @State private var ip = ""
    @State private var serial = ""
    @State private var category = "网络UDP"
    @State private var uploading = false
    @State private var done = false

    var body: some View {
        NavigationStack {
            Form {
                Section(locale.t("venue.name")) {
                    TextField("名称", text: $name)
                    TextField("编码", text: $code)
                    TextField("IP", text: $ip)
                    TextField("控台编号", text: $serial)
                }
                Section("控制方式") {
                    Picker("类型", selection: $category) {
                        Text("网络UDP").tag("网络UDP")
                        Text("串口485").tag("串口485")
                    }
                }
            }
            .navigationTitle(isShared ? locale.t("venue.upload") : locale.t("venue.create"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(uploading ? "上传中..." : "保存") {
                        save()
                    }
                    .disabled(uploading || name.isEmpty || ip.isEmpty)
                }
            }
            .onChange(of: done) { _ in if done { dismiss() } }
        }
    }

    private func save() {
        guard !name.isEmpty, !ip.isEmpty else { return }
        let venue = Venue(name: name, code: code, ip: ip, serial: serial,
                          isShared: isShared, autoConnect: false,
                          controlCategory: category)
        if isShared {
            state.sharedVenues.append(venue)
        } else {
            state.myVenues.append(venue)
        }
        state.venues = state.myVenues + state.sharedVenues
        state.saveVenues()
        done = true
    }
}
