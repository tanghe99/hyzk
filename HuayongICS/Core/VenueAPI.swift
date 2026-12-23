import Foundation

/// 场地云端 API（对应前端 https://www.hyzn2017.host 接口）
enum VenueAPI {
    static let baseURL = "https://www.hyzn2017.host"

    static func upload(venue: Venue) async throws -> Int {
        let url = URL(string: baseURL + "/packet/ics/all.json")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "name": venue.name,
            "code": venue.code,
            "ip": venue.ip,
            "serial": venue.serial,
            "control": venue.controlCategory,
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: req)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (obj?["code"] as? Int) ?? 0
    }

    static func fetchAll() async throws -> [Venue] {
        let url = URL(string: baseURL + "/packet/ics/all.json")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let list = obj?["data"] as? [[String: Any]] else { return [] }
        return list.compactMap { d in
            Venue(
                id: UUID(uuidString: d["id"] as? String ?? "") ?? UUID(),
                name: d["name"] as? String ?? "",
                code: d["code"] as? String ?? "",
                ip: d["ip"] as? String ?? "",
                serial: d["serial"] as? String ?? "",
                isShared: (d["shared"] as? Bool) ?? false
            )
        }
    }

    static func del(_ venue: Venue) async throws -> Int {
        let url = URL(string: baseURL + "/packet/ics/del/\(venue.id.uuidString)")!
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        let (data, _) = try await URLSession.shared.data(for: req)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (obj?["code"] as? Int) ?? 0
    }
}
