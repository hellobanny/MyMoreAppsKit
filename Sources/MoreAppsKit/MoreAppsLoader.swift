import Foundation
import os

/// 三级取数：内存/磁盘缓存 → 在线查询 → 随包兜底快照。
///
/// 任何一级失败都静默降级，界面上永远有内容，不会出现空白或一直转圈。
enum MoreAppsLoader {

    private static let logger = Logger(subsystem: "MoreAppsKit", category: "cache")

    static func load(configuration: MoreAppsConfiguration) async -> [MoreAppsItem] {
        // 缓存写的是原始列表，读出来要重新过滤（当前 App 可能变过、排除名单也可能变过）。
        if let cached = MoreAppsCache.read(), isFresh(cached, lifetime: configuration.cacheLifetime) {
            return MoreAppsSanitizer.apply(cached.items, configuration: configuration)
        }

        do {
            let items = try await MoreAppsLookupService.fetch(configuration: configuration)
            if !items.isEmpty {
                MoreAppsCache.write(items)
                return MoreAppsSanitizer.apply(items, configuration: configuration)
            }
        } catch {
            logger.debug("lookup failed: \(String(describing: error))")
        }

        // 在线失败：旧缓存也比空列表强。
        if let cached = MoreAppsCache.read(), !cached.items.isEmpty {
            return MoreAppsSanitizer.apply(cached.items, configuration: configuration)
        }

        return MoreAppsSanitizer.apply(MoreAppsFallback.items(), configuration: configuration)
    }

    private static func isFresh(_ cached: MoreAppsCache.Payload, lifetime: TimeInterval) -> Bool {
        guard !cached.items.isEmpty else { return false }
        // 字段结构变过（比如加了更新时间）时旧缓存不再可信，直接重拉。
        guard cached.version == MoreAppsCache.Payload.currentVersion else { return false }
        return Date().timeIntervalSince(cached.fetchedAt) < lifetime
    }
}

// MARK: - 磁盘缓存

enum MoreAppsCache {

    struct Payload: Codable {
        /// 缓存字段结构版本。改动 `MoreAppsItem` 的字段时加一，旧缓存自动作废。
        static let currentVersion = 1

        var version: Int?
        let fetchedAt: Date
        let items: [MoreAppsItem]
    }

    private static var fileURL: URL? {
        guard let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = directory.appendingPathComponent("MoreAppsKit", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("moreapps.json")
    }

    static func read() -> Payload? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    static func write(_ items: [MoreAppsItem]) {
        guard let fileURL else { return }
        let payload = Payload(version: Payload.currentVersion, fetchedAt: Date(), items: items)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

// MARK: - 随包兜底

enum MoreAppsFallback {

    private struct File: Decodable {
        let items: [MoreAppsItem]
    }

    static func items() -> [MoreAppsItem] {
        guard let url = Bundle.module.url(forResource: "moreapps-fallback", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else { return [] }
        return file.items
    }
}