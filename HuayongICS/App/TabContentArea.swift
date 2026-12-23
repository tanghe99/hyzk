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

/// 无标题 / 无 header 的简化容器
extension ContentPanel where Header == EmptyView {
    init(title: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, header: { EmptyView() }, content: content)
    }
}

/// 按底部 tab 渲染内容区
struct TabContentArea: View {
    let tab: BottomTab

    var body: some View {
        switch tab {
        case .scene:
            SceneView()
        case .electrical:
            ElectricalControlView()
        case .lights:
            LightsView()
        case .lightShow:
            LightShowView()
        case .music:
            MusicView()
        case .video:
            VideoView()
        }
    }
}
