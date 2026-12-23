import Foundation
import Darwin

/// UDP 指令发送服务。
/// 对应 Android `MainActivity.sendUdp / toggleUDP`（java.net.DatagramSocket）。
/// 用 POSIX socket 实现，兼容 iOS/macOS CI 构建。
final class UDPService {
    static let shared = UDPService()

    private var socketFD: Int32 = -1

    private init() { openSocket() }

    private func openSocket() {
        if socketFD >= 0 { close(socketFD) }
        socketFD = socket(AF_INET, SOCK_DGRAM, 0)
        guard socketFD >= 0 else { return }
        var opt: Int32 = 1
        setsockopt(socketFD, SOL_SOCKET, SO_REUSEADDR, &opt, socklen_t(MemoryLayout<Int32>.size))
        // 开启广播
        var broadcast: Int32 = 1
        setsockopt(socketFD, SOL_SOCKET, SO_BROADCAST, &broadcast, socklen_t(MemoryLayout<Int32>.size))
    }

    /// 发送原始指令字符串（如 "20 15 10 29 01 02 50"）
    @discardableResult
    func send(_ command: String, to host: String, port: Int) -> Bool {
        let data = command.data(using: .utf8) ?? Data()
        return send(data, to: host, port: port)
    }

    /// 发送十六进制字节指令
    @discardableResult
    func sendHex(_ hex: String, to host: String, port: Int) -> Bool {
        let bytes = Self.hexToBytes(hex)
        return send(Data(bytes), to: host, port: port)
    }

    @discardableResult
    func send(_ data: Data, to host: String, port: Int) -> Bool {
        if socketFD < 0 { openSocket() }
        guard socketFD >= 0 else { return false }

        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(truncatingIfNeeded: port)).bigEndian

        let ipOk = host.withCString { cstr in
            inet_pton(AF_INET, cstr, &addr.sin_addr) == 1
        }
        if !ipOk {
            // 域名解析
            guard let resolved = resolveHost(host) else { return false }
            addr.sin_addr = resolved
        }

        return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Bool in
            guard let base = raw.baseAddress else { return false }
            let sent = withUnsafePointer(to: &addr) { aPtr in
                aPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sPtr in
                    sendto(socketFD, base, raw.count, 0, sPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            return sent >= 0
        }
    }

    /// 把 "20 15 10 29 01 02 50" 转成字节数组
    static func hexToBytes(_ hex: String) -> [UInt8] {
        let parts = hex.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" || $0 == "," })
        return parts.compactMap { UInt8(String($0), radix: 16) }
    }

    private func resolveHost(_ host: String) -> in_addr? {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_DGRAM
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &res) == 0, let first = res else { return nil }
        defer { freeaddrinfo(res) }
        let addr = first.pointee.ai_addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
        return addr
    }
}
