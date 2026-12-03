import Foundation

/// Picks the passages of a source most relevant to a question, so Ask fits a small context window.
public enum PassageRetriever {
    public static func passages(from source: String, question: String, tokenBudget: Int, passageTokens: Int = 180) -> [String] {
        let all = Chunker(maxTokens: passageTokens).chunks(for: source)
        let queryTerms = Set(terms(in: question))
        var scored: [(index: Int, score: Int)] = []
        for (index, passage) in all.enumerated() {
            let found: [String] = terms(in: passage).filter { queryTerms.contains($0) }
            let distinct: Int = Set(found).count
            let score: Int = distinct * 10 + min(found.count, 9)
            scored.append((index: index, score: score))
        }
        let ranked = scored.sorted { (a: (index: Int, score: Int), b: (index: Int, score: Int)) -> Bool in
            if a.score != b.score { return a.score > b.score }
            return a.index < b.index
        }

        var used = 0
        var chosen: [Int] = []
        for item in ranked {
            let cost = TokenEstimator.estimate(all[item.index])
            if used + cost > tokenBudget { continue }
            used += cost
            chosen.append(item.index)
        }
        return chosen.sorted().map { all[$0] }
    }

    static func terms(in text: String) -> [String] {
        let words: [String] = TextNormalizer.normalize(text).split(separator: " ").map { String($0) }
        var result: [String] = []
        for word in words where word.count > 2 {
            if word.hasPrefix("ال") && word.count > 4 {
                result.append(String(word.dropFirst(2)))
            } else {
                result.append(word)
            }
        }
        return result
    }
}

public enum TextNormalizer {
    /// Lowercases, strips punctuation and Arabic diacritics, and unifies common Arabic letter forms.
    public static func normalize(_ text: String) -> String {
        var output = String.UnicodeScalarView()
        var lastWasSpace = true
        for scalar in text.lowercased().unicodeScalars {
            var s = scalar
            switch scalar.value {
            case 0x064B...0x065F, 0x0670, 0x0640: continue          // harakat and tatweel
            case 0x0622, 0x0623, 0x0625: s = "\u{0627}"             // alef forms
            case 0x0649: s = "\u{064A}"                             // alef maqsura
            case 0x0629: s = "\u{0647}"                             // ta marbuta
            default: break
            }
            if CharacterSet.alphanumerics.contains(s) {
                output.append(s)
                lastWasSpace = false
            } else if !lastWasSpace {
                output.append(" ")
                lastWasSpace = true
            }
        }
        return String(output).trimmingCharacters(in: .whitespaces)
    }
}

/// Drops "quotes" that don't actually appear in the source, so Ask never shows invented ones.
public enum QuoteVerifier {
    public static func verified(_ quotes: [String], in source: String) -> [String] {
        let haystack = " " + TextNormalizer.normalize(source) + " "
        return quotes.compactMap { quote in
            let trimmed = quote.trimmingCharacters(in: CharacterSet(charactersIn: " \n\"“”«»'"))
            let needle = TextNormalizer.normalize(trimmed)
            guard needle.count >= 8, haystack.contains(needle) else { return nil }
            return trimmed
        }
    }
}
