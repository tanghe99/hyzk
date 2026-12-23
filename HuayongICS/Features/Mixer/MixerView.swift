import SwiftUI

/// 混音器页面（对应 /mixer /mixer/MainInterface /mixer/MainInterface2）
/// 对应前端 window.MIDI.playPush / pushMute / playUSB 推子控制。
struct MixerView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var locale = LocaleManager.shared

    @State private var channels: [Channel] = Channel.mixers(32)
    @State private var masterLevel: Float = 0.8
    @State private var usbMode: Int = 0

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(channels.indices, id: \.self) { idx in
                    mixerChannel(channels[idx], index: idx)
                }
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                HStack {
                    Text("USB").font(.caption)
                    ForEach(0..<5) { m in
                        Button("\(m)") {
                            usbMode = m
                            MIDIBridge.shared.playUSB(m)
                        }
                        .buttonStyle(.bordered)
                        .tint(usbMode == m ? .blue : .gray)
                    }
                }
                HStack {
                    Text("MASTER").font(.caption)
                    Slider(value: $masterLevel, in: 0...1)
                        .onChange(of: masterLevel) { v in
                            MIDIBridge.shared.playPush(0, v)
                        }
                }
            }
            .padding()
            .background(.thinMaterial)
        }
        .navTitle("mixer.title")
        .navigationTitle(locale.t("mixer.title"))
    }

    private func mixerChannel(_ ch: Channel, index: Int) -> some View {
        VStack(spacing: 8) {
            Button {
                MIDIBridge.shared.pushMute(index, channels[index].muted ? 0 : 1)
                channels[index].muted.toggle()
            } label: {
                Image(systemName: channels[index].muted ? "speaker.slash" : "speaker.wave.2")
                    .foregroundStyle(channels[index].muted ? Color.red : Color.primary)
            }
            .frame(height: 36)

            Slider(value: Binding(
                get: { channels[index].level },
                set: { v in
                    channels[index].level = v
                    MIDIBridge.shared.playPush(index + 1, v)
                }
            ), in: 0...1)
            .rotationEffect(.degrees(-90))
            .frame(width: 60, height: 220)

            Text("\(index + 1)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.12)))
    }
}

struct Channel {
    var level: Float
    var muted: Bool
    static func mixers(_ n: Int) -> [Channel] {
        (0..<n).map { _ in Channel(level: 0.7, muted: false) }
    }
}
