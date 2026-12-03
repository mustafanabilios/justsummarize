import Foundation

/// Pieces of the user's own source for the processing scene: a few lines of it to show on
/// the page, and real words to lift out of it while the summary is written.
public enum SourceSampler {
    /// Up to `count` short lines spread evenly through the text.
    public static func lines(from text: String, count: Int, length: Int = 64) -> [String] {
        let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            .split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        guard !flat.isEmpty, count > 0 else { return [] }
        let characters = Array(flat)
        let stride = max(length, characters.count / count)
        var result: [String] = []
        var start = 0
        while start < characters.count, result.count < count {
            let end = min(characters.count, start + length)
            let line = String(characters[start..<end]).trimmingCharacters(in: .whitespaces)
            if !line.isEmpty { result.append(line) }
            start += stride
        }
        return result
    }

    /// Distinct longer words in the order they appear, taken from across the whole text.
    public static func words(from text: String, limit: Int) -> [String] {
        var seen = Set<String>()
        var found: [String] = []
        for token in text.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" }) {
            let word = String(token).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
            let isArabic = word.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
            let minimum = isArabic ? 4 : 6
            guard word.count >= minimum, word.count <= 18, word.first?.isNumber == false else { continue }
            let key = word.lowercased()
            if seen.insert(key).inserted { found.append(word) }
        }
        guard found.count > limit, limit > 0 else { return found }
        let step = Double(found.count) / Double(limit)
        return (0..<limit).map { found[Int(Double($0) * step)] }
    }

    public static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }
}
