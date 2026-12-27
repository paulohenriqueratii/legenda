import LegendaCore
import Testing

@Test(arguments: ["Continue", "LLMs are the future!", "True", "Is x = 3 a solution?",
                  "The probability is 33% for each word.", "Why?",
                  "Choose the word(s)", "Select word(s)", "The function print(x) shows a value."])
private func translates(_ s: String) { #expect(shouldTranslate(s)) }

@Test(arguments: ["", " ", "A", "x", "42", "33%", "3.5", "x = 3", "2x + 5 = 11", "P(A|B)",
                  "print(x)", "for i in range(10):", "def add(a, b):",
                  "model = train(data)", "→", "0"])
private func leavesAlone(_ s: String) { #expect(!shouldTranslate(s)) }

// Borderline text goes to the translator: prose punctuation is not math or code.
@Test(arguments: ["Well-known", "and/or", "On/off", "Wi-Fi", "Go - no", "- Go up", "Pick the box(es)",
                  "For example:", "Fortunately, it works:", "We can do it", "Is it 2?",
                  "It's on", "Don’t go", "Answer (in cm)"])
private func translatesProse(_ s: String) { #expect(shouldTranslate(s)) }

// An apostrophe does not split a word, so "a's" is one word of two letters.
@Test private func apostropheKeepsWordWhole() {
    #expect(shouldTranslate("a's"))
    #expect(shouldTranslate("a’s"))
}

@Test(arguments: ["items.append(item)", "print(\"Hello there, my friend\")", "train(model(data))",
                  "while queue:", "class Node:", "if(ready):", "y - 2x", "ab / 4",
                  "is x < 5", "a-b", "n ≠ 10"])
private func leavesMoreCodeAndMathAlone(_ s: String) { #expect(!shouldTranslate(s)) }

// A call or a colon inside a sentence does not make it code.
@Test(arguments: ["Solve f(x)", "Evaluate sin(x).", "Find P(A)", "for example:",
                  "if the model is correct:"])
private func translatesProseThatResemblesCode(_ s: String) { #expect(shouldTranslate(s)) }

@Test(arguments: ["return total", "return a + b", "return x, total", "return f(x)", "for word in sentence:", "if x > 3:", "while True:", "class Model:"])
private func leavesStatementsAlone(_ s: String) { #expect(!shouldTranslate(s)) }

@Test(arguments: ["result = model.predict(x)", "x_train = load_data(path)", "X_train = load_data(path)",
                  "Total_1.value = total", "y = np.array(data)",
                  "total = total + price", "f(x) = sin(x)", "P(A and B) = P(A)P(B)"])
private func leavesAssignmentsAlone(_ s: String) { #expect(!shouldTranslate(s)) }

@Test(arguments: ["Solve f(x) = 0", "x = 3 is a solution", "(see f(x))", "(Hint: call print(x) first)"])
private func translatesProseAroundMath(_ s: String) { #expect(shouldTranslate(s)) }

@Test(arguments: ["return to the previous lesson", "Return total", "Result = the final answer",
                  "X_train = the training data"])
private func translatesProseThatStartsLikeCode(_ s: String) { #expect(shouldTranslate(s)) }
