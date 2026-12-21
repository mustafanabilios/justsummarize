import Foundation

/// Triage: many links in, one ranked reading list out.
public enum Triage {
    /// The most links one triage takes.
    public static let maxLinks = 20

    /// Every distinct web or YouTube link in `text`, in the order they appear, at most `maxLinks`.
    /// Links can be separated by spaces, new lines, commas or brackets, as when copied from notes,
    /// a chat or a list of tabs.
    public static func links(in text: String) -> [URL] {
        var seen = Set<String>()
        var out: [URL] = []
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;<>()[]{}\"'«»“”‘’|"))
        for token in text.components(separatedBy: separators) where !token.isEmpty {
            var candidate = token
            // Trailing punctuation from prose: "see https://x.com/a."
            while let last = candidate.last, ".,:!?".contains(last) { candidate.removeLast() }
            // A bare "word.word" (Node.js, e.g.) is not a link; it needs a scheme, "www." or a path.
            let lower = candidate.lowercased()
            let looksLikeLink = lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("www.")
                || (candidate.contains(".") && candidate.contains("/"))
            guard looksLikeLink, let url = LinkParser.singleURL(candidate) else { continue }
            let key = canonicalKey(url)
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            out.append(url)
            if out.count == maxLinks { break }
        }
        return out
    }

    /// Whether pasted text is a pile of links (two or more) rather than one source.
    public static func isPile(_ text: String) -> Bool {
        links(in: text).count >= 2
    }

    /// Same page, written differently: scheme, "www.", a trailing slash and the fragment don't matter.
    static func canonicalKey(_ url: URL) -> String {
        var host = (url.host ?? "").lowercased()
        if host.hasPrefix("www.") { host.removeFirst(4) }
        var path = url.path
        while path.hasSuffix("/") { path.removeLast() }
        let query = url.query.map { "?" + $0 } ?? ""
        return host + path + query
    }

    /// The ranked list: highest Worth-It Score first; ties keep the pasted order.
    public static func ranked<Item>(_ items: [Item], score: (Item) -> Int?) -> [Item] {
        items.enumerated().sorted { a, b in
            let sa = score(a.element) ?? Int.min, sb = score(b.element) ?? Int.min
            return sa != sb ? sa > sb : a.offset < b.offset
        }.map(\.element)
    }

    /// How many links can run now: all of them when unlimited, otherwise as many as there are credits.
    public static func runnable(count: Int, balance: Int, isUnlimited: Bool) -> Int {
        isUnlimited ? count : max(0, min(count, balance))
    }
}
