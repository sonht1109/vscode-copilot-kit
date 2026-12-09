---
name: doc-writing
description: >-
  Rules for documents that people read: RFCs, specs, design docs, READMEs, runbooks, Markdown files, and Confluence pages. Use whenever you write or edit a document or a Markdown file, or draft text for a wiki page, even if the user does not say "doc". For Confluence pages, also load the `confluence` skill.
---

# Doc Writing

## Style

- Use simple words and short sentences. One idea in each sentence.
- Put the main point first. Then give the details.
- Use a table to compare options. Use a list for steps or for 3 or more parallel items.
- Use a numbered list only when the order is important.
- Keep lists to 2 levels at most.
- Give evidence for each claim about code: `path/to/file.ts:123`.
- Mark a guess as `(assumed)` and add it to the open questions.

## Dashes

Use only the plain hyphen `-`. Do not use the em dash (`—`), the en dash (`–`), or a double hyphen (`--`) as punctuation. People see these as AI-written text.

| Case | Write | Do not write |
| --- | --- | --- |
| Separator in a title or label | `Phase 0 - Agree and measure` | `Phase 0 — Agree and measure` |
| Range | `5-8 days`, `20-30%` | `5 – 8 days`, `20–30%` |
| Break in a sentence | Use a full stop, a colon, or brackets | `X — Y` |

A real title of another page or document keeps its exact text.

Check before you finish:

```sh
grep -n -E '—|–|&mdash;|&ndash;' <file>
```

The result must be empty.

## Markdown

### Alerts

Use these alert blocks to highlight important information in README files or other docs:

> [!NOTE]
> Highlights information that users should take into account, even when skimming.

> [!TIP]
> Optional information to help a user be more successful.

> [!IMPORTANT]
> Crucial information necessary for users to succeed.

> [!WARNING]
> Critical content demanding immediate user attention due to potential risks.

> [!CAUTION]
> Negative potential consequences of an action.

### Diagrams

Use a `mermaid` code block for flows and timelines. Keep node labels short.
