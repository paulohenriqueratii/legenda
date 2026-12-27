# Legenda stage 1: status

Tasks 1 to 6 and 6b are built and reviewed on Linux, with 134 passing tests. Nothing has run on a Mac. Branch: `stage-1-proof`.

**Next:** Task 7 in `docs/superpowers/plans/2026-12-27-legenda-stage-1-proof.md`. It needs macOS 26 and Xcode 26. Start by running `swift test`, because the core has never been built on macOS.

The user chose separate agents: one builds each task, and another reviews it before the next starts.

The code and its tests win over the text of Tasks 1 to 6 in the plan, because reviews changed several rules.

## Notes for the Mac tasks

- Task 10: a block whose translation failed is not returned by apply again; the coordinator must keep and retry pending IDs
- Task 10: do not cancel in-flight translations of blocks that survive the next apply
- Task 10: isBackground must be false or safe outside the image; measure must report a word wider than `width` as not fitting; obstacles must include untranslated texts
- Task 8: pass only windows above Brilliant, without Legenda's own; capture must equal the window with no shadow
- Task 10: mergeRead runs before noteRead
- Task 10: draw Placement.patches; lay text out at fit.size.width, not textBox.width

## Decisions made while building

- plan text amended for T1, T2, T3, T5, T6, T7, T9, T10 before Task 1 — the spec wants no covered or missed text — cost if wrong: small edits in single functions
- commit trailers name the model that actually wrote each commit — accurate attribution — cost if wrong: amend messages
- Task 2: short instructions with a call ("Solve f(x)") and prose ending in a colon ("for example:") must be translated — spec: the lesson is read in Portuguese; the plan's rule was too broad — cost if wrong: a rare code line gets translated
- Task 2: code assignments are recognised by their left side, not by counting words — review showed both real code translated and "Solve f(x) = 0" left in English — cost if wrong: one private function
- Task 4: tests may store the mutating result in a local before #expect — the macro does not compile otherwise — no cost
- Task 5: growth stays in 2-point steps but background is checked every 0.5 point in the growth direction — a 0.5 to 1 point answer-box border must stop growth; spec: never cover an answer — cost if wrong: slightly more sampling
- run a whole-branch review of Tasks 1-6 now — Part B is blocked on a Mac — cost if wrong: one extra review; the final review still covers everything
- new-screen limit is 15% of tiles, not 30% — the real lesson fills about 40 of 192 tiles — cost if wrong: one constant
- a hyphen at a line end is kept when joining — browsers break at hyphens already in the text — cost if wrong: a rare split word is translated badly
- single-line alignment comes from the space around it, not from other lines — the screenshot's card labels were guessed wrong — cost if wrong: one function
- `unread` tiles, a read merger and noteRead(frameTime:) added to the core — needed so old Portuguese cannot show on a new screen — cost if wrong: extra core code
- code lines are never joined together — spec: code stays as it is — cost if wrong: none seen
- a text box may be up to 3 points too tight — Apple's boxes jitter — cost if wrong: one constant
- left as they are: `print(x);`, trailing comments, `import numpy as np`, `len(items) > 0`, "for items in the list, note:", "x = 3 works", under 100 pixels, border touching the box — rare
- Task 6b added (placement logic in the core) and Tasks 8 and 10 rewritten from the review — less waits for a Mac — cost if wrong: one extra core file
- fresh text in a changed area replaces a kept line it overlaps — my I2 rule was wrong and Task 10 builds on it — cost if wrong: one function
- only one or two digits start a numbered item, and an en dash is not a bullet — ordinary sentences were split — cost if wrong: rare lists are joined
- Ruling (Task 10): a freshly read line must never join a line held only because it touches a moving tile — old and new text could become one paragraph and stay hidden — cost if wrong: one condition; add to the plan after Task 6b
- Task 6b: the patch extends up to 3 points to cover English ink outside a tight box — spec: Portuguese replaces the English — cost if wrong: a border within 3 points of text could be covered
- Task 6b: a block with a formula inside its box stays in English — a patch would erase the formula — cost if wrong: one condition
- Task 6b: two separate patches instead of one joined rectangle — my "union" rule could erase an answer's border — cost if wrong: one more rectangle to draw
- Task 6b: text with no room to grow starts at the English left edge — spec: same place — cost if wrong: text in a very tight button is not centered

## Known small gaps, left on purpose

- Task 1: no direct test at the -0.3h and 0.9h gap bounds
- Task 2: `print(x);`, trailing comments, `import numpy as np` and `return total` are translated; "for items in the list, note:" is not
- Task 2: `len(items) > 0` is translated; "x = 3 works" is not
- Task 5: with fewer than 100 pixels one stray pixel can become the ink; antialiasing near the box can stop growth, to check in Task 11
- Task 6: the 1x/2x test proves the formula only; Task 8 and Task 11 must check real displays
- Fix wave: "How can we leverage AI?" grows 4 to 6 points both ways though it is left-aligned; check in Task 11
- Fix wave: a border touching the text box can be crossed; `_x = load(path)` is translated
- Task 6b: the first of two neighbors can take most of the shared space; check in Task 11
