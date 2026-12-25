import SwiftUI

// MARK: - 设置页

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                switchRow("调试模式", isOn: $state.settings.debugMode)
                switchRow("刷新模式", isOn: $state.settings.refreshMode)

                HStack {
                    Text("固件版本")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.text)
                    Spacer()
                    Text(state.settings.firmwareVersion)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textDim)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
            }
            .padding(14)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func switchRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(Theme.accent)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
    }
}

// MARK: - 定时任务页

struct TaskListView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter
    @State private var editing: TaskItem?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(state.tasks) { t in
                        taskRow(t)
                    }
                    if state.tasks.isEmpty {
                        EmptyPanel(text: "暂无定时任务")
                    }
                }
                .padding(14)
            }

            HStack(spacing: 40) {
                Spacer()
                Button { addTask() } label: {
                    Text("新增")
                        .font(.system(size: 15))
                        .foregroundStyle(.black)
                        .frame(width: 120)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white))
                }
                .buttonStyle(.plain)

                Button {
                    state.tasks.removeAll { $0.name == router.selectedItemName }
                } label: {
                    Text("删除")
                        .font(.system(size: 15))
                        .foregroundStyle(.black)
                        .frame(width: 120)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white))
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.vertical, 12)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .sheet(item: $editing) { t in
            TaskEditSheet(task: t)
        }
    }

    private func taskRow(_ t: TaskItem) -> some View {
        let selected = router.selectedItemName == t.name
        return HStack(spacing: 14) {
            Text(t.name)
                .font(.system(size: 15))
                .foregroundStyle(Theme.accent)
                .frame(width: 84, alignment: .leading)

            pair("开始时间", t.startTime, 96)
            pair("播放", "\(Int(t.playTime))", 64)
            pair("时长", "\(Int(t.duration))", 64)
            pair("节目", t.programName, 100)

            Spacer(minLength: 4)

            Toggle("", isOn: Binding(
                get: { t.enabled },
                set: { v in
                    if let i = state.tasks.firstIndex(where: { $0.id == t.id }) {
                        state.tasks[i].enabled = v
                    }
                }
            ))
            .labelsHidden()
            .tint(Theme.accent)

            Button { editing = t } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Theme.text.opacity(0.92))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.panelSel : Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 8)
            .stroke(selected ? Theme.accent.opacity(0.55) : .clear, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { router.selectedItemName = t.name }
    }

    private func pair(_ l: String, _ v: String, _ w: CGFloat) -> some View {
        HStack(spacing: 3) {
            Text(l + ":").font(.system(size: 12)).foregroundStyle(Theme.text.opacity(0.72))
            Text(v).font(.system(size: 12)).foregroundStyle(Theme.textDim).lineLimit(1)
        }
        .frame(width: w, alignment: .leading)
    }

    private func addTask() {
        let idx = state.tasks.count + 1
        state.tasks.append(TaskItem(name: "任务 \(idx)", programName: state.currentProgramName))
    }
}

struct TaskEditSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State var task: TaskItem

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    row("任务名称") {
                        TextField("任务名称", text: $task.name)
                            .textFieldStyle(.roundedBorder)
                    }
                    row("开始时间") {
                        TextField("HH:mm", text: $task.startTime)
                            .textFieldStyle(.roundedBorder)
                    }
                    row("时长（秒）") {
                        TextField("秒", value: $task.duration, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    row("绑定节目") {
                        Picker("", selection: $task.programName) {
                            ForEach(state.programs.map { $0.name }, id: \.self) { n in
                                Text(n).tag(n)
                            }
                        }
                        .labelsHidden()
                    }
                    Toggle("启用", isOn: $task.enabled)
                }
                .padding(18)
            }
            .navigationTitle("编辑任务")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let i = state.tasks.firstIndex(where: { $0.id == task.id }) {
                            state.tasks[i] = task
                        }
                        dismiss()
                    }
                }
            }
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        HStack {
            Text(label).frame(width: 84, alignment: .leading)
            content()
        }
    }
}

// MARK: - 节目管理页

struct ProgramListView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(state.programs) { p in
                        programRow(p)
                    }
                    if state.programs.isEmpty {
                        EmptyPanel(text: "暂无节目")
                    }
                }
                .padding(14)
            }

            HStack(spacing: 40) {
                Spacer()
                Button { addProgram() } label: {
                    Text("新增")
                        .font(.system(size: 15)).foregroundStyle(.black)
                        .frame(width: 120).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white))
                }
                .buttonStyle(.plain)

                Button {
                    if let name = router.selectedItemName {
                        state.programs.removeAll { $0.name == name }
                    }
                } label: {
                    Text("删除")
                        .font(.system(size: 15)).foregroundStyle(.black)
                        .frame(width: 120).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white))
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.vertical, 12)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func programRow(_ p: Program) -> some View {
        let selected = router.selectedItemName == p.name
        return HStack(spacing: 14) {
            Text(p.name)
                .font(.system(size: 15))
                .foregroundStyle(Theme.accent)
                .frame(width: 84, alignment: .leading)

            pair("场次", p.sceneLabel, 190)
            pair("时长", "\(Int(p.duration))", 84)
            pair("动作", "\(p.actions.count) 个", 96)

            Spacer(minLength: 4)

            Button {
                router.selectedItemName = p.name
                state.currentProgramName = p.name
                router.tab = .timeline
            } label: {
                Image(systemName: "rectangle.split.3x1")
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.panelSel : Theme.panel))
        .overlay(RoundedRectangle(cornerRadius: 8)
            .stroke(selected ? Theme.accent.opacity(0.55) : .clear, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            router.selectedItemName = p.name
            state.currentProgramName = p.name
        }
    }

    private func pair(_ l: String, _ v: String, _ w: CGFloat) -> some View {
        HStack(spacing: 3) {
            Text(l + ":").font(.system(size: 12)).foregroundStyle(Theme.text.opacity(0.72))
            Text(v).font(.system(size: 12)).foregroundStyle(Theme.textDim).lineLimit(1)
        }
        .frame(width: w, alignment: .leading)
    }

    private func addProgram() {
        let idx = state.programs.count + 1
        state.programs.append(Program(name: "节目 \(idx)", duration: 120, scenes: [], actions: []))
    }
}

// MARK: - 场地管理页（全屏，对照截图）

struct VenueManageView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var state: AppState
    @State private var editing: VenueInfo?
    @State private var pendingDelete: VenueInfo?
    /// 自动识别主机状态定时器（每 5 秒刷新一次在线状态）
    @State private var probeTimer: Timer?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("我的场地")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text("主机状态自动识别 · 每 5 秒刷新")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.accent.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 10)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(state.venues) { v in
                        venueRow(v)
                    }
                }
                .padding(.horizontal, 18)
            }

            HStack(spacing: 60) {
                Spacer()
                Button { router.showVenuePage = false } label: {
                    Text("返回")
                        .font(.system(size: 15)).foregroundStyle(.black)
                        .frame(width: 110).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white))
                }
                .buttonStyle(.plain)

                Button {
                    let idx = state.venues.count + 1
                    state.venues.append(VenueInfo(name: "场地 \(idx)", ip: "192.168.1.88"))
                } label: {
                    Text("新建场地")
                        .font(.system(size: 15)).foregroundStyle(.black)
                        .frame(width: 120).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.white))
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.vertical, 14)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .onAppear {
            // 进入场地管理时自动识别主机在线状态
            state.probeVenues()
            startProbeTimer()
        }
        .onDisappear { probeTimer?.invalidate() }
        .sheet(item: $editing) { v in
            VenueEditSheet(venue: v)
        }
        // 删除确认
        .alert("删除场地", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("取消", role: .cancel) { pendingDelete = nil }
            Button("删除", role: .destructive) {
                if let v = pendingDelete {
                    state.deleteVenue(v)
                }
                pendingDelete = nil
            }
        } message: {
            Text("确定要删除「\(pendingDelete?.name ?? "")」吗？此操作不可恢复。")
        }
    }

    /// 启动自动识别定时器（每 5 秒刷新所有场地主机在线状态）
    private func startProbeTimer() {
        probeTimer?.invalidate()
        probeTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
            state.probeVenues()
        }
    }

    private func venueRow(_ v: VenueInfo) -> some View {
        HStack(spacing: 14) {
            Text(v.name)
                .font(.system(size: 16))
                .foregroundStyle(Theme.accent)
                .frame(width: 110, alignment: .leading)

            HStack(spacing: 3) {
                Text("场地IP:").font(.system(size: 13)).foregroundStyle(Theme.text.opacity(0.8))
                Text(v.ip).font(.system(size: 13)).foregroundStyle(Theme.textDim)
            }
            .frame(width: 170, alignment: .leading)

            HStack(spacing: 3) {
                Text("主机状态:").font(.system(size: 13)).foregroundStyle(Theme.text.opacity(0.8))
                Text(v.online ? "在线" : "离线")
                    .font(.system(size: 13))
                    .foregroundStyle(v.online ? Theme.accent : Theme.textDim)
            }

            Spacer(minLength: 6)

            Text(v.inUse ? "正在使用" : "未使用")
                .font(.system(size: 13))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(v.inUse ? Color(hex: 0x3ECF5A) : Color(hex: 0x8E8E93))
                )

            Button { editing = v } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Theme.text.opacity(0.92))
            }
            .buttonStyle(.plain)

            // 删除场地
            Button {
                pendingDelete = v
            } label: {
                Image(systemName: "trash.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(Color(hex: 0xFF5A2B))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
    }
}

/// 场地设置弹窗（场地名称 / 场地密码）
struct VenueEditSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State var venue: VenueInfo
    @State private var password = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("场地设置")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

                    row("场地名称") {
                        TextField("场地名称", text: $venue.name)
                            .textFieldStyle(.roundedBorder)
                    }
                    row("场地IP") {
                        TextField("IP", text: $venue.ip)
                            .textFieldStyle(.roundedBorder)
                    }
                    row("场地密码") {
                        SecureField("密码", text: $password)
                            .textFieldStyle(.roundedBorder)
                    }
                    // 主机状态改为自动识别（原版：WebSocket 握手判断），不再手动点选
                    HStack {
                        Text("主机状态")
                            .font(.system(size: 15))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("自动识别")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.accent)
                    }
                    Toggle("正在使用", isOn: $venue.inUse)
                }
                .padding(18)
            }
            .navigationTitle("场地设置")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let i = state.venues.firstIndex(where: { $0.id == venue.id }) {
                            state.venues[i] = venue
                        }
                        dismiss()
                    }
                }
            }
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        HStack {
            Text(label).frame(width: 84, alignment: .leading)
            content()
        }
    }
}
