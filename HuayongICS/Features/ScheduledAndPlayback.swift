import SwiftUI

/// 定时任务页面（对应 /scheduledTasks /scheduledTasks/taken）
struct ScheduledTasksView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var showCreate = false

    var body: some View {
        List {
            ForEach(state.scheduledTasks) { task in
                HStack {
                    VStack(alignment: .leading) {
                        Text(task.name).font(.headline)
                        Text("\(task.startTime.formatted(date: .omitted, time: .shortened)) - \(task.endTime.formatted(date: .omitted, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { task.enabled },
                        set: { v in
                            if let idx = state.scheduledTasks.firstIndex(where: { $0.id == task.id }) {
                                state.scheduledTasks[idx].enabled = v
                                state.saveTasks()
                            }
                        }
                    )).labelsHidden()
                }
                .contextMenu {
                    Button(locale.t("common.delete"), role: .destructive) {
                        state.scheduledTasks.removeAll { $0.id == task.id }
                        state.saveTasks()
                    }
                }
            }
            if state.scheduledTasks.isEmpty {
                EmptyStateView(text: locale.t("common.empty"), icon: "calendar")
            }
        }
        .toolbar {
            Button { showCreate = true } label: { Image(systemName: "plus") }
        }
        .sheet(isPresented: $showCreate) { TaskCreateView() }
        .navTitle("scheduled.title")
        .navigationTitle(locale.t("scheduled.title"))
    }
}

struct TaskCreateView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    @StateObject private var locale = LocaleManager.shared
    @State private var name = ""
    @State private var start = Date.now
    @State private var end = Date.now.addingTimeInterval(3600)

    var body: some View {
        NavigationStack {
            Form {
                TextField("任务名称", text: $name)
                DatePicker("开始时间", selection: $start)
                DatePicker("结束时间", selection: $end, in: start...)
            }
            .navigationTitle(locale.t("scheduled.title") + " 创建")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard !name.isEmpty else { return }
                        state.scheduledTasks.append(ScheduledTask(
                            name: name, startTime: start, endTime: end,
                            enabled: true, items: []
                        ))
                        state.saveTasks()
                        dismiss()
                    }
                }
            }
        }
    }
}

/// 播放控制页面（对应 /playback /playback/Hcontrol）
struct PlaybackView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var isPlaying = false

    var body: some View {
        VStack(spacing: 20) {
            // 播放控制
            HStack {
                Image(systemName: "backward.fill").font(.title2)
                    .onTapGesture { }
                Button {
                    isPlaying.toggle()
                    sendPlayback(isPlaying ? "play" : "stop")
                } label: {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 56))
                }
                Image(systemName: "forward.fill").font(.title2)
            }
            .padding(.vertical, 20)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.gray.opacity(0.15)))

            // 当前播放
            VStack(spacing: 8) {
                Text(isPlaying ? "播放中" : "待机")
                    .font(.title3).foregroundStyle(isPlaying ? .green : .gray)
                Text("播放的灯光 · 播放的视频 · 播放的音乐")
                    .font(.caption).foregroundStyle(.secondary)
            }

            List {
                Section("播放队列") {
                    ForEach(state.playlists) { item in
                        Label(item.name, systemImage: iconFor(item.kind))
                    }
                }
            }
        }
        .navTitle("playback.title")
        .navigationTitle(locale.t("playback.title"))
    }

    private func iconFor(_ kind: PlayItem.Kind) -> String {
        switch kind {
        case .music: return "music.note"
        case .video: return "video"
        case .picture: return "photo"
        case .audio: return "waveform"
        }
    }

    private func sendPlayback(_ cmd: String) {
        guard let venue = state.currentVenue else { return }
        UDPService.shared.send("playback \(cmd)", to: venue.ip, port: 23902)
    }
}

/// 转写播放页面（对应 /transcribePlay /transcribePlay/transcribe）
struct TranscribeView: View {
    @StateObject private var locale = LocaleManager.shared
    @State private var transcript = ""
    @State private var isTranscribing = false

    var body: some View {
        VStack(spacing: 16) {
            Button {
                isTranscribing.toggle()
            } label: {
                Image(systemName: isTranscribing ? "stop.circle.fill" : "mic.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(isTranscribing ? .red : .blue)
            }
            .padding(.top, 20)

            Text(isTranscribing ? "转写中..." : "点击开始转写播放")
                .font(.title3).foregroundStyle(isTranscribing ? Color.red : Color.secondary)

            ScrollView {
                Text(transcript.isEmpty ? "（转写内容将显示在这里）" : transcript)
                    .font(.body)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.15)))
            .frame(height: 300)
        }
        .padding()
        .navTitle("transcribe.title")
        .navigationTitle(locale.t("transcribe.title"))
    }
}
