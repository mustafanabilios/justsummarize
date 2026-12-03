import Foundation

public struct ReadableArticle: Sendable, Equatable {
    public var title: String
    public var text: String
    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }
}

/// A small readability-style extractor: drop page chrome, then keep the densest text block.
public enum Readability {
    public static func extract(html: String) -> ReadableArticle {
        let root = HTMLParser.parse(html)
        let title = findTitle(in: root)
        prune(root)

        var best: HTMLNode?
        let semantic = root.descendants { $0.tag == "article" || $0.tag == "main" || $0.attributes["role"] == "main" }
        if let candidate = semantic.max(by: { $0.textLength < $1.textLength }), candidate.textLength >= 250 {
            best = candidate
        }
        if best == nil { best = densestBlock(in: root) }
        var text = render(best ?? root)
        if text.count < 250 {
            let whole = render(root.descendants { $0.tag == "body" }.first ?? root)
            if whole.count > text.count { text = whole }
        }
        return ReadableArticle(title: title, text: text)
    }

    private static let removedTags: Set<String> = [
        "script", "style", "noscript", "template", "svg", "nav", "footer", "aside", "form",
        "button", "iframe", "select", "dialog", "head",
    ]
    private static let junkTokens: Set<String> = [
        "comment", "comments", "sidebar", "footer", "navbar", "nav", "menu", "promo", "advert", "ads", "ad",
        "share", "sharing", "social", "related", "newsletter", "cookie", "cookies", "popup", "modal", "breadcrumb", "subscribe",
    ]
    private static let protectedTags: Set<String> = ["#root", "html", "body", "article", "main"]

    private static func prune(_ node: HTMLNode) {
        node.children.removeAll { child in
            guard case .element(let element) = child else { return false }
            if removedTags.contains(element.tag) { return true }
            if protectedTags.contains(element.tag) { return false }
            if element.attributes["aria-hidden"] == "true" { return true }
            let marker = (element.attributes["class"] ?? "") + " " + (element.attributes["id"] ?? "")
            let tokens = marker.lowercased().split { !$0.isLetter }.map(String.init)
            // A long block with a suspicious class is probably the layout wrapper, not junk.
            return tokens.contains { junkTokens.contains($0) } && element.paragraphLength < 600
        }
        for case .element(let element) in node.children { prune(element) }
    }

    private static func densestBlock(in root: HTMLNode) -> HTMLNode? {
        var best: (node: HTMLNode, score: Double)?
        for node in root.descendants({ _ in true }) {
            var score = 0.0
            for case .element(let child) in node.children {
                if ["p", "pre", "blockquote", "li"].contains(child.tag) {
                    score += Double(child.textLength)
                } else {
                    for case .element(let grandchild) in child.children where grandchild.tag == "p" {
                        score += Double(grandchild.textLength) * 0.5
                    }
                }
            }
            guard score > 0 else { continue }
            score *= 1.0 - node.linkDensity
            if score > (best?.score ?? 0) { best = (node, score) }
        }
        return best?.node
    }

    private static func findTitle(in root: HTMLNode) -> String {
        let metas = root.descendants { $0.tag == "meta" }
        if let og = metas.first(where: { $0.attributes["property"] == "og:title" })?.attributes["content"], !og.isEmpty {
            return collapse(og)
        }
        for tag in ["title", "h1"] {
            if let node = root.descendants({ $0.tag == tag }).first {
                let value = collapse(node.rawText)
                if !value.isEmpty { return value }
            }
        }
        return ""
    }

    private static let blockTags: Set<String> = [
        "p", "div", "section", "article", "main", "h1", "h2", "h3", "h4", "h5", "h6", "li", "ul", "ol",
        "blockquote", "pre", "table", "tr", "br", "figure", "figcaption", "header", "body", "dt", "dd",
    ]

    private static func render(_ node: HTMLNode) -> String {
        var buffer = ""
        append(node, to: &buffer)
        let lines = buffer.split(separator: "\n").map { collapse(String($0)) }
            .filter { !$0.isEmpty && $0 != "•" }
        return lines.joined(separator: "\n")
    }

    private static func append(_ node: HTMLNode, to buffer: inout String) {
        for child in node.children {
            switch child {
            case .text(let value):
                // Source newlines are layout, not structure.
                buffer += value.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
            case .element(let element):
                let isBlock = blockTags.contains(element.tag)
                if isBlock { buffer += "\n" }
                if element.tag == "li" { buffer += "• " }
                if element.tag == "td" || element.tag == "th" { buffer += " " }
                append(element, to: &buffer)
                if isBlock { buffer += "\n" }
            }
        }
    }

    static func collapse(_ s: String) -> String {
        s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

final class HTMLNode {
    enum Child {
        case text(String)
        case element(HTMLNode)
    }

    let tag: String
    let attributes: [String: String]
    var children: [Child] = []

    init(tag: String, attributes: [String: String] = [:]) {
        self.tag = tag
        self.attributes = attributes
    }

    var rawText: String {
        children.map {
            switch $0 {
            case .text(let t): t
            case .element(let e): e.rawText
            }
        }.joined()
    }

    var textLength: Int {
        children.reduce(0) {
            switch $1 {
            case .text(let t): $0 + t.trimmingCharacters(in: .whitespacesAndNewlines).utf8.count
            case .element(let e): $0 + e.textLength
            }
        }
    }

    var paragraphLength: Int {
        descendants { $0.tag == "p" }.reduce(0) { $0 + $1.textLength }
    }

    var linkDensity: Double {
        let total = textLength
        guard total > 0 else { return 0 }
        let linked = descendants { $0.tag == "a" }.reduce(0) { $0 + $1.textLength }
        return min(1, Double(linked) / Double(total))
    }

    func descendants(_ matches: (HTMLNode) -> Bool) -> [HTMLNode] {
        var found: [HTMLNode] = []
        var stack: [HTMLNode] = [self]
        while let node = stack.popLast() {
            if matches(node) { found.append(node) }
            for case .element(let child) in node.children.reversed() { stack.append(child) }
        }
        return found
    }
}

/// A forgiving tag-soup parser. It only needs to be good enough to find article text.
enum HTMLParser {
    private static let voidTags: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"]
    private static let rawTags: Set<String> = ["script", "style"]
    private static let maximumDepth = 120

    static func parse(_ html: String) -> HTMLNode {
        let bytes = Array(html.utf8)
        let root = HTMLNode(tag: "#root")
        var stack: [HTMLNode] = [root]
        var index = 0
        var textStart = 0

        func flushText(upTo end: Int) {
            guard end > textStart else { return }
            let value = HTMLEntities.decode(String(decoding: bytes[textStart..<end], as: UTF8.self))
            stack[stack.count - 1].children.append(.text(value))
        }

        func find(_ needle: [UInt8], from start: Int) -> Int? {
            guard needle.count <= bytes.count else { return nil }
            var i = start
            while i <= bytes.count - needle.count {
                var matched = true
                for j in 0..<needle.count where lowered(bytes[i + j]) != needle[j] {
                    matched = false
                    break
                }
                if matched { return i }
                i += 1
            }
            return nil
        }

        while index < bytes.count {
            guard bytes[index] == UInt8(ascii: "<"), index + 1 < bytes.count else {
                index += 1
                continue
            }
            let next = bytes[index + 1]
            if next == UInt8(ascii: "!") || next == UInt8(ascii: "?") {
                flushText(upTo: index)
                if index + 3 < bytes.count, bytes[index + 2] == UInt8(ascii: "-"), bytes[index + 3] == UInt8(ascii: "-") {
                    index = find(Array("-->".utf8), from: index + 4).map { $0 + 3 } ?? bytes.count
                } else {
                    index = find([UInt8(ascii: ">")], from: index + 2).map { $0 + 1 } ?? bytes.count
                }
                textStart = index
                continue
            }
            let closing = next == UInt8(ascii: "/")
            let nameStart = index + (closing ? 2 : 1)
            guard nameStart < bytes.count, isLetter(bytes[nameStart]) else {
                index += 1
                continue
            }
            flushText(upTo: index)
            // Find the end of the tag, ignoring ">" inside quoted attribute values.
            var end = nameStart
            var quote: UInt8 = 0
            var previousSignificant: UInt8 = 0
            while end < bytes.count {
                let b = bytes[end]
                if quote != 0 {
                    if b == quote { quote = 0 }
                } else if (b == UInt8(ascii: "\"") || b == UInt8(ascii: "'")) && previousSignificant == UInt8(ascii: "=") {
                    quote = b
                } else if b == UInt8(ascii: ">") {
                    break
                }
                if !isSpace(b) { previousSignificant = b }
                end += 1
            }
            var nameEnd = nameStart
            while nameEnd < end, !isSpace(bytes[nameEnd]), bytes[nameEnd] != UInt8(ascii: "/") { nameEnd += 1 }
            let name = String(decoding: bytes[nameStart..<nameEnd], as: UTF8.self).lowercased()
            index = min(end + 1, bytes.count)
            textStart = index

            if closing {
                if let position = stack.lastIndex(where: { $0.tag == name }), position > 0 {
                    stack.removeSubrange(position...)
                }
                continue
            }
            // Implicitly close sibling paragraphs and list items.
            if (name == "p" || name == "li"), stack.count > 1, stack[stack.count - 1].tag == name {
                stack.removeLast()
            }
            let attributes = parseAttributes(String(decoding: bytes[nameEnd..<end], as: UTF8.self))
            let node = HTMLNode(tag: name, attributes: attributes)
            stack[stack.count - 1].children.append(.element(node))
            if rawTags.contains(name) {
                let close = find(Array("</\(name)".utf8), from: index) ?? bytes.count
                index = find([UInt8(ascii: ">")], from: close).map { $0 + 1 } ?? bytes.count
                textStart = index
                continue
            }
            let selfClosing = end > nameStart && bytes[end - 1] == UInt8(ascii: "/")
            if !voidTags.contains(name), !selfClosing, stack.count < maximumDepth {
                stack.append(node)
            }
        }
        flushText(upTo: bytes.count)
        return root
    }

    private static func parseAttributes(_ source: String) -> [String: String] {
        var result: [String: String] = [:]
        let characters = Array(source)
        var i = 0
        while i < characters.count {
            while i < characters.count, characters[i].isWhitespace || characters[i] == "/" { i += 1 }
            var name = ""
            while i < characters.count, !characters[i].isWhitespace, characters[i] != "=", characters[i] != "/" {
                name.append(characters[i])
                i += 1
            }
            while i < characters.count, characters[i].isWhitespace { i += 1 }
            var value = ""
            if i < characters.count, characters[i] == "=" {
                i += 1
                while i < characters.count, characters[i].isWhitespace { i += 1 }
                if i < characters.count, characters[i] == "\"" || characters[i] == "'" {
                    let quote = characters[i]
                    i += 1
                    while i < characters.count, characters[i] != quote {
                        value.append(characters[i])
                        i += 1
                    }
                    i += 1
                } else {
                    while i < characters.count, !characters[i].isWhitespace {
                        value.append(characters[i])
                        i += 1
                    }
                }
            }
            if !name.isEmpty { result[name.lowercased()] = HTMLEntities.decode(value) }
        }
        return result
    }

    private static func lowered(_ b: UInt8) -> UInt8 { (65...90).contains(b) ? b + 32 : b }
    private static func isLetter(_ b: UInt8) -> Bool { (65...90).contains(b) || (97...122).contains(b) }
    private static func isSpace(_ b: UInt8) -> Bool { b == 32 || b == 9 || b == 10 || b == 13 }
}

public enum HTMLEntities {
    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "mdash": "—", "ndash": "–",
        "hellip": "…", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "copy": "©", "reg": "®",
        "trade": "™", "bull": "•", "middot": "·", "deg": "°", "plusmn": "±", "times": "×", "divide": "÷",
        "euro": "€", "pound": "£", "laquo": "«", "raquo": "»", "micro": "µ", "le": "≤", "ge": "≥",
        "eacute": "é", "egrave": "è", "agrave": "à", "ccedil": "ç", "uuml": "ü", "ouml": "ö", "auml": "ä",
        "ntilde": "ñ", "aacute": "á", "iacute": "í", "oacute": "ó", "uacute": "ú", "atilde": "ã", "szlig": "ß",
    ]

    public static func decode(_ input: String) -> String {
        guard input.contains("&") else { return input }
        var output = ""
        output.reserveCapacity(input.count)
        var rest = Substring(input)
        while let amp = rest.firstIndex(of: "&") {
            output += rest[..<amp]
            rest = rest[rest.index(after: amp)...]
            guard let semi = rest.prefix(12).firstIndex(of: ";") else {
                output += "&"
                continue
            }
            let body = String(rest[..<semi])
            var decoded: String?
            if body.hasPrefix("#x") || body.hasPrefix("#X") {
                decoded = UInt32(body.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String($0) }
            } else if body.hasPrefix("#") {
                decoded = UInt32(body.dropFirst()).flatMap(Unicode.Scalar.init).map { String($0) }
            } else {
                decoded = named[body]
            }
            if let decoded {
                output += decoded
                rest = rest[rest.index(after: semi)...]
            } else {
                output += "&"
            }
        }
        output += rest
        return output
    }
}
