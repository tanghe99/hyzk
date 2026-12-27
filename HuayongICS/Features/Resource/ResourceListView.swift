import SwiftUI

/// 通用资源页（智能场景 / 灯光秀 / 节目管理 等）
/// 左侧列表由外壳提供，这里只负责右侧「行卡片 + 底部发送按钮」
struct ResourceListView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState

    let kind: ResourceKind

    @State private var editing: ResourceItem?
    @State private var toast: String?

    private var items: [ResourceItem] { state.items(for: kind) }

    var body: some View {
        VStack(spacing: 0) {
            // 行卡片列表
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 8) {
                    ForEach(items) { item in
                        rowCard(item)
                    }
                    if items.isEmpty {
                        EmptyPanel(text: "暂无\(kind.rawValue)，点「新增」创建")
                    }
                }
                .padding(14)
            }

            // 底部：新增 / 删除 + 发送智控 / 发送控台（对照原版按钮组）
            // 竖版内容区仅 342pt：4×120 + 3×18 = 534 放不下，
            // 改为「等分 + 自适应间距」，任意宽度都不溢出
            HStack(spacing: isPortrait ? 8 : 18) {
                actionButton("新增", filled: false) {
                    state.addItem(kind: kind)
                }

                actionButton("删除", filled: false) {
                    guard let name = router.selectedItemName else {
                        toast = "请先选择一项"
                        return
                    }
                    state.removeItem(kind: kind, name: name)
                    router.selectedItemName = nil
                }

                actionButton("发送智控", filled: false) { send(toConsole: false) }
                actionButton("发送控台", filled: true) { send(toConsole: true) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(0.85)))
                    .padding(.bottom, 56)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            self.toast = nil
                        }
                    }
            }
        }
        .sheet(item: $editing) { item in
            ResourceEditSheet(item: item, kind: kind).appSheet(.large)
        }
    }

    // MARK: 行卡片（名称 / xxxIP / 端口 / 设备编号 / 主机状态 / 齿轮）

    /// 竖版（宽度 < 500）时行内字段放不下，改为两行排布
    private var isPortrait: Bool { Theme.screenWidth < 500 }

    private func rowCard(_ item: ResourceItem) -> some View {
        let selected = router.selectedItemName == item.name
        return Group {
            if isPortrait {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text(item.name)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Button {
                            editing = item
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.text.opacity(0.92))
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 10) {
                        fieldPair(kind.ipPrefix, item.ip, width: 110)
                        fieldPair("端口", "\(item.port)", width: 56)
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 10) {
                        if kind == .scene {
                            fieldPair("序号", "\(item.orderIndex)", width: 56)
                            fieldPair("时长", "\(Int(item.duration))s", width: 56)
                        }
                        fieldPair("主机状态", item.online ? "在线" : "离线", width: 78)
                        Spacer(minLength: 0)
                    }
                }
            } else {
                HStack(spacing: 14) {
                    Text(item.name)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 84, alignment: .leading)
                        .lineLimit(1)

                    fieldPair(kind.ipPrefix, item.ip, width: 150)
                    fieldPair("端口", "\(item.port)", width: 84)

                    if kind == .scene {
                        // 智能场景行：额外显示场景序号 / 场景时长
                        fieldPair("场景序号", "\(item.orderIndex)", width: 96)
                        fieldPair("场景时长", "\(Int(item.duration))s", width: 96)
                    }

                    fieldPair("设备编号", item.serial.isEmpty ? "—" : item.serial, width: 132)
                    fieldPair("主机状态", item.online ? "在线" : "离线", width: 104)

                    Spacer(minLength: 4)

                    Button {
                        editing = item
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(Theme.text.opacity(0.92))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(selected ? Theme.panelSel : Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(selected ? Theme.accent.opacity(0.55) : .clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { router.selectedItemName = item.name }
        .contextMenu {
            Button("编辑") { editing = item }
            Button("删除", role: .destructive) {
                state.removeItem(kind: kind, name: item.name)
            }
        }
    }

    private func fieldPair(_ label: String, _ value: String, width: CGFloat) -> some View {
        HStack(spacing: 3) {
            Text("\(label):")
                .font(.system(size: 12))
                .foregroundStyle(Theme.text.opacity(0.72))
            Text(value)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
                .lineLimit(1)
        }
        .frame(width: width, alignment: .leading)
    }

    private func actionButton(_ title: String,
                              filled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if isPortrait {
                    // 竖版：等分铺满可用宽度（4 个按钮分 342-28 = 314pt）
                    label(title, filled: filled).frame(maxWidth: .infinity)
                } else {
                    // 横版：固定 120（与原版一致）
                    label(title, filled: filled).frame(width: 120)
                }
            }
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(filled ? Theme.accent : Color.white)
            )
        }
        .buttonStyle(.plain)
    }

    private func label(_ title: String, filled: Bool) -> some View {
        Text(title)
            .font(.system(size: isPortrait ? 13 : 15))
            .foregroundStyle(filled ? .white : .black)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    private func send(toConsole: Bool) {
        guard let name = router.selectedItemName,
              let item = items.first(where: { $0.name == name }) else {
            toast = "请先选择一项"
            return
        }
        let ok = state.send(item: item, toConsole: toConsole)
        toast = ok ? "已发送「\(item.name)」" : "发送失败，请检查网络"
    }
}

/// 编辑资源（名称 / IP / 端口 / 设备编号 / 在线）
struct ResourceEditSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State var item: ResourceItem
    let kind: ResourceKind

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(kind.rawValue)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

                    editField("名称", text: $item.name)
                    editField(kind.ipPrefix, text: $item.ip)

                    HStack {
                        Text("端口").frame(width: 76, alignment: .leading)
                        TextField("端口", value: $item.port, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    editField("设备编号", text: $item.serial)

                    Toggle("主机在线", isOn: $item.online)

                    if kind == .scene {
                        Divider()
                        Text("场景").font(.system(size: 13)).foregroundStyle(.secondary)
                        HStack {
                            Text("场景序号").frame(width: 76, alignment: .leading)
                            TextField("序号", value: $item.orderIndex, format: .number)
                                .textFieldStyle(.roundedBorder)
                        }
                        HStack {
                            Text("场景时长").frame(width: 76, alignment: .leading)
                            TextField("秒", value: $item.duration, format: .number)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }
                .padding(18)
            }
            .navigationTitle("编辑\(kind.rawValue)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        var list = state.items(for: kind)
                        if let i = list.firstIndex(where: { $0.id == item.id }) {
                            list[i] = item
                        } else {
                            list.append(item)
                        }
                        state.setItems(list, for: kind)
                        dismiss()
                    }
                }
            }
        }
    }

    private func editField(_ label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label).frame(width: 76, alignment: .leading)
            TextField(label, text: text).textFieldStyle(.roundedBorder)
        }
    }
}
