# Legenda: live Portuguese for the Brilliant app on macOS

Status: approved on 2026-12-27. Nothing is built yet.
"Legenda" (caption) is a working name. I avoided "Brilliant" in the name because that is their trademark.

## Why

You study on Brilliant, and everything is in English. You want to spend your effort on the lesson, not on the language. The App Store pages I found list English as Brilliant's only language.

**It works if** you can do a whole lesson reading and hearing Portuguese, and you stop noticing the translator.

**It fails if** the Portuguese covers a button or an answer, flickers, arrives after you have already read the English, or changes the meaning of an exercise.

## What you asked for

- Portuguese in place of English, live, on macOS
- Excellent UI and motion, in white and blue
- Free models from Hugging Face for translation and voice-over
- Apple's instant translation together with the Hugging Face model

## What you see

```
 ┌─ Brilliant ───────────────────────────────────────────┐
 │                                                       │
 │        Introdução aos modelos de linguagem     (som)  │
 │                                                       │
 │        Ultimamente, parece que modelos de IA          │
 │        generativa como ChatGPT e Midjourney    (som)  │
 │        estão em toda parte.                           │
 │                                                       │
 │                   [ Continuar ]                       │
 │                                                       │
 │          ╭───────────────────────────────╮            │
 │          │ ● Português   ▶   ⏸   ⚙       │            │
 │          ╰───────────────────────────────╯            │
 └───────────────────────────────────────────────────────┘
```

**On the lesson**
- Portuguese covers each English paragraph, using the same place, size, text color and background.
- Clicks, drags and scrolls go straight through to Brilliant.
- Hold the right Option key to see the English. Release it to go back.
- Formulas, numbers, single letters and code stay as they are.

**The pill** (white, blue accents, draggable, remembers its place)
- On/off for translation, with a status dot
- Play or stop the voice-over
- "Ver em inglês nesta tela": shows the English until the screen changes, for word puzzles
- Settings

**Voice-over**
- Play reads the screen from top to bottom and highlights the current sentence in soft blue.
- A small speaker icon appears beside a paragraph when the pointer is near it. Clicking it reads only that paragraph.
- Changing screen stops the voice. Automatic reading exists in settings and is off by default.

**First launch**, three short steps in Portuguese:
1. Allow screen recording, with a plain reason
2. Download Apple's English and Portuguese languages
3. Choose whether to download the better translator and the voice. Sizes and license terms are shown first. You can skip this and still translate.

**Motion**
- Portuguese fades in over 180 ms.
- When the better translation arrives, only changed paragraphs crossfade, over 250 ms, and only once.
- The overlay hides at once while content scrolls or moves, then returns.
- The pill expands with a soft spring. The system "Reduce motion" setting turns movement into simple fades.

**Color:** white surfaces, blue `#1F6BFF` for actions, pale blue `#EAF1FF` for highlights. Translated text keeps Brilliant's own color so it stays readable. The dark-mode pill is deep navy with the same blue.

## How it works

1. **Find the window.** Follow Brilliant's position and size. Hide the overlay when Brilliant is hidden, minimized or behind another window.
2. **Capture only that window** with ScreenCaptureKit. Legenda's own overlay is never captured, so it cannot translate itself. Images stay in memory and are never saved.
3. **Detect change by area, not by whole screen.** Brilliant's mascot can animate all the time, so waiting for the full window to be still might never finish. A text area is read once it has been still for 250 ms.
4. **Read the English** with Apple Vision, and join lines into paragraphs by size, alignment and spacing.
5. **Translate twice.** Check the saved translations first, then show Apple's result, then replace it with TranslateGemma's.
6. **Draw.** Portuguese usually needs more room than English. In order: use free space, tighten line spacing, shrink the text to 85% at most. If it still does not fit, keep the English and show the Portuguese when the pointer is over it.
7. **Speak** with Kokoro, one sentence at a time, preparing the next sentence while the current one plays.

If the screen changes during a translation, the late result is saved but never drawn on the new screen. A paragraph being read aloud does not change its text until it finishes.

### Models

| Job | Choice | Notes |
|---|---|---|
| Instant translation | Apple Translation | Free, on the Mac |
| Better translation, 24 GB memory or more | TranslateGemma 12B, 4-bit | About 6.7 GB download |
| Better translation, 16 to 23 GB | TranslateGemma 4B, 4-bit | Size to confirm before download |
| Under 16 GB | Apple only | You can override this in settings |
| Voice | Kokoro 82M | Brazilian voices: `pf_dora`, `pm_alex`, `pm_santa` |
| Voice to compare | Qwen3-TTS 0.6B | Supports Portuguese; Brazilian accent not promised |
| Voice fallback | Apple's built-in voice | Used until Kokoro is downloaded |

The memory limits are my estimates and must be checked on your Mac. A model unloads after 5 minutes without use.

### Preparing text for the voice

The Swift version of Kokoro looks words up in a Portuguese pronunciation list and skips digits and symbols. Without extra work, "33%" would be silent. Legenda therefore:
- writes numbers, percentages and simple math as Portuguese words before speaking
- keeps a small, editable pronunciation list for names and English terms such as "ChatGPT" and "token"

The library uses the same word list for `pt` and `pt-br`. I could not confirm that it is Brazilian, so the accent must be judged by ear in step 4. The list's license also needs checking before Legenda is shared with anyone.

### Glossary: a change from what I described earlier

TranslateGemma's prompt format only accepts text and two language codes. It has no place for instructions, so I cannot simply tell it "always use this term" or give it the rest of the screen as context.

Instead, Legenda corrects terms after translation. Each entry holds the English term, the Portuguese you want, and known wrong versions to replace. It starts with common AI, math and programming terms, and you can edit it. A term with no known wrong version is left alone, because automatic replacement would break Portuguese gender and plural.

## When something goes wrong

| Problem | What happens |
|---|---|
| Screen permission missing | The pill explains it and opens the right settings page |
| TranslateGemma fails or is slow | Apple's translation stays. No error over the lesson |
| Text is read with low confidence | The English stays visible |
| Download interrupted | It resumes, and the file is checked before use |
| Voice fails | It switches to Apple's voice |
| Memory pressure | The large model unloads and Apple continues |

## Privacy and rights

- Lesson text stays on the Mac. The internet is used only to download models and languages.
- Saved translations are stored on the Mac, with a button to erase them. There is no lesson export.
- TranslateGemma follows Google's Gemma terms, which you accept before downloading. The Swift libraries use the MIT license.
- This is for personal use. I have not checked Brilliant's terms of service.

## Approaches considered

1. **Apple plus Hugging Face on the Mac. You picked this.** Fast first result, better second one. Costs disk, memory and battery.
2. **Hugging Face only, on the Mac.** Simpler, but every new screen makes you wait.
3. **Hugging Face's online service.** No large download, but free use is limited and lesson text leaves the Mac.

Changing Brilliant directly was ruled out because Legenda has no access to its text. Chrome's Translate on brilliant.org remains a useful free alternative.

## Limits

- Requires an Apple silicon Mac and macOS 26. I guessed your version from the screenshot.
- Text inside moving graphics may stay in English.
- Word puzzles need the "Ver em inglês" button. Legenda does not detect them.
- Not in version 1: other apps, other languages, App Store release, speech input.

## Build and test

- **Swift 6, SwiftUI and AppKit.** Translation uses `mlx-swift-lm`; voice uses `mlx-audio-swift`. Both have the needed models in their code, and their declared requirements are compatible. A real build still has to confirm it.
- **A Mac is required.** This cloud computer runs Linux. Either your Mac connects to this session, or a private GitHub repository builds it on GitHub's macOS 26 machines. Those may use paid minutes.
- **Signing:** use one stable signing identity. Otherwise macOS can ask for screen permission again after each build.
- **Automatic tests:** paragraph joining, text fitting, glossary, numbers as words, saved translations, late results and change detection, using your screenshot as one sample.
- **Tests on your Mac:** position, clicks, motion, speed, memory and voice.

**Targets, not promises:** Apple's Portuguese within 0.7 s of the screen settling. TranslateGemma within 3 s for a paragraph. Voice starting within 1 s once loaded.

### Order of work, with a stop point after each

1. **Proof:** capture Brilliant and place Apple's Portuguese over it. If position or speed is poor, stop and rethink.
2. **Complete live translation:** pill, settings, motion, English key, glossary.
3. **TranslateGemma:** you compare 30 real passages without knowing which engine wrote each one. It stays only if you prefer it in at least 18.
4. **Voice-over:** you listen to Kokoro and Qwen3-TTS and choose.

## Left to the builder

File layout, internal names, change-detection method, how translations are stored, exact springs and shadows.
