import Foundation

/// 一个可展示的 App 条目。
///
/// 数据全部来自 iTunes Lookup，不需要自己托管图标或文案；
/// 只有极少数需要个性化描述的 App 才用 `MoreAppsConfiguration.subtitles` 覆盖。
public struct MoreAppsItem: Identifiable, Sendable, Hashable, Codable {
    /// App Store Connect 里的数字 ID，也用于拉起 App Store 页面。
    public let appStoreID: String
    public let bundleID: String
    public let name: String
    /// 展示用副标题。由 `moreapps-config.json` 的 `subtitles` 在展示时写入，
    /// 不写进缓存，这样改配置不用等缓存过期。
    public var subtitle: String?
    public let iconURL: URL?
    public let storeURL: URL
    /// App Store 分类，如 Utilities、Navigation；用作缺省副标题。
    public let genre: String?
    /// 上架时间（首发）。
    public let releaseTimestamp: TimeInterval?
    /// 最近一次版本更新时间，排序默认用它；取不到时退回上架时间。
    public let updatedTimestamp: TimeInterval?

    public var id: String { appStoreID }

    public var releaseDate: Date? {
        releaseTimestamp.map(Date.init(timeIntervalSince1970:))
    }

    public var updatedDate: Date? {
        updatedTimestamp.map(Date.init(timeIntervalSince1970:))
    }

    /// 排序用的时间：优先最近更新时间，没有就退回上架时间。
    var sortTimestamp: TimeInterval? {
        updatedTimestamp ?? releaseTimestamp
    }

    public init(
        appStoreID: String,
        bundleID: String,
        name: String,
        subtitle: String? = nil,
        iconURL: URL? = nil,
        storeURL: URL,
        genre: String? = nil,
        releaseTimestamp: TimeInterval? = nil,
        updatedTimestamp: TimeInterval? = nil
    ) {
        self.appStoreID = appStoreID
        self.bundleID = bundleID
        self.name = name
        self.subtitle = subtitle
        self.iconURL = iconURL
        self.storeURL = storeURL
        self.genre = genre
        self.releaseTimestamp = releaseTimestamp
        self.updatedTimestamp = updatedTimestamp
    }
}