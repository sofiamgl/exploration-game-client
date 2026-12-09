# Client contract

What a game client relies on from this backend. The Godot client copies this folder, pinned to a backend commit; see `CLIENT_EXPORT_SKETCH.md`.

| File | What it is |
| --- | --- |
| `export.schema.json` | The JSON Schema (draft-07) of a game export, as `app:game:export` writes it. |
| `examples/fixture.json` | A small export that sets every field at least once, for client tests. Kept current by `ContractExampleTest`. |
| `recorded/<name>/` | Recorded playthroughs: a script of player steps and what the reference engine answered after each. A port passes one when it answers the same. See below. |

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

## Recorded playthroughs

Each `recorded/<name>/` holds a `script.json`, written by hand, and an `expected.jsonl`, written by `app:recorded:record` and checked by `RecordedPlaythroughsTest`.

**The script.** `{"description": "…", "game": "<export, from this directory; game.json by default>", "steps": [...]}`. A step is an `op` plus its fields, and optionally `rolls`: the values the step's random draws come up with, in order. Ids are template ids from the export.

| `op` | Fields | What it does |
| --- | --- | --- |
| `newWorld` | | Starts a world from the game's settings (starting party, opening challenge) and enters it. |
| `selectParty` | `party` | Makes the party the world's active one. |
| `selectChallenge` | `challenge` | Selects the challenge for the next run, if it is open to the party (and to the interactable it is at, whose context counts). |
| `enterInteractable` | `interactable`, `instance` (optional, `"<place id>:<number>"`) | Walks up to an interactable, or to one instance of a populated one. When exactly one of its challenges is open, selects it (its message opens the run's messages); otherwise none is selected until `selectChallenge`. |
| `leaveInteractable` | | Walks away: the run is no longer entered through anything. |
| `play` | `action`, `powers` | Takes the action. `powers` is `[{"character", "effect"}]`: the powers chosen in the interrupt, applied in that order, each on offer to that member for this action, one per member. |
| `abandon` | | Throws the current run away. |
| `finish` | | Folds a run that has ended into the world (toll, loot, story tags), then resolves the world events its loot earned, one after another, and any listener that fires. Again folds nothing in, but checks the listeners again. |
| `startEvent` | `event` | Starts a world event between runs: one always available, or one the interactable the party is at offers, whose conditions hold. It resolves at once, or stops at the first effect that asks something (`waiting`). Then listeners, and a challenge an event asked for is entered. |
| `answer` | `input` | Answers the event waiting on the player and carries on with it. `{"text": "…"}` for a text, `{"partyId": n}` for the party to lead, `{"removeCharacterId": n}` for who leaves a full party (template ids). The roster and equipment screens take one change per answer, as the web forms post them: `{"add": {"<character>": <party>}}`, `{"remove": {…}}`, `{"move": {…}}` or `{"confirm": 1}` for the roster; `{"equip": {"<character>": <power>}}`, `{"unequip": {…}}` or `{"confirm": 1}` for equipment. A change that cannot be made (a locked member, a power nobody carries) changes nothing. An answer that does not do is asked again. |
| `continue` | | From a finished run to the next one in the same world. |

**Refusals.** An operation either does what it says or refuses and changes nothing. The refusal is part of the answer:

| Refusal | When |
| --- | --- |
| `no-world` | Anything but `newWorld` before a world exists. |
| `unknown-party`, `unknown-challenge`, `unknown-interactable`, `unknown-event` | The id names nothing in the export. |
| `event-unavailable` | The event cannot be started from here (not always available, nor offered by the interactable the party is at), or its prerequisite does not hold. |
| `event-rejected` | One of the event's effects could not apply (a full party that rejects, a party to lead with no candidates…), so none did: the world is as it was. |
| `no-event-waiting` | `answer` with no event waiting on the player. |
| `interactable-unavailable` | The party cannot walk up to it: not in the world, at another location, its prerequisite fails; a populated interactable asked for as itself; an instance no population gives. |
| `challenge-unavailable` | The challenge's prerequisite does not hold for the active party. |
| `run-finished` | Selecting while a finished run waits to be continued. |
| `run-in-progress` | Selecting a party or challenge, walking up to or away from an interactable, or starting or answering a world event, after the run's first move, until it is finished. |
| `run-forced` | Selecting, starting an event, or abandoning, while the run is forced (a forced opening challenge). Checked before `run-in-progress`. |
| `no-challenge` | Playing with no challenge selected. |
| `run-over` | Playing a run that has been won, lost or finished. |
| `action-unavailable` | The action is not among the run's active actions (locked, cooling down, spent, inactive, or not this challenge's). |
| `power-not-offered` | A chosen power is not on offer to that member for this action, or a member chose twice. |
| `run-not-over` | Finishing a run that has not ended. |
| `run-not-finished` | Continuing before the run is finished. |

**The answers.** `expected.jsonl` starts with a header, `{"rulesVersion": n}`, then one line per step:

* `step`, `op`: which step.
* `refusal`: one of the above, or `null` when done.
* `worldEvents`: ids of the world events a `finish` earned as loot (it also resolved them).
* `told`: what world events said during the step, in order (an effect's message, once its event was saved), variables filled; a forced challenge an event entered opens with them instead.
* `waiting`: what the world event waiting on the player asks, as the step left it, or `null`: `event` and `effect` (ids), `type`, and by type: `text`: `prompt` (the question, as messages), `character`, `textKey`, `value` (what was typed, else the current value), `maxLength`, `error` (`null`, `empty` or `too-long`); `party`: `candidates` (party ids); `remove-member`: `members`, `adding` (character ids); `roster`: `parties` (`[{party, members: [{character, locked}], maxMembers}]`, `locked` meaning it can neither be removed nor moved away), `pool` (character ids who can be added), `allowRebalance` (whether `move` does anything), `minMembers`, `error` (why the last confirm did not do: `{code: "too-few"|"too-many", party, limit}`, shown until the next confirm, or `null`); `equip`: `characters` (`[{character, equipped: [power ids, in the order put on], slots: [{stat, available}], available: [{power, holder}]}]`, `holder` being whose pack it comes from, `null` for its own), `changesLeft` (`null`: no limit), `error` (why the last change did not do: `{code: "no-changes-left"|"no-slot", character, power}`, or `null`). Only the powers the screen manages are listed (equippable, slotless or in one of its slots).
* `situation`: the challenge's situation while a run is on its challenge screen (selected, not finished), else `null`.
* `place`: where the active party stands, or `null` (no world, no active party, or one with no location): `name` (the location tag's display name) and `messages`, its place's description (none when the location has no place), read like a message between runs: variants against the active party, variables filled from the world.
* `messages`: the run's messages on screen, or `null`.
* `offered`: what the player could do next: `parties` and `challenges` (open to the active party, at the interactable it is at), sorted by id; `interactables`, the single interactables it can walk up to, sorted by id; `instances`, `[{"interactable", "key"}]`, the instances standing where it is that it can walk up to, in the order their places list them; `interactableChallenges`, the challenges open through the interactable it is at, sorted by id; `events`, the world events always available whose conditions hold, sorted by id, and `interactableEvents`, the available ones the interactable it is at offers, in its order; `actions`, the run's active actions in display order; `powers`, `[{"action", "character", "effects"}]` for each active action and member with something on offer.
* `state`: the world in the save shape (below), or `null` without a world.
* `draws`: the random draws the step made, in order: `{"kind": "int", "min", "max", "value"}` or `{"kind": "pick", "count", "value"}`.

Messages and the situation have **every variable filled**, the client's (`{t.*}`, `{c.*}` from a template) too, and BBCode left as written. Object keys are sorted at every level and there is no whitespace, so equal answers are equal lines.

**Draw order.** A port must draw exactly where the reference engine does: during the step, then while reading the `situation` (a tie between text overrides may draw). The `rolls` a step lists must all be drawn by it.

**The save shape** (`App\Export\WorldSaveWriter`), also what the client saves:

* `activeParty` (party id or `null`), `pendingChallenge`, `storyTags`, `worldStats`, `latchedListeners`;
* `parties`: `[{party, members, resourceTags, location, stats}]`, members in party order;
* `characters`: `[{character, stats, availablePowers, equippedPowers, innatePowers, resourceTags, textKeys}]`;
* `interactables`: `[{interactable, instanceKey, active, location, tags, stats}]`, sorted by interactable, then key: only those the world has changed (the rest read their template). `instanceKey` is `""` for a single interactable; `location` is `null` for an instance standing at its place;
* `playthrough`: the run the world holds, or `null`: `challenge`, `interactable`, `interactableInstanceKey`, `started`, `finished`, `forced`, `completed`, `dead`, `progress`, `turnsPlayed`, `stats`, `resourceTags`, `challengeTags`, `storyTags` (earned this run), `location`, `availableActions`, `activeActions` (display order), `activeObstacles`, `cooldowns` (`[{action, turns}]`), `actionUses` (`[{action, uses}]`), `earnedLoot` (`"victory"`/`"defeat"`, in the order applied), `messages` (as queued: the engine's variables filled, the client's not yet).

Stats are `[{stat, value}]`. Sets (tags, powers, stats, listeners) are sorted by id, and lists whose order is behaviour keep the engine's order. A world's run exists once something has been selected on it.

## Not in the format yet

The Questline. They join in later format versions; `app:game:export` warns when a game uses something the format cannot carry yet.

## Producing one

```bash
docker compose exec php bin/console app:game:fill-slugs          # once: give missing slugs one made from the name
docker compose exec php bin/console app:game:export --out=var/game.json
docker compose exec php bin/console app:game:export --game=<slug> > game.json
docker compose exec php bin/console app:recorded:record          # (re)write every expected.jsonl; review the diff
```

The export is refused while anything the client binds scenes or art to has no slug (stats, characters, parties, challenges, location and resource tags), and the problems are listed.
