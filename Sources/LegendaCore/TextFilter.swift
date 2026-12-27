import Foundation

/// Text read with less confidence than this is ignored.
public let minimumConfidence: Float = 0.5

/// False for text that reads the same in Portuguese: formulas, numbers, single letters and code.
/// Borderline text is translated, because English left in place is the worse mistake.
public func shouldTranslate(_ text: String) -> Bool {
    let longest = words(in: text).map(\.count).max() ?? 0
    return longest >= 2 && !looksLikeCode(text) && !(longest < 3 && hasMathOperator(text))
}

/// Runs of letters. An apostrophe inside a word does not split it.
private func words(in text: String) -> [String] {
    text.replacing("'", with: "").replacing("’", with: "")
        .split { !$0.isLetter }
        .map(String.init)
}

private func looksLikeCode(_ text: String) -> Bool {
    startsBlock(text) || (hasCall(text) && words(in: outsideParentheses(text)).count < 3)
}

/// A line such as `for i in range(10):`.
private func startsBlock(_ text: String) -> Bool {
    let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let keyword = line.prefix { $0.isLetter }
    return line.hasSuffix(":") && ["def", "for", "if", "while", "class"].contains(keyword)
}

/// A name directly followed by "(", other than a plural such as "word(s)".
private func hasCall(_ text: String) -> Bool {
    text.indices.contains { open in
        guard text[open] == "(" else { return false }
        let name = text[..<open].reversed().prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        let rest = text[open...]
        return name.contains { $0.isLetter } && !rest.hasPrefix("(s)") && !rest.hasPrefix("(es)")
    }
}

private func outsideParentheses(_ text: String) -> String {
    var depth = 0
    var outside = ""
    for character in text {
        if character == "(" {
            depth += 1
            outside += " "
        } else if character == ")" {
            depth = max(0, depth - 1)
        } else if depth == 0 {
            outside.append(character)
        }
    }
    return outside
}

/// A hyphen or slash counts only next to a number. Elsewhere it is punctuation.
private func hasMathOperator(_ text: String) -> Bool {
    if text.contains(where: { "=+−×*÷<>≤≥≠≈^√∑".contains($0) }) { return true }
    let characters = text.filter { !$0.isWhitespace }
    return zip(characters, characters.dropFirst()).contains { a, b in
        (a.isNumber && "-/".contains(b)) || ("-/".contains(a) && b.isNumber)
    }
}
