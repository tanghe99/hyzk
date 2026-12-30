import SwiftUI

// MARK: - 设置页

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                switchRow("调试模式", isOn: $state.settings.debugMode)
                switchRow("刷新模式", isOn: $state.settings.refreshMode)
                // v4：后台保活开关（切后台/锁屏仍持续运行定时任务）
                switchRow("后台保活", isOn: backgroundBinding)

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

    /// 后台保活开关：直接读写 BackgroundKeepAlive 的持久化设置
    private var backgroundBinding: Binding<Bool> {
        Binding(
            get: { BackgroundKeepAlive.shared.enabled },
            set: { BackgroundKeepAlive.shared.enabled = $0 }
        )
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

    /// 竖版（宽度 < 500）时行卡片改为两行排布，避免水平溢出挤压左侧栏
    private var isPortrait: Bool { Theme.screenWidth < 500 }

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

            // 底部按钮：竖版等分铺满（同资源页），横版固定 120
            HStack(spacing: isPortrait ? 8 : 40) {
                actionButton("新增", filled: false) { addTask() }
                actionButton("删除", filled: false) {
                    state.tasks.removeAll { $0.name == router.selectedItemName }
                }
            }
            .padding(.horizontal, isPortrait ? 14 : 0)
            .padding(.vertical, 12)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .sheet(item: $editing) { t in
            TaskEditSheet(task: t).appSheet(.medium)
        }
    }

    private func taskRow(_ t: TaskItem) -> some View {
        let selected = router.selectedItemName == t.name
        return Group {
            if isPortrait {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text(t.name)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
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
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.text.opacity(0.92))
                        }
                        .buttonStyle(.plain)
                    }
                    HStack(spacing: 10) {
                        pair("时间", t.timeRangeText, 108)
                        pair("时长", "\(t.durationMinutes) 分", 58)
                        pair("程序块", cueSummary(t), 130)
                        Spacer(minLength: 0)
                    }
                }
            } else {
                HStack(spacing: 14) {
                    Text(t.name)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 84, alignment: .leading)
                    pair("时间", t.timeRangeText, 116)
                    pair("时长", "\(t.durationMinutes) 分", 72)
                    pair("程序块", cueSummary(t), 140)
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
            }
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

    /// 任务绑定的灯光程序块摘要（v2：到点播放 cueNos；未选则显示绑定的节目）
    private func cueSummary(_ t: TaskItem) -> String {
        if t.hasCueTargets {
            return t.cueNos.sorted().map(String.init).joined(separator: "、")
        }
        return t.programName
    }

    /// 底部按钮（竖版等分铺满，横版固定 120）
    private func actionButton(_ title: String,
                              filled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: isPortrait ? 13 : 15))
                .foregroundStyle(filled ? .white : .black)
                .lineLimit(1)
                .frame(maxWidth: isPortrait ? .infinity : 120)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 7).fill(filled ? Theme.accent : Color.white))
        }
        .buttonStyle(.plain)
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
    /// 灯光控制台（用于选择要定时播放的灯光程序块）
    @ObservedObject private var ws = WSService.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    row("任务名称") {
                        TextField("任务名称", text: $task.name)
                            .textFieldStyle(.roundedBorder)
                    }
                    // v3：开始 / 结束时间选择（几时到几时）
                    row("开始时间") {
                        timePicker(selection: $task.startTime)
                    }
                    row("结束时间") {
                        timePicker(selection: $task.endTime, placeholder: "自动：开始+时长")
                    }
                    row("时长（分钟）") {
                        TextField("分钟", value: $task.duration, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: task.duration) { _ in
                                // 改时长时清空手动结束时间，让 endTime 按 开始+时长 推算
                                task.endTime = ""
                            }
                    }
                    // 时间范围摘要
                    HStack(spacing: 4) {
                        Text("播放区间：").font(.system(size: 12)).foregroundStyle(Theme.text.opacity(0.72))
                        Text("\(task.startTime) ~ \(task.endHHmm)（\(task.durationMinutes) 分钟）")
                            .font(.system(size: 12)).foregroundStyle(Theme.accent)
                    }
                    // 灯光程序块多选（到点逐个播放，到结束时间自动停止）
                    row("灯光程序") {
                        cuePicker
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

    /// 时间选择器：把 HH:mm 字符串与 Date 互转，用 DatePicker 显示
    private func timePicker(selection: Binding<String>, placeholder: String = "HH:mm") -> some View {
        let bound = Binding<Date>(
            get: {
                let parts = selection.wrappedValue.split(separator: ":")
                var cal = Calendar.current
                let base = cal.startOfDay(for: Date())
                if parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) {
                    return cal.date(bySettingHour: h, minute: m, second: 0, of: base) ?? base
                }
                return base
            },
            set: { newVal in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newVal)
                selection.wrappedValue = String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
            }
        )
        return HStack(spacing: 6) {
            if !selection.wrappedValue.isEmpty {
                Text(selection.wrappedValue)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 52, alignment: .leading)
            } else {
                Text(placeholder)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textDim)
                    .frame(width: 130, alignment: .leading)
            }
            DatePicker("", selection: bound, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .environment(\.colorScheme, .dark)
        }
    }

    /// 灯光程序块多选（从控台已连接的 cues 列表选择；未连接则提示先连接控制台）
    private var cuePicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            if ws.cues.isEmpty {
                Text(ws.connected ? "控制台暂无灯光程序" : "未连接灯光控制台，先到灯光控制页连接")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                // 已选中的编号
                Text(task.cueNos.isEmpty
                     ? "未选择（到点不播放灯光）"
                     : "已选 \(task.cueNos.count) 个：\(task.cueNos.sorted().map(String.init).joined(separator: "、"))")
                    .font(.system(size: 12))
                    .foregroundStyle(task.cueNos.isEmpty ? Theme.textDim : Theme.accent)
                    .lineLimit(2)
                // 多选列表
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(ws.cues) { cue in
                            cueOption(cue)
                        }
                    }
                }
                .frame(maxHeight: 180)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.chip))
    }

    private func cueOption(_ cue: CueItem) -> some View {
        let selected = task.cueNos.contains(cue.no)
        return Button {
            if selected {
                task.cueNos.removeAll { $0 == cue.no }
            } else {
                task.cueNos.append(cue.no)
            }
        } label: {
            HStack {
                Image(systemName: selected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14))
                    .foregroundStyle(selected ? Theme.accent : Theme.textDim)
                Text("F\(ws.faderNumber(for: cue.no) ?? cue.no)  #\(cue.no)  \(cue.name.isEmpty ? "新场景" : cue.name)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.accent.opacity(0.14) : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func row<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        HStack(alignment: .top) {
            Text(label).frame(width: 84, alignment: .leading)
            content()
        }
    }
}

// MARK: - 节目管理页

struct ProgramListView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter

    /// 竖版（宽度 < 500）时行卡片改为两行排布，避免水平溢出挤压左侧栏
    private var isPortrait: Bool { Theme.screenWidth < 500 }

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

            // 底部按钮：竖版等分铺满（同资源页），横版固定 120
            HStack(spacing: isPortrait ? 8 : 40) {
                actionButton("新增", filled: false) { addProgram() }
                actionButton("删除", filled: false) {
                    if let name = router.selectedItemName {
                        state.programs.removeAll { $0.name == name }
                    }
                }
            }
            .padding(.horizontal, isPortrait ? 14 : 0)
            .padding(.vertical, 12)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func programRow(_ p: Program) -> some View {
        let selected = router.selectedItemName == p.name
        return Group {
            if isPortrait {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text(p.name)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        // 进入时间轴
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
                    HStack(spacing: 10) {
                        pair("场次", p.sceneLabel, 118)
                        pair("时长", "\(Int(p.duration))", 50)
                        pair("动作", "\(p.actions.count)", 46)
                        Spacer(minLength: 0)
                    }
                }
            } else {
                HStack(spacing: 14) {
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
            }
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

    /// 底部按钮（竖版等分铺满，横版固定 120）
    private func actionButton(_ title: String,
                              filled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: isPortrait ? 13 : 15))
                .foregroundStyle(filled ? .white : .black)
                .lineLimit(1)
                .frame(maxWidth: isPortrait ? .infinity : 120)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 7).fill(filled ? Theme.accent : Color.white))
        }
        .buttonStyle(.plain)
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
                    // 走 addVenue 以持久化（重启不丢）
                    state.addVenue()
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
            VenueEditSheet(venue: v).appSheet(.medium)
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
        // 竖版宽度 430：原 110 + 170 + 状态 + 胶囊 一行放不下，
        // 改为「名称 + 状态胶囊」一行，IP/主机状态另起一行
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(v.name)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)

                Spacer(minLength: 6)

                Text(v.inUse ? "正在使用" : "未使用")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(v.inUse ? Color(hex: 0x3ECF5A) : Color(hex: 0x8E8E93))
                    )

                Button { editing = v } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.text.opacity(0.92))
                }
                .buttonStyle(.plain)

                Button {
                    pendingDelete = v
                } label: {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Color(hex: 0xFF5A2B))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                Text("IP: \(v.ip)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)

                Text("主机状态: \(v.online ? "在线" : "离线")")
                    .font(.system(size: 12))
                    .foregroundStyle(v.online ? Theme.accent : Theme.textDim)

                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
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
                        // 走 updateVenue 以持久化（重启不丢）
                        state.updateVenue(venue)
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
