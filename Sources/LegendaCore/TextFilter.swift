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
    let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return startsBlock(line) || isAssignment(line) || isReturn(line) || (hasCall(line) && isStatement(line))
}

/// A line that starts by assigning, such as `y = np.array(data)`, and does not go on as a sentence.
/// The left side starts with a lowercase letter, contains "_", or is a single letter.
private func isAssignment(_ line: String) -> Bool {
    let leftSide = #/(?:\p{Ll}[\p{L}\d_.]*|\p{L}[\p{L}\d.]*_[\p{L}\d_.]*|\p{L})(?:\([^()]*\)|\[[^\[\]]*\])?\s*[-+*\/]?=(?!=)/#
    guard let match = line.prefixMatch(of: leftSide) else { return false }
    return !hasAdjacentWords(outsideParentheses(String(line[match.range.upperBound...])))
}

/// A line that returns a value, such as `return a + b`, unlike "return to the lesson".
private func isReturn(_ line: String) -> Bool {
    let keyword = "return "
    return line.hasPrefix(keyword) && !hasAdjacentWords(String(line.dropFirst(keyword.count)))
}

/// Two words with only a space between them, as in "is a".
private func hasAdjacentWords(_ text: String) -> Bool {
    func isWord(_ token: Substring) -> Bool {
        !token.isEmpty && token.allSatisfy { $0.isLetter || $0 == "'" || $0 == "’" }
    }
    let tokens = text.split { $0.isWhitespace }
    return zip(tokens, tokens.dropFirst()).contains { first, second in
        // Punctuation after the second word does not come between the two.
        isWord(first) && isWord(second.prefix { !".,;:!?".contains($0) })
    }
}

/// A line that opens a block, such as `for i in range(10):`.
private func startsBlock(_ line: String) -> Bool {
    guard line.hasSuffix(":") else { return false }
    if line.hasPrefix("def ") || line.hasPrefix("class ") { return true }
    if line.hasPrefix("for ") { return line.contains(" in ") }

    let keyword = line.prefix { $0.isLetter }
    guard keyword == "if" || keyword == "while" else { return false }
    let condition = String(line.dropFirst(keyword.count))
    return condition.contains { "<>≤≥≠".contains($0) }
        || condition.contains("==") || condition.contains("!=")
        || hasCall(condition)
        || words(in: condition).count <= 2
}

/// Whether a line with a call is code rather than a sentence that mentions one.
private func isStatement(_ line: String) -> Bool {
    isSingleCall(line) || line.hasPrefix("return ") || line.hasPrefix("import ")
}

/// The whole line is one call, such as `items.append(x)`.
private func isSingleCall(_ line: String) -> Bool {
    guard let open = line.firstIndex(of: "("),
          line[..<open].contains(where: \.isLetter),
          line[..<open].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." })
    else { return false }
    var depth = 0
    for i in line[open...].indices {
        if line[i] == "(" { depth += 1 }
        if line[i] == ")" { depth -= 1 }
        // The first "(" must close at the very end.
        if depth == 0 { return line.index(after: i) == line.endIndex }
    }
    return false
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
            // The mark keeps "P(A)P(B)" from reading as two words.
            outside.append(character)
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
