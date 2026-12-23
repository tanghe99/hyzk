import SwiftUI

/// 灯光秀（底部 tab 4）：节目列表 + 播放进度 + 波形
struct LightShowView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter
    @State private var shows: [LightShowItem] = LightShowItem.presets()
    @State private var playingId: UUID?
    @State private var progress: Double = 0

    var body: some View {
        ContentPanel(title: "灯光秀") {
            AnyView(
                HStack(spacing: 8) {
                    if let pid = playingId,
                       let item = shows.first(where: { $0.id == pid }) {
                        Text("正在播放：\(item.name)")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.accent)
                    }
                    Button {
                        shows.append(LightShowItem(name: "灯光秀 \(shows.count + 1)", duration: 120))
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                    }
                }
            )
        } content: {
            VStack(spacing: 0) {
                // 波形进度
                WaveformBar(progress: progress, active: playingId != nil)
                    .frame(height: 54)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(shows) { item in
                            showRow(item)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    private func showRow(_ item: LightShowItem) -> some View {
        let isPlaying = playingId == item.id
        return HStack(spacing: 10) {
            Button {
                toggle(item)
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(isPlaying ? Theme.accent : Theme.text.opacity(0.85))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isPlaying ? Theme.accent : Theme.text)
                Text("时长 \(item.duration) 秒 · \(item.cues) 步")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
            }
            Spacer()

            Image(systemName: "waveform.path.ecg")
                .foregroundStyle(isPlaying ? Theme.accent : Theme.textDim.opacity(0.6))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
        .contentShape(Rectangle())
        .onTapGesture { toggle(item) }
    }

    private func toggle(_ item: LightShowItem) {
        if playingId == item.id {
            playingId = nil
            progress = 0
        } else {
            playingId = item.id
            progress = 0.15
            // 对应 window.MIDI.playCue：向控台发送灯光秀播放指令
            if let venue = state.currentVenue {
                UDPService.shared.send("show \(item.name)", to: venue.ip, port: 23902)
            }
        }
    }
}

struct LightShowItem: Identifiable {
    let id = UUID()
    var name: String
    var duration: Int
    var cues: Int = 12

    static func presets() -> [LightShowItem] {
        [
            LightShowItem(name: "婚礼开场灯光秀", duration: 180, cues: 24),
            LightShowItem(name: "新人入场追光", duration: 90, cues: 8),
            LightShowItem(name: "敬酒氛围", duration: 240, cues: 16),
        ]
    }
}

/// 简易波形可视化（播放时高亮已播放部分）
struct WaveformBar: View {
    let progress: Double
    let active: Bool

    var body: some View {
        GeometryReader { geo in
            let bars = 72
            let w = geo.size.width / CGFloat(bars)
            HStack(spacing: 1) {
                ForEach(0..<bars, id: \.self) { i in
                    let ratio = Double(i) / Double(bars)
                    let h = geo.size.height * (0.22 + 0.72 * abs(sin(Double(i) * 0.55)))
                    RoundedRectangle(cornerRadius: 1)
                        .fill(ratio <= progress && active
                              ? Theme.accent
                              : Theme.textDim.opacity(0.3))
                        .frame(width: max(1, w - 1), height: h)
                        .frame(height: geo.size.height, alignment: .center)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.panel))
    }
}
