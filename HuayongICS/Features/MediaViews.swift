import SwiftUI

/// 视频播放（底部 tab 6）：预览区 + 视频列表
struct VideoView: View {
    @EnvironmentObject var state: AppState
    @State private var playing: PlayItem?

    private var items: [PlayItem] { state.playlists.filter { $0.kind == .video } }

    var body: some View {
        ContentPanel(title: "视频播放") {
            AnyView(
                Button {
                    state.playlists.append(
                        PlayItem(kind: .video, name: "视频 \(state.playlists.count + 1)", path: "")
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
                // 左：预览区
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Color.black)
                    if let p = playing {
                        VStack(spacing: 8) {
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 46))
                                .foregroundStyle(Theme.text.opacity(0.75))
                            Text(p.name)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.text.opacity(0.9))
                        }
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "film")
                                .font(.system(size: 40))
                                .foregroundStyle(Theme.textDim)
                            Text("选择右侧视频播放")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textDim)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // 右：视频列表
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            HStack(spacing: 10) {
                                Image(systemName: "film")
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
                                    if let venue = state.currentVenue {
                                        UDPService.shared.send("video \(item.name)",
                                                               to: venue.ip, port: 23902)
                                    }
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
                            EmptyPanel(text: "暂无视频")
                                .frame(height: 160)
                        }
                    }
                }
                .frame(width: 240)
            }
            .padding(14)
        }
    }
}

/// 图片播放（左侧「场地管理」等入口可跳转，保留原功能）
struct PictureView: View {
    @EnvironmentObject var state: AppState
    @State private var playing: PlayItem?

    private var items: [PlayItem] { state.playlists.filter { $0.kind == .picture } }

    var body: some View {
        ContentPanel(title: "图片播放") {
            AnyView(
                Button {
                    state.playlists.append(
                        PlayItem(kind: .picture, name: "图片 \(state.playlists.count + 1)", path: "")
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
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                    ForEach(items) { item in
                        Button { playing = item } label: {
                            VStack(spacing: 6) {
                                Image(systemName: "photo")
                                    .font(.system(size: 26))
                                    .foregroundStyle(playing?.id == item.id ? Theme.accent : Theme.textDim)
                                Text(item.name)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.text)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, minHeight: 80)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
        }
    }
}

/// 音频播放
struct AudioView: View {
    @EnvironmentObject var state: AppState
    @State private var playing: PlayItem?

    private var items: [PlayItem] { state.playlists.filter { $0.kind == .audio } }

    var body: some View {
        ContentPanel(title: "音频播放") {
            AnyView(
                Button {
                    state.playlists.append(
                        PlayItem(kind: .audio, name: "音频 \(state.playlists.count + 1)", path: "")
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
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.system(size: 30))
                        .foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(playing?.name ?? "未播放")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.text)
                        Text(playing == nil ? "待机" : "播放中")
                            .font(.system(size: 11))
                            .foregroundStyle(playing == nil ? Theme.textDim : Theme.accent)
                    }
                    Spacer()
                    Button {
                        playing = playing == nil ? items.first : nil
                    } label: {
                        Text(playing == nil ? "播放" : "暂停")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))

                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            HStack(spacing: 10) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.textDim)
                                Text(item.name)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.text)
                                Spacer()
                                Button("播放") { playing = item }
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.accent)
                                    .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Theme.panel))
                        }
                        if items.isEmpty {
                            EmptyPanel(text: "暂无音频").frame(height: 140)
                        }
                    }
                }
            }
            .padding(14)
        }
    }
}
