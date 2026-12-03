import Foundation

/// A deliberately conservative token estimate: over-counting costs one extra chunk,
/// under-counting costs a failed generation.
public enum TokenEstimator {
    public static func estimate(_ text: some StringProtocol) -> Int {
        var weight = 0.0
        for scalar in text.unicodeScalars { weight += self.weight(of: scalar) }
        return Int(weight.rounded(.up))
    }

    static func weight(of scalar: Unicode.Scalar) -> Double {
        let v = scalar.value
        if v < 0x80 { return 0.28 }                                  // Latin: about 3.5 characters per token
        if v >= 0x2E80 && v <= 0x9FFF { return 1.0 }                 // CJK
        if v >= 0xAC00 && v <= 0xD7AF { return 1.0 }                 // Hangul
        if v >= 0x0300 && v <= 0x036F { return 0.3 }                 // combining marks
        if v < 0x0250 { return 0.33 }                                // accented Latin
        return 0.55                                                  // Arabic, Cyrillic, Hebrew, Indic, other
    }
}

public struct Chunker: Sendable {
    public let maxTokens: Int

    public init(maxTokens: Int) {
        self.maxTokens = max(maxTokens, 16)
    }

    /// Chunk size for a model context window, leaving room for instructions, schema and output.
    public static func chunkTokens(forContextSize size: Int) -> Int {
        max(600, Int(Double(size) * 0.54))
    }

    /// Splits on paragraph boundaries, then sentences, then words, then characters.
    public func chunks(for text: String) -> [String] {
        let paragraphs = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        var pieces: [String] = []
        for paragraph in paragraphs {
            if TokenEstimator.estimate(paragraph) <= maxTokens {
                pieces.append(paragraph)
            } else {
                pieces.append(contentsOf: split(paragraph))
            }
        }
        return pack(pieces, separator: "\n")
    }

    private func split(_ paragraph: String) -> [String] {
        var result: [String] = []
        for sentence in Self.sentences(in: paragraph) {
            if TokenEstimator.estimate(sentence) <= maxTokens {
                result.append(sentence)
                continue
            }
            var words: [String] = []
            for word in sentence.split(separator: " ").map(String.init) {
                if TokenEstimator.estimate(word) <= maxTokens {
                    words.append(word)
                } else {
                    words.append(contentsOf: hardSplit(word))
                }
            }
            result.append(contentsOf: pack(words, separator: " "))
        }
        return pack(result, separator: " ")
    }

    private func hardSplit(_ word: String) -> [String] {
        var parts: [String] = []
        var current = ""
        var weight = 0.0
        for character in word {
            let w = character.unicodeScalars.reduce(0.0) { $0 + TokenEstimator.weight(of: $1) }
            if weight + w > Double(maxTokens), !current.isEmpty {
                parts.append(current)
                current = ""
                weight = 0
            }
            current.append(character)
            weight += w
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }

    private func pack(_ pieces: [String], separator: String) -> [String] {
        var chunks: [String] = []
        var current: [String] = []
        var tokens = 0
        for piece in pieces {
            let cost = TokenEstimator.estimate(piece) + 1
            if tokens + cost > maxTokens, !current.isEmpty {
                chunks.append(current.joined(separator: separator))
                current = []
                tokens = 0
            }
            current.append(piece)
            tokens += cost
        }
        if !current.isEmpty { chunks.append(current.joined(separator: separator)) }
        return chunks
    }

    static func sentences(in text: String) -> [String] {
        let terminators: Set<Character> = [".", "!", "?", "؟", "。", "！", "？", "۔"]
        var result: [String] = []
        var current = ""
        var previousWasTerminator = false
        for character in text {
            if previousWasTerminator, character.isWhitespace {
                result.append(current)
                current = ""
                previousWasTerminator = false
                continue
            }
            current.append(character)
            previousWasTerminator = terminators.contains(character)
            if character == "。" || character == "！" || character == "？" {
                result.append(current)
                current = ""
                previousWasTerminator = false
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}
