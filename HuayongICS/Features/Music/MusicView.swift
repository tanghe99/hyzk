import SwiftUI

/// 音乐播放页面（对应 /music /music/show）
struct MusicView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var playing: PlayItem?
    @State private var progress: Double = 0
    @State private var isPlaying = false

    var body: some View {
        VStack {
            // 播放器
            VStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.blue.opacity(0.15))
                    Image(systemName: "music.note")
                        .font(.system(size: 60))
                        .foregroundStyle(.blue)
                }
                .frame(width: 140, height: 140)

                Text(playing?.name ?? locale.t("music.title"))
                    .font(.title3).bold()

                HStack {
                    Image(systemName: "backward.fill")
                    Button { isPlaying.toggle() } label: {
                        Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 52))
                    }
                    Image(systemName: "forward.fill")
                }
                .font(.title2)

                Slider(value: $progress, in: 0...1)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.15)))

            // 播放列表
            List {
                ForEach(state.playlists.filter { $0.kind == .music }) { item in
                    HStack {
                        Image(systemName: "music.note").foregroundStyle(.blue)
                        Text(item.name)
                        Spacer()
                        Button("播放") { playing = item; isPlaying = true }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
        }
        .toolbar {
            Button { addItem() } label: { Image(systemName: "plus") }
        }
        .navTitle("music.title")
        .navigationTitle(locale.t("music.title"))
    }

    private func addItem() {
        let item = PlayItem(kind: .music, name: "音乐 \(state.playlists.count + 1)", path: "")
        state.playlists.append(item)
        state.savePlaylists()
    }
}
