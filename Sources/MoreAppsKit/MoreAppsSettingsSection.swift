import SwiftUI

enum MoreAppsStrings {
    static var sectionTitle: String {
        String(localized: "moreApps.sectionTitle", bundle: .module)
    }

    static var get: String {
        String(localized: "moreApps.get", bundle: .module)
    }

    static var done: String {
        String(localized: "moreApps.done", bundle: .module)
    }

    /// iTunes Lookup 不返回 App Store 上的副标题，所以缺省用分类兜底，
    /// 想写自己的一句话就在配置文件里用 `subtitles` 覆盖。
    static func genreName(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let chinese = Locale.current.language.languageCode?.identifier.hasPrefix("zh") ?? false
        guard chinese else { return raw }
        return chineseGenres[raw] ?? raw
    }

    private static let chineseGenres: [String: String] = [
        "Utilities": "工具",
        "Productivity": "效率",
        "Navigation": "导航",
        "Photo & Video": "摄影与录像",
        "Education": "教育",
        "Games": "游戏",
        "Entertainment": "娱乐",
        "Lifestyle": "生活",
        "Reference": "参考",
        "Health & Fitness": "健康健美",
        "Finance": "财务",
        "Travel": "旅行",
        "Shopping": "购物",
        "Music": "音乐",
        "Social Networking": "社交",
        "News": "新闻",
        "Weather": "天气",
        "Sports": "体育",
        "Food & Drink": "美食佳饮",
        "Medical": "医疗",
        "Books": "图书",
        "Business": "商务",
        "Developer Tools": "开发者工具",
        "Graphics & Design": "图形与设计"
    ]
}

// MARK: - 单行

struct MoreAppsRow: View {
    let item: MoreAppsItem
    let onTap: () -> Void

    private var subtitle: String? {
        if let custom = item.subtitle, !custom.isEmpty { return custom }
        return MoreAppsStrings.genreName(item.genre)
    }

    var body: some View {
        Button(action: onTap) {
            // 图标和文字块垂直居中对齐：标题一行时文字块只有 44pt 高，
            // 顶对齐会贴着 54pt 图标的上沿，整行看起来重心偏上。
            HStack(alignment: .center, spacing: 12) {
                icon

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)

                Text(MoreAppsStrings.get)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.accentColor.opacity(0.14), in: Capsule())
                    .fixedSize()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(item.name))
        .accessibilityHint(Text(subtitle ?? ""))
    }

    private var icon: some View {
        AsyncImage(url: item.iconURL) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            default:
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.08))
            }
        }
        .frame(width: 54, height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
    }
}
// MARK: - 设置页 Section

/// 放进任何 `Form` / `List` 即可，自身会处理取数、缓存和降级。
///
/// ```swift
/// Form {
///     MoreAppsSettingsSection(configuration: .standard(artistID: "403988802"))
/// }
/// ```
public struct MoreAppsSettingsSection: View {
    private let configuration: MoreAppsConfiguration

    @State private var items: [MoreAppsItem] = []
    @State private var isShowingList = false

    public init(configuration: MoreAppsConfiguration) {
        self.configuration = configuration
    }

    public var body: some View {
        Group {
            if items.isEmpty {
                EmptyView()
            } else {
                switch configuration.style {
                case .inline:
                    inlineSection
                case .link:
                    linkSection
                }
            }
        }
        .task {
            guard items.isEmpty else { return }
            items = await MoreAppsLoader.load(configuration: configuration)
        }
    }

    private var inlineSection: some View {
        Section {
            ForEach(items) { item in
                MoreAppsRow(item: item) { MoreAppsStore.open(item) }
            }
        } header: {
            Text(MoreAppsStrings.sectionTitle)
        }
    }

    private var linkSection: some View {
        Section {
            Button {
                isShowingList = true
            } label: {
                HStack {
                    Label {
                        Text(MoreAppsStrings.sectionTitle)
                            .foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: "square.grid.2x2")
                            .foregroundStyle(.tint)
                    }
                    Spacer()
                    Text("\(items.count)")
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $isShowingList) {
            MoreAppsListView(configuration: configuration)
        }
    }
}

// MARK: - 列表页

/// 独立的「更多 App」列表页，可以放在 sheet 里，也可以推进导航栈。
///
/// ```swift
/// .sheet(isPresented: $showMoreApps) {
///     MoreAppsListView(configuration: .standard(artistID: "403988802"))
/// }
/// ```
public struct MoreAppsListView: View {
    private let configuration: MoreAppsConfiguration
    private let showsDoneButton: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var items: [MoreAppsItem] = []

    /// - Parameter showsDoneButton: 以 sheet 呈现时传 true（自带导航栈和「完成」）；
    ///   推进已有导航栈时传 false，由外层负责标题和返回。
    public init(configuration: MoreAppsConfiguration, showsDoneButton: Bool = true) {
        self.configuration = configuration
        self.showsDoneButton = showsDoneButton
    }

    public var body: some View {
        if showsDoneButton {
            NavigationStack {
                content
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(MoreAppsStrings.done) { dismiss() }
                        }
                    }
            }
        } else {
            content
        }
    }

    private var content: some View {
        List {
            if items.isEmpty {
                Section {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .padding(.vertical, 24)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(items) { item in
                        MoreAppsRow(item: item) { MoreAppsStore.open(item) }
                    }
                }
            }
        }
        .navigationTitle(MoreAppsStrings.sectionTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard items.isEmpty else { return }
            items = await MoreAppsLoader.load(configuration: configuration)
        }
    }
}
