import SwiftUI

/// 中间内容区（深色面板容器）
/// 用法：ContentPanel(title: "标题") { 右上角操作 } content: { 主体内容 }
struct ContentPanel<Header: View, Content: View>: View {
    var title: String?
    let header: Header
    let content: Content

    init(title: String? = nil,
         @ViewBuilder header: () -> Header,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.header = header()
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            if let title {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.text)
                    Spacer()
                    header
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.content))
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
    }
}

/// 无 header 的简化容器
extension ContentPanel where Header == EmptyView {
    init(title: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, header: { EmptyView() }, content: content)
    }
}

/// 按底部 tab 渲染内容区（10 个功能）
struct TabContentArea: View {
    let tab: BottomTab

    var body: some View {
        switch tab {
        case .scene:
            ResourceListView(kind: .scene)
        case .electrical:
            ElectricalControlView()
        case .lights:
            ResourceListView(kind: .light)
        case .lightShow:
            ResourceListView(kind: .lightShow)
        case .music:
            ResourceListView(kind: .music)
        case .video:
            ResourceListView(kind: .video)
        case .settings:
            SettingsView()
        case .scheduled:
            TaskListView()
        case .programs:
            ProgramListView()
        case .timeline:
            TimelineView()
        }
    }
}

/// 内容区空状态
struct EmptyPanel: View {
    let text: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 34))
                .foregroundStyle(Theme.textDim.opacity(0.6))
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textDim)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 30)
    }
}
