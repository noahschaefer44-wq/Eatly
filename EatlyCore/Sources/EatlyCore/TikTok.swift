import Foundation

/// Was die öffentliche Seite eines Videos hergibt.
public struct ClipPage: Codable, Equatable, Sendable {
    public var caption = "", author = "", language = ""
    public var cover: String?, video: String?
    public var subtitles: [Track] = []
    public var pictures: [String] = []
    public struct Track: Codable, Equatable, Sendable { public var language: String; public var url: String; public var original: Bool }
    /// Untertitel in der Sprache des Videos, sonst Deutsch, sonst Englisch
    public var track: Track? { subtitles.first(where: \.original) ?? subtitles.first { $0.language.hasPrefix("de") } ?? subtitles.first { $0.language.hasPrefix("en") } ?? subtitles.first }
}

public enum TikTok {
    public static let agent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    public static func isClip(_ u: URL) -> Bool {
        guard let h = u.host()?.lowercased() else { return false }
        return h == "tiktok.com" || h.hasSuffix(".tiktok.com")
    }
    /// Erster TikTok-Link in einem geteilten Text
    public static func link(in text: String) -> URL? {
        guard let r = text.range(of: #"https?://[A-Za-z0-9.]*tiktok\.com/[^\s"<>]+"#, options: .regularExpression), let u = URL(string: String(text[r])), isClip(u) else { return nil }
        return u
    }

    public static func read(_ html: String) -> ClipPage? {
        guard let head = html.range(of: #"id="__UNIVERSAL_DATA_FOR_REHYDRATION__"[^>]*>"#, options: .regularExpression),
              let end = html.range(of: "</script>", range: head.upperBound..<html.endIndex),
              let json = try? JSONSerialization.jsonObject(with: Data(html[head.upperBound..<end.lowerBound].utf8)), let item = find(json, 0) else { return nil }
        var p = ClipPage()
        p.caption = item["desc"] as? String ?? ""
        if let a = item["author"] as? [String: Any] { p.author = a["uniqueId"] as? String ?? a["nickname"] as? String ?? "" } else { p.author = item["author"] as? String ?? "" }
        p.language = item["textLanguage"] as? String ?? ""
        if let v = item["video"] as? [String: Any] {
            p.cover = [v["originCover"], v["cover"]].compactMap { $0 as? String }.first { !$0.isEmpty }
            p.video = [v["playAddr"], v["downloadAddr"]].compactMap { $0 as? String }.first { !$0.isEmpty }
            p.subtitles = (v["subtitleInfos"] as? [[String: Any]] ?? []).compactMap { t in
                guard let u = t["Url"] as? String, (t["Format"] as? String ?? "webvtt") == "webvtt" else { return nil }
                return ClipPage.Track(language: t["LanguageCodeName"] as? String ?? "", url: u, original: t["Source"] as? String == "ASR")
            }
        }
        if let i = item["imagePost"] as? [String: Any] {
            p.pictures = (i["images"] as? [[String: Any]] ?? []).compactMap { (($0["imageURL"] as? [String: Any])?["urlList"] as? [String])?.first }
            if p.cover == nil || p.cover == "" { p.cover = p.pictures.first }
        }
        return p
    }
    /// Der Pfad zum Eintrag ändert sich je nach Seite, die Form des Eintrags nicht.
    private static func find(_ o: Any, _ depth: Int) -> [String: Any]? {
        guard depth < 14 else { return nil }
        if let d = o as? [String: Any] {
            if d["desc"] is String, d["video"] is [String: Any] || d["imagePost"] is [String: Any] { return d }
            for k in d.keys.sorted() { if let hit = find(d[k]!, depth + 1) { return hit } }
        }
        if let a = o as? [Any] { for v in a { if let hit = find(v, depth + 1) { return hit } } }
        return nil
    }

    public static func words(vtt: String) -> String {
        var out: [String] = []
        for raw in vtt.components(separatedBy: .newlines) {
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.isEmpty || l == "WEBVTT" || l.contains("-->") || Int(l) != nil { continue }
            let t = l.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            if out.last != t { out.append(t) }
        }
        return out.joined(separator: " ")
    }
}
