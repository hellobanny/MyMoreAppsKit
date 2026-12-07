import Foundation
import os

/// 包内 `moreapps-config.json`，用来在不改 Swift 代码的前提下调整列表。
///
/// 一份配置，所有接入本库的 App 共用，没有按 App 分叉的副本。
///
/// 改完这个文件重新编译即可，调用方 App 不用动。
struct MoreAppsPreferences: Decodable {

    enum SortMode: String, Decodable {
        case newest
        case oldest
    }

    var sortOrder: String?
    var pinnedBundleIDs: [String]?
    var excludedBundleIDs: [String]?
    var limit: Int?
    var cacheHours: Double?
    /// 每个 bundleID 既可以是字符串（所有语言通用），也可以是 `{ "zh-Hans": "...", "en": "..." }`。
    var subtitles: [String: SubtitleValue]?

    enum SubtitleValue: Decodable {
        case plain(String)
        case localized([String: String])

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let text = try? container.decode(String.self) {
                self = .plain(text)
            } else {
                self = .localized(try container.decode([String: String].self))
            }
        }
    }

    /// 通用文案（写成字符串的那些）。
    var plainSubtitles: [String: String] {
        (subtitles ?? [:]).compactMapValues { value in
            if case let .plain(text) = value { return text }
            return nil
        }
    }

    /// 分语言文案（写成对象的那些）。
    var localizedSubtitles: [String: [String: String]] {
        (subtitles ?? [:]).compactMapValues { value in
            if case let .localized(table) = value { return table }
            return nil
        }
    }

    private static let logger = Logger(subsystem: "MoreAppsKit", category: "config")

    static func load() -> MoreAppsPreferences {
        guard let url = Bundle.module.url(forResource: "moreapps-config", withExtension: "json") else {
            logger.error("moreapps-config.json 不在资源包里")
            return MoreAppsPreferences()
        }
        guard let data = try? Data(contentsOf: url) else {
            logger.error("moreapps-config.json 读不出来")
            return MoreAppsPreferences()
        }
        do {
            return try JSONDecoder().decode(MoreAppsPreferences.self, from: data)
        } catch {
            // 配置写错时宁可退回默认值，也不要让整份配置静默失效却查不到原因。
            logger.error("moreapps-config.json 解析失败，已退回默认配置：\(String(describing: error))")
            return MoreAppsPreferences()
        }
    }

    var mode: SortMode {
        SortMode(rawValue: sortOrder ?? "") ?? .newest
    }
}

public extension MoreAppsConfiguration {

    /// 按包内 `moreapps-config.json` 的配置生成，日常用这个即可。
    ///
    /// 排序规则：配置文件里 `pinnedBundleIDs` 非空时按它置顶，
    /// 其余按 `sortOrder`（newest / oldest）排；都为空时按上架时间从新到旧。
    static func standard(artistID: String, style: Style = .inline) -> MoreAppsConfiguration {
        let preferences = MoreAppsPreferences.load()
        let pinned = preferences.pinnedBundleIDs ?? []

        let sortOrder: SortOrder
        if !pinned.isEmpty {
            sortOrder = .manual(pinned)
        } else if preferences.mode == .oldest {
            sortOrder = .releaseDateAscending
        } else {
            sortOrder = .releaseDateDescending
        }

        return MoreAppsConfiguration(
            artistID: artistID,
            excludedBundleIDs: Set(preferences.excludedBundleIDs ?? []),
            limit: max(preferences.limit ?? 20, 1),
            sortOrder: sortOrder,
            subtitles: preferences.plainSubtitles,
            localizedSubtitles: preferences.localizedSubtitles,
            style: style,
            // cacheHours 为 0 时每次进页面都重新拉，调试用。
            cacheLifetime: max(preferences.cacheHours ?? 24, 0) * 3600
        )
    }
}