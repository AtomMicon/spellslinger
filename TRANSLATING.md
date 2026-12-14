# Translating Don't Stop Shooting

All in-game text of the mod lives in one file:
**[`spellslinger/scripts/spellgun_strings.lua`](spellslinger/scripts/spellgun_strings.lua)**

English is the original (it is in `spellslinger/scripts/spellgun_defs.lua`, fields `name`, `recipe_desc`, `describe`, `quotes`). Every other language is a block in `spellgun_strings.lua`: `L.ru`, `L.zh`, `L.fr`, `L.pt`.

Current translations are drafts and need native speakers. Suggestions are very welcome.

## How to suggest a translation

- **Small fix:** open an issue with the item, the current text and your version.
- **Bigger change:** edit `spellgun_strings.lua` on GitHub (pencil icon) and open a pull request.

You don't need to know Lua: change only the text between the quotes.

## What each field is

| Field | Where you see it |
|---|---|
| `name` | Item name |
| `recipe_desc` | Short line in the crafting menu |
| `describe` | What any character says when examining the item |
| `quotes.WILLOW`, `quotes.WX78`, ... | What that character says instead |
| `msg.LOADED` | Said after a manual reload |
| `msg.OUT_OF_AMMO` | Said when there is no ammo; `%s` is replaced by the ammo name, keep it |

## Style

- Write like the official translation of the game in your language does.
- A pun or a reference in the name or the recipe line is welcome, but only if it sounds natural. A plain, good line beats a forced joke.
- WX-78 speaks in CAPS and drops the final period.
- Wolfgang talks about himself in the third person.
- Keep lines short: they are shown in small speech bubbles.

## Adding a new language

1. Copy the `L.en` + one existing block (for example `L.fr`), rename it to your language code and translate.
2. Map the game's locale code to it in `L.FROM_LOCALE` at the end of the file (codes are in the game's `languages/loc.lua`, for example `de`, `es`, `pl`, `ko`).
3. Add it to the `language` option in `spellslinger/modinfo.lua`.

If that is too much, just send the texts in an issue and they will be added for you.
