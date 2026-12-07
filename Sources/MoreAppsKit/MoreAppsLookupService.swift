import Foundation

/// iTunes Lookup 的在线查询。
///
/// 一个请求拿回账号下全部作品，名称、图标、链接都由 Apple 返回，
/// 所以新增 App 只需要上架，不需要改这个库、也不需要改调用方。
enum MoreAppsLookupService {

    struct LookupFailure: Error {
        let underlying: String
    }

    static func fetch(configuration: MoreAppsConfiguration) async throws -> [MoreAppsItem] {
        // `artistId=` 在部分商店会返回空列表，`id=<artistId>&entity=software` 更稳，
        // 两条都试一遍，谁先拿到软件条目就用谁。
        for url in candidateURLs(configuration: configuration) {
            if let items = try? await request(url: url, configuration: configuration), !items.isEmpty {
                return items
            }
        }
        throw LookupFailure(underlying: "lookup returned no software entries")
    }

    private static func candidateURLs(configuration: MoreAppsConfiguration) -> [URL] {
        let preferred = configuration.countryCode ?? Locale.current.region?.identifier ?? "cn"
        // 有些作品只在部分商店可查；首选地区查不到时退回 cn，再退回 us。
        let countries = [preferred, "cn", "us"].reduce(into: [String]()) { result, country in
            if !result.contains(country) { result.append(country) }
        }
        // 请求始终取全量：limit 是「展示几个」，若用它限制请求，
        // 作品数超过 limit 时被截掉的可能正是该显示的那几个。
        let limit = 200

        let patterns: [(String, String)] = [
            ("id", "software"),
            ("artistId", "software")
        ]

        return countries.flatMap { country in
            patterns.compactMap { key, entity -> URL? in
                var components = URLComponents()
                components.scheme = "https"
                components.host = "itunes.apple.com"
                components.path = "/lookup"
                components.queryItems = [
                    URLQueryItem(name: key, value: configuration.artistID),
                    URLQueryItem(name: "entity", value: entity),
                    URLQueryItem(name: "country", value: country),
                    URLQueryItem(name: "limit", value: String(limit))
                ]
                return components.url
            }
        }
    }

    private static func request(url: URL, configuration: MoreAppsConfiguration) async throws -> [MoreAppsItem] {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw LookupFailure(underlying: "bad status code")
        }

        let envelope = try JSONDecoder().decode(LookupEnvelope.self, from: data)
        return buildItems(from: envelope.results)
    }

    // MARK: - 解析与过滤

    private static func buildItems(from entries: [LookupEntry]) -> [MoreAppsItem] {
        let currentOS = ProcessInfo.processInfo.operatingSystemVersion
        let firstReleaseDates = releaseDates(entries: entries, keyPath: \.releaseDate)
        let updateDates = releaseDates(entries: entries, keyPath: \.currentVersionReleaseDate)

        let items: [MoreAppsItem] = entries.compactMap { entry in
            // Mac App、iPod 软件等 `kind` 不是 software 的一律跳过。
            guard entry.kind == "software",
                  let trackID = entry.trackId,
                  let bundleID = entry.bundleId,
                  let name = entry.trackName,
                  let storeURLString = entry.trackViewUrl,
                  let storeURL = URL(string: storeURLString)
            else { return nil }

            let idString = String(trackID)
            guard isSupported(minimumOSVersion: entry.minimumOsVersion, current: currentOS) else {
                return nil
            }

            return MoreAppsItem(
                appStoreID: idString,
                bundleID: bundleID,
                name: name,
                subtitle: nil,
                iconURL: entry.artworkUrl512.flatMap(iconURL(for:)),
                storeURL: storeURL,
                genre: entry.primaryGenreName,
                releaseTimestamp: firstReleaseDates[idString]?.timeIntervalSince1970,
                updatedTimestamp: updateDates[idString]?.timeIntervalSince1970
            )
        }

        // 排序和副标题都放到展示时做（MoreAppsSanitizer），缓存里只存原始数据，
        // 改配置文件后重启 App 就能立刻生效，不用等缓存过期。
        return items
    }

    /// 列表里图标只有 54pt（@3x 162px），512 的原图纯属浪费流量。
    private static func iconURL(for raw: String) -> URL? {
        URL(string: raw.replacingOccurrences(of: "512x512bb", with: "200x200bb"))
    }

    private static func isSupported(minimumOSVersion: String?, current: OperatingSystemVersion) -> Bool {
        guard let minimumOSVersion else { return true }
        let parts = minimumOSVersion.split(separator: ".").compactMap { Int($0) }
        guard let major = parts.first else { return true }
        let minor = parts.count > 1 ? parts[1] : 0

        if major != current.majorVersion { return major < current.majorVersion }
        return minor <= current.minorVersion
    }

    private static func releaseDates(
        entries: [LookupEntry],
        keyPath: KeyPath<LookupEntry, String?>
    ) -> [String: Date] {
        // Apple 的 releaseDate 带不带毫秒不固定，两种格式都要试；
        // 只用带毫秒的那种会把 2020-02-28T00:00:00Z 这种全部解析成 nil。
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]

        var result: [String: Date] = [:]
        for entry in entries {
            guard let trackID = entry.trackId, let raw = entry[keyPath: keyPath] else { continue }
            if let date = withFraction.date(from: raw) ?? plain.date(from: raw) {
                result[String(trackID)] = date
            }
        }
        return result
    }
}

// MARK: - 原始响应

private struct LookupEnvelope: Decodable {
    let results: [LookupEntry]
}

private struct LookupEntry: Decodable {
    let kind: String?
    let trackId: Int?
    let bundleId: String?
    let trackName: String?
    let trackViewUrl: String?
    let artworkUrl512: String?
    let minimumOsVersion: String?
    let releaseDate: String?
    let currentVersionReleaseDate: String?
    let primaryGenreName: String?
}