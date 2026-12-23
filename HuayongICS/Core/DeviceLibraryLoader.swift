import Foundation

/// 设备库加载器：加载 assets/dist/json/DeviceLibrary.json（77 种设备）
enum DeviceLibraryLoader {
    static func load() -> DeviceLibrary {
        // 优先从 Bundle 资源加载（1:1 复刻原始 77 种设备）
        if let url = Bundle.main.url(forResource: "DeviceLibrary", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let lib = try? JSONDecoder().decode(DeviceLibrary.self, from: data) {
            return lib
        }
        // 内置兜底（华用智能云电箱 HCS-0830A，UDP 23902）
        return builtin()
    }

    private static func builtin() -> DeviceLibrary {
        var lib = DeviceLibrary()
        lib.version = "1.0.3"
        lib.nextVersionNumber = 1

        let openMaster  = "20 15 10 29 01 02 50"
        let closeMaster = "20 15 10 29 01 03 50"

        let mainSwitch = ControlSwitch(
            name: "总开关",
            arg: ControlArg(open: openMaster, close: closeMaster, port: 23902),
            state: false
        )

        let modes = (1...8).map { i -> ControlSwitch in
            let open  = "20 15 10 29 02 \(String(format: "%02d", i)) 01 50"
            let close = "20 15 10 29 02 \(String(format: "%02d", i)) 00 50"
            return ControlSwitch(
                name: "开关\(i)",
                arg: ControlArg(open: open, close: close, port: 23902),
                state: false
            )
        }

        let device = Device(
            name: "华用智能云电箱HCS-0830A(UDP)",
            type: "其他",
            act: .udp,
            mainswitch: mainSwitch,
            mode: modes
        )

        lib.devices["其他"] = [device]
        return lib
    }
}
