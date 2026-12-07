# MyMoreAppsKit

一个复用的 iOS「更多 App」组件：在你的每个 App 设置页里加几行，展示你其他的作品。

**不需要后台服务器。** 作品列表由 iTunes Lookup 按开发者账号 ID 实时拉取——上架一个新 App，所有老 App 里会自动出现，不用改代码、不用发版、不用维护 JSON。

## 特性

- 零配置：只有一个 `artistID` 常量
- 自动取名称、图标、App Store 链接，多语言、多地区跟随商店
- 自动排除当前 App 自己，不用每个 App 单独配置
- 三级取数：磁盘缓存（24h）→ 在线查询 → 随包兜底快照，离线也有内容，永远不空白
- 点按用 `SKStoreProductViewController` 应用内打开，失败自动退回系统 App Store
- 深色模式、动态字体自适应
- 无第三方依赖、无统计上报、无 IDFA

## 接入

Xcode → File → Add Package Dependencies → 填本仓库地址 → 选 `Up to Next Major from 1.0.0`。

```swift
import MoreAppsKit
import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            // ... 你自己的设置项

            MoreAppsSettingsSection(
                configuration: .init(artistID: "403988802")
            )
        }
    }
}
```

就这两行。`MoreAppsSettingsSection` 直接放进 `Form` 或 `List`，它会自己渲染成一个 Section；数据为空时整个 Section 自动隐藏，不会留空标题。

## 在其他 App 里接入：可复制的提示词

新 App 要接这一套时，不用重新讲一遍背景。把下面整段丢给那个项目的 AI，只改 `<>` 标注的地方：

```
在这个 iOS 项目里接入一个已经写好的「更多 App」SwiftUI 组件，用来展示我名下的其他作品。

组件来源：本地 SPM 包，路径 /Users/zhangzhong/NewProjects/MyMoreAppsKit
（远端 https://github.com/hellobanny/MyMoreAppsKit.git）。
不要复制源码进主工程，不要修改组件内的任何文件——它是多个 App 共用的。

要做的改动：
1. 加依赖。XcodeGen 项目在 project.yml 的 packages 里加本地包，path 必须写绝对路径
   （相对路径会报 Invalid local package），然后在 target 的 dependencies 里加 MoreAppsKit，
   改完跑 xcodegen generate；普通 .xcodeproj 则用 Add Local Package。
2. 在 <设置界面文件/视图名> 的 Form 或 List 里，于现有所有 Section 之后加：

   import MoreAppsKit

   MoreAppsSettingsSection(configuration: .standard(artistID: "403988802"))

3. 排序、置顶、数量上限、副标题都在包内的 moreapps-config.json 里统一维护，
   调用方不要硬编码顺序，也不要传 sortOrder。当前 App 由组件自动排除，不用配排除名单。
4. 组件自带 zh-Hans/en 文案；主工程只需给入口文案补一条「更多 App」的本地化。

约束：
- 不引入其他第三方依赖
- 改完只做编译验证（xcodebuild -destination 'generic/platform=iOS Simulator' build
  CODE_SIGNING_ALLOWED=NO），不要启动模拟器或做 GUI 实测
- 不要自动 git commit

做完告诉我：改了哪几个文件、编译是否通过。
```

提示词里刻意只留三处变量：**组件路径**、**设置界面位置**、**artistID**。其余全部交给组件默认值，这样十几个 App 接进来长得都一样，以后改一处配置文件，全体生效。

## 配置项

全部有默认值，通常只需要传 `artistID`。

```swift
MoreAppsConfiguration(
    artistID: "403988802",
    excludedBundleIDs: ["com.example.secret"],   // 不想露出的，比如马甲包
    excludedAppStoreIDs: [],                      // 按数字 ID 排除
    countryCode: nil,                             // nil = 跟随设备区域
    limit: 20,                                    // 最多展示几个
    sortOrder: .releaseDateDescending,            // 或 .manual([bundleID, ...])
    subtitles: [                                  // 可选：覆盖某行副标题
        "cn.qidoqi.sometimes": "低频工具合集"
    ],
    style: .inline,                               // 或 .link（一行入口 + 列表页）
    cacheLifetime: 60 * 60 * 24
)
```

`style: .link` 时设置页里只出现一行「更多 App」，点开是列表页；`style: .inline` 直接把各 App 铺在设置页里。

## 配置：改一个 JSON

排序、置顶、排除、数量、副标题都在**同一个文件**里，所有接入的 App 共用一份，改完重新编译即可，**调用方代码不用动**：

```
MyMoreAppsKit/Sources/MoreAppsKit/Resources/moreapps-config.json
```

这个路径在宿主工程的 Xcode 导航栏里点不开（它是 SPM 依赖包里的资源），要在 Finder 里打开本仓库编辑。

```json
{
  "sortOrder": "newest",
  "pinnedBundleIDs": [
    "com.zhangzhong.HexHiveLaunch",
    "us.appby.achievement"
  ],
  "excludedBundleIDs": [],
  "limit": 20
}
```

| 字段 | 说明 |
|---|---|
| `sortOrder` | `newest` 按最近更新时间从新到旧（默认），`oldest` 从旧到新 |
| `subtitles` | 按 bundleID 的副标题，可写字符串（通用）或 `{ "zh-Hans": ..., "en": ... }`（分语言） |
| `pinnedBundleIDs` | 固定在列表最前面的 App，**按数组顺序**排；没列出的自动按 `sortOrder` 跟后面。只写要提前的，不用列全 |
| `excludedBundleIDs` | 不想出现的 App。当前 App 会自动排除，不用写 |
| `limit` | 最多展示几个（请求始终取全量，不会漏掉新作品） |

只要 `pinnedBundleIDs` 非空就优先用它的顺序；清空则回到按时间排。

注意：置顶生效时，置顶项之后的顺序固定按**最近更新时间倒序**，此时 `oldest` 不起作用。

### 副标题（支持多语言）

`subtitles` 按 bundleID 写，两种写法可以混用：

```json
"subtitles": {
  "com.zhangzhong.HexHiveLaunch": {
    "zh-Hans": "手势快捷启动",
    "zh-Hant": "手勢快捷啟動",
    "en": "Gesture-based launcher",
    "ja": "ジェスチャー起動"
  },
  "us.appby.kuibu": "步行记录"
}
```

- 写成**对象**：按界面语言分开取，语言标识用 `zh-Hans` / `zh-Hant` / `en` / `ja` 这类
- 写成**字符串**：所有语言都用这一句

匹配顺序：系统语言完整标识（`zh-Hans-CN`）→ 语言 + 文字（`zh-Hans`）→ 语言（`zh`）→ 简体兜底（凡是 `zh-*` 都试 `zh-Hans`）→ 通用字符串。都没命中就用 App Store 分类（工具、教育、效率……）。

没配的语言不会显示空白，一定有条兜底文案。

调用方只需要：

```swift
MoreAppsSettingsSection(
    configuration: .standard(artistID: "403988802")
)
```

想完全用代码控制顺序时，仍可以直接用 `MoreAppsConfiguration(artistID:sortOrder:)`，`standard` 只是帮你读了配置文件。

## 多语言

分两层，来源不同：

1. **组件自身文案**（「更多 App」「获取」「完成」「底部说明」）走 `Resources/*.lproj/Localizable.strings`，跟随系统语言，目前提供 `zh-Hans` 和 `en`。加语言就是加一个 `.lproj` 目录。
2. **App 名称和图标**由 Apple 返回，跟随所查商店地区的语言。所以中文区用户看到中文名，美区用户看到英文名，不需要自己维护对照表。

`countryCode` 为 `nil` 时跟随设备区域，查不到会自动退回 `cn`、`us`。副标题（`subtitles`）是单条覆盖值，不区分语言——App Store 返回的名称已经本地化了，副标题只作为可选的点缀。

## 关于 artistID

就是 iTunes Lookup 返回里的 `artistId` 字段，查一次即可：

```bash
curl -s "https://itunes.apple.com/lookup?id=6834296335&country=cn" | grep -o '"artistId":[0-9]*'
```

注意：`lookup?artistId=xxx&entity=software` 这个写法在部分商店会返回 0 条，本库已经兼容，会先试 `id=<artistId>&entity=software` 再试 `artistId=`。

## 更新兜底快照

`Sources/MoreAppsKit/Resources/moreapps-fallback.json` 是首启无网络时用的快照，发版时顺手刷一下即可：

```bash
curl -s "https://itunes.apple.com/lookup?id=<artistId>&entity=software&country=cn&limit=200" \
  | python3 Scripts/generate_fallback.py Sources/MoreAppsKit/Resources/moreapps-fallback.json cn
```

快照旧一点没有影响，正常联网时永远用线上数据。

## 目录

```
Sources/MoreAppsKit/
├── MoreAppsConfiguration.swift   配置
├── MoreAppsItem.swift            数据模型
├── MoreAppsLookupService.swift   iTunes Lookup 查询、过滤、排序
├── MoreAppsLoader.swift          三级取数 + 缓存 + 兜底
├── MoreAppsStore.swift           应用内 App Store 页面
├── MoreAppsSettingsSection.swift SwiftUI 视图
└── Resources/
    ├── moreapps-config.json      共享配置（排序/置顶/排除/副标题）
    ├── moreapps-fallback.json    兜底快照
    ├── PrivacyInfo.xcprivacy     隐私清单（不追踪、不收集）
    ├── zh-Hans.lproj/
    └── en.lproj/
```

## 发布新版本

```bash
git tag 1.0.0
git push origin 1.0.0
```

各 App 用 `from: "1.0.0"` 引用，改这个库不会顺手改坏已经上线的 App；要升级时显式改版本号。