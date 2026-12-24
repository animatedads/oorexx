# JSON and XML in the editor

- **Architecture:** Tom Dyer
- **JSON and XML design and code:** Muse (Meta Muse). Muse wrote everything
  from "Muse's README" on, as delivered on 12 Dec 2026.
- **Taking it into the designer (this first part):** Claude (Opus 5.5),
  12 Dec 2026

## Taken into the designer (v0.43)

- **Files:**
  - `src/OodEditJson.cls` and `src/OodEditXml.cls`, as Muse delivered them;
  - Muse's `test_json_xml.rex` as `tests/t21_json_xml.rex`, with only its
    name changed, so `run_all` runs it.
- **Tests:**
  - Muse's 103 checks pass natively and on ooRexx/WASM.
  - **Live in the editor:** `tests/ood/re04_json` and `re05_xml` type into
    a real OodRichEdit and take proposals with Enter. They pass on
    ooDialog/WASM v0.36.0 and Qt6 v0.17.0, which closes Muse's gap "Not yet
    run in the live Designer". JSON: a double quote opens the keys already
    in the text. XML: `<` opens the tags, with the innermost close first.
    Shots: `re04_*`, `re05_*`.
- **What the live tests found:** on the page, Enter followed quickly by more
  typing reached the editor as one change ("line end, then `"na`"). The
  line end was then inserted raw, with no indent. The fault was in the
  editor, not in Muse's code. The editor now runs each line end in such a
  change as the newline command: the language's indent, and Enter takes an
  open proposal.
- **Pairs (Muse's question):** the editor uses `pairs` only to mark the
  matching bracket at the caret, by depth. A pair whose two characters are
  the same (a quote) cannot be matched that way, so leaving quotes out was
  right. On XML, `<` shows as unmatched while a tag is being typed.
- **Choosing a language:** `src/OodLanguages.cls` registers rexx, json and
  xml by file type (`.OodLanguages~forFile("people.json")`) and makes an
  editor one (`.OodLanguages~use(editor, "json")`), loading the package on
  first use. The studio's documents (next) use it. Muse's proposed
  `plugins/index.txt` entry is therefore not needed: JSON and XML are part
  of the editor, not a plugin.
- **Licence (v0.44):** the same as the rest of the designer, by Tom Dyer's
  decision of 12 Dec 2026: the Common Public License v1.0, copyright Tom
  Dyer. `tools/licence.rex` has put ooRexx's notice at the top of the
  three files. Below the notice, each file is still as Muse wrote it,
  including Muse's own header naming the authors.

---

# Muse's README


Highlighting and completion for JSON and XML files in OodRichEdit, the
Designer's advanced editor control. Two languages (`OodJsonLanguage`,
`OodXmlLanguage`) and two completion providers (`OodJsonCompletion`,
`OodXmlCompletion`), plugging into the editor's existing language and
assist infrastructure exactly as the ooRexx language does.

Architecture: Tom Dyer. Language/assist infrastructure: Claude (Opus 5.5).
JSON/XML design and code: Muse (Meta Muse), at Tom's invitation.

## Files

| File | What it is |
|---|---|
| `OodEditJson.cls` | `OodJsonLanguage`, `OodJsonCompletion`, `::routine oodUseJson` |
| `OodEditXml.cls` | `OodXmlLanguage`, `OodXmlCompletion`, `::routine oodUseXml` |
| `test_json_xml.rex` | Headless tests (103 checks), no dialog |
| `README.md` | This file |

Both class files require `OodEditLang.cls` and `OodEditAssist.cls` (at the
end of the file, estate idiom) and belong alongside the other editor
classes. Nothing in the Designer package was changed to make them.

## How to use

Mirror `oodUseRexx`: hand the editor to the routine and it sets the
language and puts the completion provider first in the broker's list. Each
routine answers the language object.

```rexx
call oodUseJson(editor)    -- or: call oodUseXml(editor)
...
::requires "OodEditJson.cls"
::requires "OodEditXml.cls"
```

## Style mapping

Only the editor's existing style names are used (a new name would render
as plain text colour).

JSON:

| Construct | Style |
|---|---|
| Object key (a string whose next non-blank character is a colon) | `directive` |
| Other strings | `string` |
| Numbers (`-1.5e+2` and friends) | `number` |
| `true`, `false`, `null` | `keyword` |
| Punctuation `{ } [ ] : ,` | `operator` |

Backslash escapes are honoured, so `\"` does not end a string. A line that
ends inside an unterminated string carries the state `"string"`; the next
line continues the string run until its closing quote. Valid JSON has no
literal newline in a string, but text being typed often does.

XML:

| Construct | Style |
|---|---|
| Tag brackets and name (`<name`, `</name`, `>`, `/>`) | `keyword` |
| Attribute name | `directive` |
| Attribute value, CDATA content | `string` |
| Comment `<!-- ... -->` | `comment` |
| Processing instruction `<? ... ?>`, declaration `<!DOCTYPE ...>` | `directive` |
| Entity/character reference (`&amp;`, `&#65;`, `&#x41;`) | `number` |
| `=` in a tag | `operator` |
| Text content | (gap: renders as `text`) |

Constructs that run over lines carry a state the next line resumes from:
`comment`, `cdata`, `pi`, `decl` (inside `<!...>`, with the quote appended
while inside a quoted part, e.g. `decl"`), `tag` (inside `<...>`), and
`tag"` / `tag'` inside a quoted attribute value, remembering which quote.

Indent: two extra spaces after a line ending in `{` or `[` (JSON), or
after a line that opens more elements than it closes (XML, counting start
tags against end tags on that line, ignoring comments, CDATA, processing
instructions, declarations, quoted values and self-closing tags). Neither
language dedents a closing line; `indentAfter` only says what the next
line starts with, as with the ooRexx language.

Pairs: `"{}[]"` (JSON) and `"<>"` (XML). Quotes are not included: how
`pairs` is consumed was not in the editor sources available while writing
this, so whether a same-character pair is supported is unknown, and an
unsupported entry could misbehave. One edit each if it is supported.

## Completion behaviour

Both providers check the request's language first and stay silent for any
other, have `minPrefix` 0 (Ctrl+Space always works), and never throw on
malformed, mid-typing text.

JSON (provider id `json`, opens by itself after `"`):

- Inside a string: object keys already used in the document that match the
  typed prefix, kind `WORD`, detail "key in the text". Consistent key
  spelling is the point. Proposals replace the prefix with the bare key
  name (the opening quote is already typed) and are sorted. The key being
  typed is not proposed to itself. Keys are proposed as written, escapes
  and all, so accepting one cannot break the string it lands in.
- Outside a string: `true`/`false`/`null` matching the prefix, kind
  `KEYWORD`. Nothing else: keys are not offered without their quote.

XML (provider id `xml`, opens by itself after `<`):

- After `<`: tag names already used in the document matching the prefix,
  kind `KEYWORD`, detail "tag in the text", sorted; and first, when there
  is an unclosed element and the prefix matches it, the closing form
  `/name>` for the innermost open element, detail "close <name>".
- After `</`: the innermost close as `name>` (detail "close <name>"),
  then other used tag names as `name>`.
- Inside a start tag, after the tag name and a blank: attribute names
  already used in the document matching the prefix, kind `WORD`, detail
  "attribute in the text", excluding attributes already present in the
  tag being typed. Nothing is offered inside a quoted value, after `=`,
  or in an end tag.

Finding the innermost open element and the caret's context uses a tolerant
scan of the text before the caret: comments, CDATA sections, processing
instructions and declarations are skipped, self-closing tags open
nothing, quoted attribute values are honoured, and an end tag pops the
stack to its match. Prefix matching is caseless; the harvested spelling
is what gets inserted.

## Test record

`test_json_xml.rex`, run headlessly under local ooRexx 5.3.0 from a folder
containing the two new files plus `OodEditLang.cls`, `OodEditAssist.cls`,
`OodEditModel.cls` and `OodEditGuard.cls` copied from the Designer
sources (v0.41): **103 checks, all pass, exit 0**. Coverage: JSON key/string/number/literal/punctuation
styles, escaped quotes, unterminated-string state across lines, indent,
keywords, pairs, wordChars; XML tags, attributes, both quote kinds,
self-closing tags, comment/CDATA/PI/declaration/tag/attribute-value
state across lines, entities, text gaps, indent; both providers'
harvesting, prefix filtering, closing-tag and attribute proposals,
silence for the other language, malformed-input survival; and the
`oodUseJson`/`oodUseXml` wiring against a fake editor.

The providers and languages themselves do not touch the guard classes;
proposals still pass through the editor's guards at PROPOSE, as every
provider's do.

## Proposed plugins/index.txt entry

For the Designer owner to consider; nothing was edited. One plugin, both
languages, in the format of the existing entries:

```
plugin jsonxml
  class = OodJsonXmlPlugin
  main = jsonxml/OodEditJson.cls
  files = jsonxml/OodEditJson.cls jsonxml/OodEditXml.cls
  provides = languages completion
  title.en = JSON and XML for the editor
  title.de = JSON und XML im Editor
  summary.en = Highlighting and completion for JSON and XML files: object keys, tags and attributes from the text itself, and the closing tag of the innermost open element.
  summary.de = Hervorhebung und Vervollstaendigung fuer JSON- und XML-Dateien: Objektschluessel, Marken und Attribute aus dem Text selbst, dazu die schliessende Marke des innersten offenen Elements.
```

`OodJsonXmlPlugin` does not exist yet: the deliverables are the language
and provider classes plus the `oodUseJson`/`oodUseXml` routines, and the
plugin-loader interface was not among the sources available here. The
entry therefore assumes either a thin wrapper class of that name (calling
the two routines) added by the Designer owner, or a loader that can take
language/provider files directly. That is the one integration piece this
submission cannot settle on its own.

## Honest gaps

- Not yet run in the live Designer or the WASM playground: headless tests
  only. Highlighting in a real OodRichEdit, the completion popup, and
  pair insertion are unexercised.
- No schema awareness: no JSON Schema, DTD or XML Schema. Completion is
  harvested from the document itself, so a brand-new document offers only
  the JSON literals until keys/tags/attributes exist in the text.
- JSON key detection is the colon lookahead: a string in an array
  followed by a colon (invalid JSON) would still colour as a key, and a
  key whose string was left unterminated on the previous line colours as
  `string`, not `directive`, on both lines.
- XML declarations: the scan stops at the first unquoted `>`, so a
  doctype internal subset (`<!DOCTYPE greeting [ <!ENTITY x "y"> ]>`)
  ends the directive run early; the rest renders as text. Bracket depth
  is not tracked, within or across lines.
- XML namespaces are treated as name characters (the colon), with no
  validation. Entities inside attribute values are part of the value's
  `string` run, not styled separately.
- The tolerant completion scan may harvest names from malformed tags or
  unquoted attribute values. It aims to be useful mid-typing, not to
  parse.
- Ctrl+Space in plain XML text (not after `<`) offers nothing; likewise
  JSON keys are only offered inside a string.
