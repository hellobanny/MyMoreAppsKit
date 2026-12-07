#!/usr/bin/env python3
"""把 iTunes Lookup 的结果写成随包兜底快照。

用法：
    curl -s "https://itunes.apple.com/lookup?id=<artistId>&entity=software&country=cn&limit=200" \
        | python3 Scripts/generate_fallback.py Sources/MoreAppsKit/Resources/moreapps-fallback.json cn

只保留 iOS 软件条目（kind == "software"），按上架时间倒序，
保证首启无网络时也有一份像样的作品列表。
"""

import json
import sys
from datetime import datetime

STORE_URL = "https://apps.apple.com/{country}/app/id{track_id}"


def parse_date(raw):
    if not raw:
        return datetime.min
    try:
        return datetime.strptime(raw.replace("Z", "+0000"), "%Y-%m-%dT%H:%M:%S%z").replace(tzinfo=None)
    except ValueError:
        return datetime.min


def main():
    if len(sys.argv) < 2:
        print("usage: generate_fallback.py <output-path> [country]", file=sys.stderr)
        return 1

    output = sys.argv[1]
    country = sys.argv[2] if len(sys.argv) > 2 else "cn"

    payload = json.load(sys.stdin)
    entries = [r for r in payload.get("results", []) if r.get("kind") == "software"]
    entries.sort(
        key=lambda r: parse_date(r.get("currentVersionReleaseDate") or r.get("releaseDate")),
        reverse=True,
    )

    items = []
    for entry in entries:
        track_id = entry.get("trackId")
        bundle_id = entry.get("bundleId")
        name = entry.get("trackName")
        if not track_id or not bundle_id or not name:
            continue

        released = parse_date(entry.get("currentVersionReleaseDate") or entry.get("releaseDate"))
        items.append({
            "appStoreID": str(track_id),
            "bundleID": bundle_id,
            "name": name,
            # 与运行时一致，取 200x200 变体，别让离线首屏去拉 512 大图
            "iconURL": (entry.get("artworkUrl512") or "").replace("512x512bb", "200x200bb") or None,
            "storeURL": STORE_URL.format(country=country, track_id=track_id),
            "genre": entry.get("primaryGenreName"),
            "updatedTimestamp": int(released.timestamp()) if released != datetime.min else None,
        })

    result = {
        "generatedAt": datetime.now().strftime("%Y-%m-%d"),
        "items": items,
    }

    with open(output, "w", encoding="utf-8") as handle:
        json.dump(result, handle, ensure_ascii=False, indent=2)
        handle.write("\n")

    print(f"wrote {len(items)} apps to {output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())