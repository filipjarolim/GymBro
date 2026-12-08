import Foundation

/// Picks food product photo URLs. Prefers reliable OFF derivatives; never blocks on `.full`.
enum FoodImageURL {
    enum LoadKind: Sendable {
        /// List rows — small CDN file (`.200`).
        case thumb
        /// Detail hero — medium (`.400`) after / beside a thumb.
        case hero
    }

    /// Higher is better. Open Food Facts uses `.100.` / `.200.` / `.400.` / `.full.` in the path.
    static func quality(of url: URL) -> Int {
        let text = url.absoluteString.lowercased()
        if text.contains(".full.") || text.hasSuffix("/full") { return 1_000 }
        if text.contains(".1200.") || text.contains(".1000.") { return 900 }
        if text.contains(".800.") || text.contains("/large/") { return 800 }
        if text.contains(".400.") || text.contains("/medium/") { return 400 }
        if text.contains(".200.") { return 200 }
        if text.contains(".100.") || text.contains("thumb") { return 100 }
        if text.contains("small") { return 150 }
        return 350
    }

    static func best(from candidates: [URL?]) -> URL? {
        let urls = candidates.compactMap { absolute($0) }
        return urls.max(by: { quality(of: $0) < quality(of: $1) })
    }

    static func prefer(_ lhs: URL?, over rhs: URL?) -> URL? {
        switch (absolute(lhs), absolute(rhs)) {
        case let (left?, right?):
            return quality(of: left) >= quality(of: right) ? left : right
        case (let left?, nil):
            return left
        case (nil, let right?):
            return right
        default:
            return nil
        }
    }

    /// Store mid-size on the product model — never `.full`.
    static func preferLargest(_ url: URL?) -> URL? {
        guard let url = absolute(url) else { return nil }
        if quality(of: url) >= 400 { return url }
        return rewriting(url, toSize: "400")
    }

    /// Ordered CDN sizes. Thumbs skip `.100` (often 404). Always keep a fallback —
    /// many OFF products only publish `.400`/`.full`, so a lone `.200` leaves list rows blank.
    static func loadCandidates(for url: URL, kind: LoadKind = .hero) -> [URL] {
        let base = absolute(url) ?? url
        let sizes: [String]
        switch kind {
        case .thumb:
            sizes = ["200", "400"]
        case .hero:
            sizes = ["400", "200"]
        }
        var seen = Set<String>()
        var out: [URL] = []
        for size in sizes {
            let candidate = rewriting(base, toSize: size)
            let key = candidate.absoluteString
            if seen.insert(key).inserted { out.append(candidate) }
        }
        let key = base.absoluteString
        if seen.insert(key).inserted { out.append(base) }
        return out
    }

    static func needsUpgrade(_ url: URL?) -> Bool {
        guard let url else { return true }
        return quality(of: url) < 200
    }

    // MARK: - Internals

    private static func absolute(_ url: URL?) -> URL? {
        guard let url else { return nil }
        let trimmed = url.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let absolute: String
        if trimmed.hasPrefix("//") {
            absolute = "https:" + trimmed
        } else if trimmed.hasPrefix("/") {
            absolute = "https://images.openfoodfacts.org" + trimmed
        } else {
            absolute = trimmed
        }
        return URL(string: absolute)
    }

    private static func rewriting(_ url: URL, toSize size: String) -> URL {
        let text = url.absoluteString
        guard let regex = try? NSRegularExpression(
            pattern: #"([./])(100|200|400|full)\.(jpg|jpeg|png|webp)(?=$|\?)"#,
            options: .caseInsensitive
        ) else { return url }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let fullRange = Range(match.range, in: text),
              let sepRange = Range(match.range(at: 1), in: text),
              let sizeRange = Range(match.range(at: 2), in: text),
              let extRange = Range(match.range(at: 3), in: text)
        else { return url }
        let current = text[sizeRange]
        guard current.lowercased() != size.lowercased() else { return url }
        let sep = text[sepRange]
        let ext = text[extRange]
        var updated = text
        updated.replaceSubrange(fullRange, with: "\(sep)\(size).\(ext)")
        return URL(string: updated) ?? url
    }
}
