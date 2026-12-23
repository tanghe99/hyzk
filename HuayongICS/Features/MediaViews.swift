import SwiftUI

/// 视频播放页面（对应 /video /video/play）
struct VideoView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var playing: PlayItem?

    var body: some View {
        VStack {
            ZStack {
                Rectangle().fill(Color.black)
                if playing != nil {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    VStack {
                        Image(systemName: "video").font(.system(size: 50)).foregroundStyle(.gray)
                        Text(locale.t("video.title")).foregroundStyle(.gray)
                    }
                }
            }
            .frame(height: 260)
            .cornerRadius(12)
            .padding()

            List {
                ForEach(state.playlists.filter { $0.kind == .video }) { item in
                    HStack {
                        Image(systemName: "video").foregroundStyle(.purple)
                        Text(item.name)
                        Spacer()
                        Button("播放") { playing = item }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
        }
        .toolbar {
            Button {
                state.playlists.append(PlayItem(kind: .video, name: "视频 \(state.playlists.count + 1)", path: ""))
                state.savePlaylists()
            } label: { Image(systemName: "plus") }
        }
        .navTitle("video.title")
        .navigationTitle(locale.t("video.title"))
    }
}

/// 图片播放页面（对应 /picture /picture/play）
struct PictureView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var playing: PlayItem?

    var body: some View {
        VStack {
            ZStack {
                Rectangle().fill(Color.black.opacity(0.2))
                if playing != nil {
                    Image(systemName: "photo.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    Text(locale.t("picture.title")).foregroundStyle(.gray)
                }
            }
            .frame(height: 260)
            .cornerRadius(12)
            .padding()

            List {
                ForEach(state.playlists.filter { $0.kind == .picture }) { item in
                    HStack {
                        Image(systemName: "photo").foregroundStyle(.green)
                        Text(item.name)
                        Spacer()
                        Button("播放") { playing = item }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
        }
        .toolbar {
            Button {
                state.playlists.append(PlayItem(kind: .picture, name: "图片 \(state.playlists.count + 1)", path: ""))
                state.savePlaylists()
            } label: { Image(systemName: "plus") }
        }
        .navTitle("picture.title")
    }
}

/// 音频播放页面（对应 /audio /audio/play）
struct AudioView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared
    @State private var playing: PlayItem?

    var body: some View {
        VStack {
            HStack {
                Image(systemName: "waveform").font(.system(size: 40)).foregroundStyle(.orange)
                VStack(alignment: .leading) {
                    Text(playing?.name ?? locale.t("audio.title")).font(.headline)
                    Text(playing == nil ? "未播放" : "播放中").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(playing == nil ? "播放" : "暂停") {
                    if playing == nil {
                        playing = state.playlists.first { $0.kind == .audio }
                    } else {
                        playing = nil
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.15)))
            .padding()

            List {
                ForEach(state.playlists.filter { $0.kind == .audio }) { item in
                    HStack {
                        Image(systemName: "waveform").foregroundStyle(.orange)
                        Text(item.name)
                        Spacer()
                        Button("播放") { playing = item }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
        }
        .toolbar {
            Button {
                state.playlists.append(PlayItem(kind: .audio, name: "音频 \(state.playlists.count + 1)", path: ""))
                state.savePlaylists()
            } label: { Image(systemName: "plus") }
        }
        .navTitle("audio.title")
    }
}
