import SwiftUI

/// 节目时间轴（对照原版：属性面板 + 时间轴编辑 + 播放控制）
struct TimelineView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter

    @State private var selectedAction: TimelineAction?
    @State private var isPlaying = false
    @State private var playhead: Double = 0
    @State private var timer: Timer?

    private var program: Program? {
        state.programs.first { $0.name == state.currentProgramName }
            ?? state.programs.first
    }

    private var tracks: [ResourceKind] { [.music, .lightShow, .video] }

    var body: some View {
        VStack(spacing: 0) {
            if let program {
                content(program)
            } else {
                EmptyPanel(text: "请先在节目管理中新建节目")
            }
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .onDisappear { stopTimer() }
    }

    // MARK: 主体

    private func content(_ program: Program) -> some View {
        VStack(spacing: 0) {
            // 顶行：节目名 + 播放 + 时间 + 时长 + 循环
            HStack(spacing: 12) {
                Text(program.name)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)

                Spacer()

                Button {
                    togglePlay(program)
                } label: {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)

                Text(timeText(playhead))
                    .font(.system(size: 14))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)

                Text("时长")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.text.opacity(0.7))

                Text("\(Int(program.duration))")
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)

                HStack(spacing: 5) {
                    Text("循环")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.text.opacity(0.7))
                    Toggle("", isOn: .constant(false))
                        .labelsHidden()
                        .scaleEffect(0.75)
                        .tint(Theme.accent)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            HStack(spacing: 10) {
                // 左：属性面板（选中动作时显示）
                propertiesPanel(program)

                // 右：时间轴
                trackEditor(program)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
    }

    // MARK: 属性面板

    private func propertiesPanel(_ program: Program) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("属性")
                .font(.system(size: 13))
                .foregroundStyle(Theme.text.opacity(0.8))

            if let sel = selectedAction {
                VStack(alignment: .leading, spacing: 8) {
                    propRow("类型", sel.track.rawValue)
                    propRow("目标", sel.targetName)
                    propRow("起始", "\(String(format: "%.1f", sel.startTime)) s")
                    propRow("持续", "\(Int(sel.duration)) s")

                    Divider().background(Theme.divider)

                    Button {
                        updateAction(sel) { $0.startTime = max(0, $0.startTime - 1) }
                    } label: { miniButton("← 左移") }
                    .buttonStyle(.plain)

                    Button {
                        updateAction(sel) { $0.startTime += 1 }
                    } label: { miniButton("右移 →") }
                    .buttonStyle(.plain)

                    Button {
                        deleteAction(sel)
                    } label: {
                        miniButton("删除动作", danger: true)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
            } else {
                Text("点击时间轴上的方块\n查看并编辑属性")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
                    .multilineTextAlignment(.leading)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
            }

            Spacer(minLength: 0)
        }
        // 竖版内容区只有 342pt，150pt 的属性面板会把时间轴挤到 150pt 以下，
        // 因此按屏宽收窄（竖版 104pt）
        .frame(width: Theme.screenWidth < 500 ? 104 : 150)
    }

    private func propRow(_ l: String, _ v: String) -> some View {
        HStack(spacing: 4) {
            Text(l + ":").font(.system(size: 12)).foregroundStyle(Theme.text.opacity(0.7))
            Text(v).font(.system(size: 12)).foregroundStyle(Theme.text).lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private func miniButton(_ title: String, danger: Bool = false) -> some View {
        Text(title)
            .font(.system(size: 12))
            .foregroundStyle(danger ? Color(hex: 0xF25C5C) : Theme.text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panelSel))
    }

    // MARK: 时间轴编辑器

    private func trackEditor(_ program: Program) -> some View {
        GeometryReader { geo in
            let labelW: CGFloat = 62
            let usable = max(geo.size.width - labelW - 8, 100)
            let secPerPt = program.duration / Double(usable)

            VStack(spacing: 0) {
                // 刻度
                HStack(spacing: 0) {
                    Color.clear.frame(width: labelW)
                    ZStack(alignment: .topLeading) {
                        ForEach(0...10, id: \.self) { i in
                            let sec = program.duration * Double(i) / 10
                            Text("\(Int(sec))")
                                .font(.system(size: 9))
                                .foregroundStyle(Theme.textDim)
                                .offset(x: usable * CGFloat(i) / 10 - 4)
                        }
                    }
                    .frame(height: 14)
                }
                .padding(.bottom, 2)

                // 三条轨道
                ForEach(tracks, id: \.self) { track in
                    HStack(spacing: 0) {
                        Text(track.rawValue)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.text.opacity(0.85))
                            .frame(width: labelW, alignment: .leading)

                        ZStack(alignment: .topLeading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Theme.panel)
                                .frame(height: 40)

                            // 动作方块
                            ForEach(program.actions.filter { $0.track == track }) { act in
                                let x = CGFloat(act.startTime / secPerPt)
                                let w = max(24, CGFloat(act.duration / secPerPt))
                                blockView(act)
                                    .frame(width: w, height: 34)
                                    .offset(x: x, y: 3)
                            }

                            // 播放头
                            Rectangle()
                                .fill(Color(hex: 0xF25C5C))
                                .frame(width: 1.5, height: 40)
                                .offset(x: CGFloat(playhead / secPerPt))
                        }
                        .frame(height: 40)
                    }
                    .padding(.vertical, 3)
                }

                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func blockView(_ act: TimelineAction) -> some View {
        let selected = selectedAction?.id == act.id
        return Button {
            selectedAction = act
        } label: {
            HStack(spacing: 3) {
                Text(act.targetName)
                    .font(.system(size: 10))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(Int(act.startTime))")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(selected ? Theme.accent : Color(hex: 0x4A7CC7))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: 播放控制

    private func togglePlay(_ program: Program) {
        if isPlaying {
            stopTimer()
            return
        }
        state.playProgram(program)
        isPlaying = true
        playhead = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
            playhead += 0.2
            if playhead >= program.duration {
                playhead = program.duration
                stopTimer()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        isPlaying = false
    }

    private func updateAction(_ act: TimelineAction, change: (inout TimelineAction) -> Void) {
        guard let pi = state.programs.firstIndex(where: { $0.name == state.currentProgramName }),
              let ai = state.programs[pi].actions.firstIndex(where: { $0.id == act.id }) else { return }
        change(&state.programs[pi].actions[ai])
        selectedAction = state.programs[pi].actions[ai]
    }

    private func deleteAction(_ act: TimelineAction) {
        guard let pi = state.programs.firstIndex(where: { $0.name == state.currentProgramName }) else { return }
        state.programs[pi].actions.removeAll { $0.id == act.id }
        selectedAction = nil
    }

    private func timeText(_ s: Double) -> String {
        let total = Int(s)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
