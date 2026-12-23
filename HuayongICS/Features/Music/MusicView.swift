import SwiftUI

/// 音乐播放（底部 tab 5）：播放器 + 曲目列表
struct MusicView: View {
    @EnvironmentObject var state: AppState
    @State private var playing: PlayItem?
    @State private var progress: Double = 0.3
    @State private var isPlaying = false

    private var items: [PlayItem] { state.playlists.filter { $0.kind == .music } }

    var body: some View {
        ContentPanel(title: "音乐播放") {
            AnyView(
                Button {
                    state.playlists.append(
                        PlayItem(kind: .music, name: "音乐 \(state.playlists.count + 1)", path: "")
                    )
                    state.savePlaylists()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                }
            )
        } content: {
            HStack(spacing: 14) {
                // 左：播放器
                VStack(spacing: 12) {
                    ZStack {
                        Circle().fill(Theme.accent.opacity(0.12))
                        Circle().stroke(Theme.accent.opacity(0.25), lineWidth: 1)
                        Image(systemName: "music.note")
                            .font(.system(size: 42))
                            .foregroundStyle(Theme.accent)
                    }
                    .frame(width: 118, height: 118)

                    Text(playing?.name ?? "未选择曲目")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)

                    HStack(spacing: 22) {
                        Button { isPlaying = false } label: {
                            Image(systemName: "backward.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(Theme.text.opacity(0.85))
                        }
                        Button { isPlaying.toggle() } label: {
                            Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 46))
                                .foregroundStyle(Theme.accent)
                        }
                        Button { isPlaying = false } label: {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(Theme.text.opacity(0.85))
                        }
                    }
                    .buttonStyle(.plain)

                    Slider(value: $progress, in: 0...1).tint(Theme.accent)
                }
                .padding(16)
                .frame(width: 240)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.panel))

                // 右：曲目列表
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            HStack(spacing: 10) {
                                Image(systemName: "music.note")
                                    .font(.system(size: 13))
                                    .foregroundStyle(
                                        playing?.id == item.id ? Theme.accent : Theme.textDim
                                    )
                                Text(item.name)
                                    .font(.system(size: 13))
                                    .foregroundStyle(
                                        playing?.id == item.id ? Theme.accent : Theme.text
                                    )
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    playing = item
                                    isPlaying = true
                                } label: {
                                    Text("播放")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.accent)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Theme.panel))
                        }
                        if items.isEmpty {
                            EmptyPanel(text: "暂无曲目")
                                .frame(height: 160)
                        }
                    }
                }
            }
            .padding(14)
        }
    }
}
