import SwiftUI

/// 控台主页（对应 /Console 控台连接页面 + /ConnectConsole 控台主页1）
struct ConsoleHomeView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter
    @StateObject private var locale = LocaleManager.shared

    @State private var host: String = ""
    @State private var password: String = ""
    @State private var autoConnect: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // 控台连接
                card {
                    Text(locale.t("console.mode"))
                        .font(.title2).bold()
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                }

                card {
                    VStack(spacing: 12) {
                        Text(locale.t("console.title"))
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        field(locale.t("console.host"), text: $host, secure: false)
                        field(locale.t("console.password"), text: $password, secure: true)

                        Toggle(isOn: $autoConnect) {
                            Text(locale.t("console.auto"))
                        }

                        if state.isConnected {
                            Button(locale.t("console.disconnect")) { state.disconnect() }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                                .frame(maxWidth: .infinity)
                        } else {
                            Button(locale.t("console.connect")) { connect() }
                                .buttonStyle(.borderedProminent)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }

                // 连接后主导航
                if state.isConnected {
                    HStack {
                        StatusChip(locale.t("state.connected"), .green, "checkmark.circle.fill")
                    }
                }
            }
            .padding()
        }
        .onAppear {
            host = state.currentVenue?.ip ?? ""
            password = state.currentVenue?.code ?? ""
        }
        .navTitle("console.title")
    }

    private func connect() {
        guard !host.isEmpty else { return }
        let venue = Venue(name: "默认控台", code: password, ip: host, serial: "")
        state.connect(to: venue)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.15)))
    }

    private func field(_ label: String, text: Binding<String>, secure: Bool) -> some View {
        HStack {
            Text(label).frame(width: 90, alignment: .leading)
            Group {
                if secure {
                    SecureField("", text: text)
                } else {
                    TextField("", text: text)
                }
            }
            .textFieldStyle(.roundedBorder)
        }
    }
}

/// 连接页面（对应 /connectPage）
struct ConnectPageView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var router: AppRouter
    @StateObject private var locale = LocaleManager.shared
    @State private var host = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(locale.t("console.title"))
                    .font(.title3).bold()
                    .padding(.top, 40)

                field(locale.t("console.host"), $host)
                field(locale.t("console.password"), $password)

                Button(locale.t("console.connect")) {
                    let venue = Venue(name: "控台", code: password, ip: host, serial: "")
                    state.connect(to: venue)
                    router.navigate(to: .console)
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
    }

    private func field(_ label: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 锁机页面（对应 /LockMachine）
struct LockMachineView: View {
    @StateObject private var locale = LocaleManager.shared
    @State private var code = ""
    @State private var unlocked = false

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: unlocked ? "lock.open" : "lock")
                .font(.system(size: 60))
                .foregroundStyle(unlocked ? .green : .gray)

            Text(unlocked ? "已解锁" : "设备已锁定")
                .font(.title2).bold()

            if !unlocked {
                SecureField("请输入解锁密码", text: $code)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)

                Button("解锁") { unlocked = !code.isEmpty }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .navTitle("console.mode")
    }
}
