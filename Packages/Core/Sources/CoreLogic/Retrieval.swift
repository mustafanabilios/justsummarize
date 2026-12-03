import Foundation

/// Picks the passages of a source most relevant to a question, so Ask fits a small context window.
public enum PassageRetriever {
    public static func passages(from source: String, question: String, tokenBudget: Int, passageTokens: Int = 180) -> [String] {
        let all = Chunker(maxTokens: passageTokens).chunks(for: source)
        let queryTerms = Set(terms(in: question))
        let ranked = all.enumerated().map { index, passage -> (index: Int, score: Int) in
            let found = terms(in: passage).filter { queryTerms.contains($0) }
            return (index, Set(found).count * 10 + min(found.count, 9))
        }
        .sorted { $0.score == $1.score ? $0.index < $1.index : $0.score > $1.score }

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
        TextNormalizer.normalize(text).split(separator: " ").map(String.init).filter { $0.count > 2 }
            .map { $0.hasPrefix("ال") && $0.count > 4 ? String($0.dropFirst(2)) : $0 }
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
