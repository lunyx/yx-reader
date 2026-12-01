# Idea: reading companion ("who is this again?")

> **Status: idea, not planned.** From a Nov 9 2026 discussion. Problem: in novels with thousands of chapters, characters and terms come back long after you last saw them.

## Principles

- **Spoiler-safe by construction:** only use chapters you've already read, up to your current position.
- **Works offline and without AI first;** AI is an optional layer on top.
- **Everything points back to the text,** using text anchors (see [local data](../architecture/local-data.md#positions-in-the-text-reading-progress-bookmarks-highlights-notes)), so every claim can be checked with one tap.

## Layer 1: local mention index (no AI)

As you read, or for downloaded chapters, build a per-novel index of **names and terms**:
- capitalized multi-word phrases that aren't at the start of a sentence ("Li Qiye", "Golden Crow Clan")
- with title patterns ("Young Master Li", "Ancestor …")
- each with the chapters and anchors where it appears

Capitalization doesn't exist in Chinese or Japanese. For those, names come from the translation glossary (see [web recipes and translation](web-recipes-and-translation.md)), word segmentation, or AI extraction.

That enables:
- **Long-press a name → "who is this?" card:** first appearance (with the passage), last seen ("Ch 2,031, 2,408 chapters ago"), how often they appear, and recent passages. Each passage jumps to the text.
- **Re-introduction hints:** when a name that's been absent for hundreds of chapters reappears, show a subtle marker; tap for the card.
- **Appearance timeline** per character (a sparkline across the novel), and a simple **relationship graph** from names that appear in the same paragraphs.
- **User curation:** mark a name as a character or a term, merge aliases ("Young Master Li" = "Li Qiye"), add your own notes. Synced.
- **Full-text search** within a novel's read or downloaded chapters, from the same index.

Source text: chapters are saved through the normal download mechanism when you open them ("Save chapters as you read", on by default; see [schema](../architecture/schema.md)). The index is built from those files, so there's no separate copy. Compressed, that's roughly 10–15 KB per chapter, ~100 MB for a 7,000-chapter novel.

## Layer 2: optional AI

Provider-agnostic interface. The user brings an API key (Anthropic, OpenAI…) or uses a local model on desktop; sign-in through a provider's OAuth if one is offered to third-party apps. Keys go in the OS keychain.

- **Ask questions with citations** ("Who is Zhang Hong and why does he hate the Li clan?"). Retrieve the relevant passages from the layer-1 index, **restricted to chapters already read**, and have the model answer only from them, citing chapters that link to the passages. No need to send thousands of chapters.
- **Character cards "as of chapter N"**, generated on demand from that character's retrieved mentions, cached and refreshed as you read further.
- **"Previously on…" recap** when you return after a break: a summary of the last chapters you read.
- **Cost control:** on demand only, retrieval first, small models for summaries. Pre-summarizing whole novels is too expensive (thousands of chapters × ~10k tokens).
- **Privacy:** text is sent to the chosen provider only when you ask, and clearly labelled.

## Other reader ideas from the same discussion

- Long-press lookup: dictionary, translation, and a per-novel glossary of recurring terms (cultivation realms, sects).
- Prefetch the next few chapters while reading.
- Per-source cleanup rules for junk text (ads, "read on our site" lines), building on the planned find/replace rules.
