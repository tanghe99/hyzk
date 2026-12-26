import SwiftUI

/// 隐藏调试页：连点顶栏场地名 5 次打开。
///
/// 用途：现场排查控制台数据格式（尤其是 `arrallIndex` 推子顺序），
/// 不需要电脑抓包，直接在 App 里看原始返回值。
struct DebugConsoleView: View {
    @ObservedObject private var ws = WSService.shared
    @Environment(\.dismiss) private var dismiss

    @State private var customKey = "arrallIndex"
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {

                    // 连接状态
                    section("连接状态") {
                        kv("状态", ws.connected ? "已连接" : (ws.connecting ? "连接中" : "未连接"))
                        kv("当前主机", ws.currentHost.isEmpty ? "—" : ws.currentHost)
                        kv("错误", ws.lastError.isEmpty ? "—" : ws.lastError)
                    }

                    // arrallIndex 原始值
                    section("arrallIndex（推子顺序）") {
                        Text(ws.arrallIndexRaw.isEmpty ? "(未收到)" : ws.arrallIndexRaw)
                            .font(.system(size: 15, design: .monospaced))
                            .foregroundStyle(ws.arrallIndexRaw.isEmpty ? Theme.textDim : Theme.accent)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panelDeep))

                        kv("解析结果", ws.arrallIndex.isEmpty
                           ? "空（未解析出数组）"
                           : ws.arrallIndex.map { String($0) }.joined(separator: ", "))

                        kv("实际生效", ws.arrallIndex.isEmpty
                           ? "照片兜底表（\(ws.effectiveOrder.count) 项）"
                           : "控制台 arrallIndex")

                        kv("生效顺序", ws.effectiveOrder.map { String($0) }.joined(separator: ", "))
                    }

                    // 卡片顺序对照
                    section("卡片实际显示顺序") {
                        if ws.cues.isEmpty {
                            Text("(无程序块)")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textDim)
                        } else {
                            Text(ws.cues.map { "#\($0.no)" }.joined(separator: "  →  "))
                                .font(.system(size: 15, design: .monospaced))
                                .foregroundStyle(Theme.text)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panelDeep))

                            Text("共 \(ws.cues.count) 个程序块")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textDim)
                        }
                    }

                    // 最近收到的原始消息
                    section("最近收到的数据") {
                        if ws.debugLog.isEmpty {
                            Text("(暂无)")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textDim)
                        } else {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(Array(ws.debugLog.enumerated().reversed()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(Theme.text.opacity(0.9))
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panelDeep))
                        }
                    }

                    // 手动读任意键
                    section("手动读取 webdata") {
                        HStack(spacing: 8) {
                            TextField("键名，如 arrallIndex", text: $customKey)
                                .textFieldStyle(.roundedBorder)
                            Button("读取") {
                                ws.debugReadWebdata(customKey)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.accent))
                            .foregroundStyle(.black)
                        }
                        Text("可选：arrallIndex / HideDisplayData / followSpot / getlanguageIndex / IPData")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textDim)
                    }
                }
                .padding(20)
            }
            .background(Theme.bg)
            .navigationTitle("调试信息")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("重新读取") {
                        ws.debugRefetch()
                        ws.debugReadWebdata("arrallIndex")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(copied ? "已复制" : "复制全部") {
                        #if os(iOS)
                        UIPasteboard.general.string = report
                        #endif
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    }
                }
            }
        }
    }

    /// 一键复制用的文本报告（方便贴给我）
    private var report: String {
        var s = "=== 华用智控 调试报告 ===\n"
        s += "连接: \(ws.connected ? "已连接" : "未连接")  主机: \(ws.currentHost)\n"
        s += "arrallIndex 原始: \(ws.arrallIndexRaw.isEmpty ? "(未收到)" : ws.arrallIndexRaw)\n"
        s += "arrallIndex 解析: \(ws.arrallIndex.map { String($0) }.joined(separator: ","))\n"
        s += "实际生效顺序: \(ws.effectiveOrder.map { String($0) }.joined(separator: ","))\n"
        s += "卡片顺序: \(ws.cues.map { "#\($0.no)" }.joined(separator: " → "))\n"
        s += "\n--- 最近数据 ---\n"
        s += ws.debugLog.joined(separator: "\n")
        return s
    }

    private func section<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.accent)
            content()
        }
    }

    private func kv(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(k)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textDim)
                .frame(width: 70, alignment: .leading)
            Text(v)
                .font(.system(size: 13))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }
}
