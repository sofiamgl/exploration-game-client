# Client contract

What a game client relies on from this backend. The Godot client copies this folder (and, once they exist, the recorded playthroughs in `tests/Recorded/`) pinned to a backend commit; see `CLIENT_EXPORT_SKETCH.md`.

| File | What it is |
| --- | --- |
| `export.schema.json` | The JSON Schema (draft-07) of a game export, as `app:game:export` writes it. |
| `examples/fixture.json` | A small export that sets every field at least once, for client tests. Kept current by `ContractExampleTest`. |

## Versions

An export carries two numbers (`App\Export\GameExporter`):

* **`formatVersion`**: the shape of the JSON. It changes on any structural change, and the schema pins it (`"const"`), so a client reading an unknown format knows at once. A client should refuse a `formatVersion` it does not know.
* **`rulesVersion`**: the behaviour of the engine. It changes when a rule changes on purpose, and recorded playthroughs are tagged with the one they were recorded under. A client states which `rulesVersion` it implements.

## Reading an export

* Top-level lists are sorted by id; build an id → entity lookup on load. References are ids (`null` for none), always to something in the same export.
* Every field is present. Empty values already carry the engine's meaning: `null` where the engine reads empty as "none" (a cooldown, a use limit, an obstacle condition, a condition slot, a loot bundle), `0`/`false` where it reads it as zero.
* Lists are in the order the engine iterates them. **Never re-sort** (GDScript's `sort_custom` is not stable anyway).
* Texts are raw. A client must:
  * fill the `{variables}` (engine behaviour: what the recorded playthroughs check), **including** `{t.<tag slug>}` (the tag's `displayName`) and `{c.<slug>.<key>}` for a character not in the world yet (read from its template), which the PHP runner happens to fill while rendering;
  * render the BBCode (`[b]`, `[wave]`…), its own business: Godot's `RichTextLabel` understands it natively.
* `developerShortcuts` is for debug builds only.

## Not in the format yet

Interactables, places and populations, world events and their effects (so also a loot bundle's world events), and the Questline. They join in later format versions; `app:game:export` warns when a game uses something the format cannot carry yet.

## Producing one

```bash
docker compose exec php bin/console app:game:fill-slugs          # once: give missing slugs one made from the name
docker compose exec php bin/console app:game:export --out=var/game.json
docker compose exec php bin/console app:game:export --game=<slug> > game.json
```

The export is refused while anything the client binds scenes or art to has no slug (stats, characters, parties, challenges, location and resource tags), and the problems are listed.
