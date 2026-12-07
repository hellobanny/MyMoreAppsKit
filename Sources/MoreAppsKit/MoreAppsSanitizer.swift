import Foundation

/// 展示前的统一收尾：过滤 → 排序 → 截断 → 写副标题。
///
/// 三条取数路径（在线、磁盘缓存、兜底快照）都要过这里，
/// 所以「当前 App 不会出现在自己的列表里」「改配置立刻换顺序」都只在这一处保证。
enum MoreAppsSanitizer {

    static func apply(_ items: [MoreAppsItem], configuration: MoreAppsConfiguration) -> [MoreAppsItem] {
        let currentBundleID = Bundle.main.bundleIdentifier
        let excluded = configuration.excludedBundleIDs.union(configuration.excludedAppStoreIDs)

        var seen: Set<String> = []
        let filtered = items.filter { item in
            item.bundleID != currentBundleID
                && !excluded.contains(item.bundleID)
                && !excluded.contains(item.appStoreID)
                // 同一条作品理论上只会返回一次，但多商店回落时出现过重复，去一手更稳。
                && seen.insert(item.appStoreID).inserted
        }

        let ordered = orderedItems(filtered, configuration: configuration)
        let visible = ordered.prefix(max(configuration.limit, 1))
        return visible.map { item in
            var item = item
            item.subtitle = configuration.resolvedSubtitle(for: item.bundleID)
            return item
        }
    }

    private static func orderedItems(
        _ items: [MoreAppsItem],
        configuration: MoreAppsConfiguration
    ) -> [MoreAppsItem] {
        switch configuration.sortOrder {
        case .releaseDateDescending:
            return items.sorted(by: newestFirst)

        case .releaseDateAscending:
            return items.sorted(by: oldestFirst)

        case .manual(let order):
            // 先按时间排好，再把指定的几个按给定顺序提到最前。
            let base = items.sorted(by: newestFirst)
            var pinned: [MoreAppsItem] = []
            var pinnedIDs: Set<String> = []

            for bundleID in order {
                guard !pinnedIDs.contains(bundleID),
                      let item = base.first(where: { $0.bundleID == bundleID })
                else { continue }
                pinned.append(item)
                pinnedIDs.insert(bundleID)
            }

            let rest = base.filter { !pinnedIDs.contains($0.bundleID) }
            return pinned + rest
        }
    }

    private static func newestFirst(_ lhs: MoreAppsItem, _ rhs: MoreAppsItem) -> Bool {
        let left = lhs.sortTimestamp ?? -1
        let right = rhs.sortTimestamp ?? -1
        if left != right { return left > right }
        if lhs.name != rhs.name { return lhs.name < rhs.name }
        return lhs.appStoreID < rhs.appStoreID
    }

    private static func oldestFirst(_ lhs: MoreAppsItem, _ rhs: MoreAppsItem) -> Bool {
        let left = lhs.sortTimestamp ?? .greatestFiniteMagnitude
        let right = rhs.sortTimestamp ?? .greatestFiniteMagnitude
        if left != right { return left < right }
        if lhs.name != rhs.name { return lhs.name < rhs.name }
        return lhs.appStoreID < rhs.appStoreID
    }
}