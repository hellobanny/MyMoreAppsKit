import Foundation

/// 「更多 App」的运行时配置。
///
/// 只有 `artistID` 是必填的；其余全部有默认值，接入方通常一行就能用起来。
public struct MoreAppsConfiguration: Sendable {

    public enum SortOrder: Sendable {
        /// 最近更新在前，默认。
        case releaseDateDescending
        /// 最早更新在前，老作品优先。
        case releaseDateAscending
        /// 按 bundleID 给定顺序排在前面；没列出来的按最近更新时间倒序跟在后面。
        ///
        /// 只写想提前的几个即可，不用把全部 App 都列一遍。
        case manual([String])
    }

    public enum Style: Sendable {
        /// 直接铺在设置页里的若干行。
        case inline
        /// 只有一行入口，点开是一个列表页。
        case link
    }

    /// 你的开发者账号 ID（iTunes Lookup 的 artistId）。
    public var artistID: String

    /// 不希望出现的小工具，比如半成品或马甲包。这份名单几年才会改一次。
    public var excludedBundleIDs: Set<String>

    /// 按 App Store 数字 ID 排除，处理同一个 bundle 多地区上架的情况。
    public var excludedAppStoreIDs: Set<String>

    /// 商店地区，nil 表示跟随设备区域。
    public var countryCode: String?

    /// 最多展示多少个。
    public var limit: Int

    public var sortOrder: SortOrder

    /// 覆盖某个 App 的一行副标题，key 是 bundleID。所有语言通用。
    public var subtitles: [String: String]

    /// 分语言的副标题：`[bundleID: [语言标识: 文案]]`。
    ///
    /// 语言标识写 `zh-Hans`、`en` 这种即可，选择顺序为
    /// 完整标识（zh-Hans-CN）→ 语言+文字（zh-Hans）→ 语言（zh）→ 通用文案。
    public var localizedSubtitles: [String: [String: String]]

    public var style: Style

    /// 缓存有效期，默认 24 小时。
    public var cacheLifetime: TimeInterval

    public init(
        artistID: String,
        excludedBundleIDs: Set<String> = [],
        excludedAppStoreIDs: Set<String> = [],
        countryCode: String? = nil,
        limit: Int = 20,
        sortOrder: SortOrder = .releaseDateDescending,
        subtitles: [String: String] = [:],
        localizedSubtitles: [String: [String: String]] = [:],
        style: Style = .inline,
        cacheLifetime: TimeInterval = 60 * 60 * 24
    ) {
        self.artistID = artistID
        self.excludedBundleIDs = excludedBundleIDs
        self.excludedAppStoreIDs = excludedAppStoreIDs
        self.countryCode = countryCode
        self.limit = limit
        self.sortOrder = sortOrder
        self.subtitles = subtitles
        self.localizedSubtitles = localizedSubtitles
        self.style = style
        self.cacheLifetime = cacheLifetime
    }
}

extension MoreAppsConfiguration {

    /// 按当前界面语言取某条 App 的副标题；都没有就返回 nil，交给分类兜底。
    func resolvedSubtitle(for bundleID: String) -> String? {
        if let table = localizedSubtitles[bundleID] {
            for language in Self.displayLanguages {
                if let text = Self.match(table, language: language) { return text }
            }
            // 繁体用户没单独配时退回简体，中文区文案通常通用。
            if Self.displayLanguages.first?.hasPrefix("zh") == true,
               let text = Self.match(table, language: "zh-Hans") {
                return text
            }
        }

        if let plain = subtitles[bundleID], !plain.isEmpty { return plain }
        return nil
    }

    /// App 实际界面语言优先。
    ///
    /// 只用 `Locale.preferredLanguages` 时，接入到一个只支持中文的 App 上，
    /// 英文系统用户会看到中文界面配英文副标题，所以要先看 bundle 里谁赢。
    private static var displayLanguages: [String] {
        var languages = Bundle.main.preferredLocalizations
        languages.append(contentsOf: Locale.preferredLanguages)
        return languages
    }

    private static func match(_ table: [String: String], language: String) -> String? {
        let normalized = language.replacingOccurrences(of: "_", with: "-")
        let parts = normalized.split(separator: "-").map(String.init)

        var candidates = [normalized]
        if parts.count >= 2 { candidates.append(parts[0] + "-" + parts[1]) }
        if let primary = parts.first { candidates.append(primary) }

        for candidate in candidates {
            let key = table.keys.first { $0.caseInsensitiveCompare(candidate) == .orderedSame }
            if let key, let text = table[key], !text.isEmpty { return text }
        }
        return nil
    }
}
