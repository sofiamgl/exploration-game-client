# Client architecture

The Godot client is a **template game you clone**: it becomes the graphics of a game authored with the backend's tooling (`exploration-game-backend`). It embeds a port of the backend's challenge engine and plays a game offline from a JSON export. Out of the box it is 2D, with placeholder art and one interface per kind of choice the engine offers. Every piece of content also has a text fallback, so any export is playable before any art exists.

Background, in the backend repo: `CHALLENGE_ENGINE_ARCHITECTURE.md` (the rules), `CLIENT_EXPORT_SKETCH.md` (the export and the recorded playthroughs), `contract/README.md` (how to read an export).

## Layout

```
addons/challenge_engine/   The engine port. Pure logic: RefCounted classes, no nodes, no scenes.
  challenge_engine.gd        Versions this port implements (format, rules) and shared constants.
  data/                      The export, read into typed classes (CEGameData and friends) by CEExportLoader.
  core/                      The rules: the run (CEPlaythrough), world, party and character states, prerequisites,
                             message variants, text variables, and the save shape (CEWorldSave).
  api/                       CEEngine: the engine's operations, the same steps a recorded playthrough scripts, and
                             the refusals they can answer with (CERefusal).
  random/                    CERandomSource: real randomness in play, values a script gives in tests.
bridge/                    (later) Small nodes that bind scenes to engine data by slug: an interactable node with an
                           @export slug (works under Area2D or Area3D), a registry of location slug → map scene.
ui/                        Screens. main.tscn is the entry scene.
  screens/                 (later) One per kind of choice: map, encounter, challenge board, power popup, results,
                           world-event inputs (party, roster, equipment, text), narration, save/load.
art/placeholder/           (later) Placeholder art, meant to be replaced by each game.
save/                      (later) SaveManager: a world, in the save shape of the backend's sketch (2.5).
data/                      The game being played: put an export here as game.json (`app:game:export`).
contract/                  A copy of the backend's contract/ folder, pinned by contract.lock. Never edit it by
                           hand: tools/sync_contract.sh overwrites it.
tests/                     Headless tests: run_tests.gd runs every test_* method in tests/unit/*_test.gd.
  recorded/                  ScenarioPlayer: plays contract/recorded/* on the port and compares with the recording.
tools/                     Shell scripts: a pinned Godot for headless runs, contract sync, the test runner.
docs/                      This document.
```

`(later)` folders do not exist yet. They are created when their code arrives.

## Rules

* **The engine never touches nodes.** Everything under `addons/challenge_engine/` extends `RefCounted` (or is static), so it runs headless, in tests, and the same way in 2D or 3D. Scenes talk to it through `bridge/` and the UI. Switching the template to 3D means replacing the map and bridge nodes, nothing else.
* **The engine API is made of steps, not coroutines.** An operation returns a result ("here is what happened", "this needs input", "refused because…"). The UI may `await` its own signals on top, but the engine itself never waits. The conformance runner drives the same API that the UI does.
* **Behaviour comes from the backend.** The PHP engine is the reference. A rule is ported to match it, never improved in place. A port that disagrees with a recorded playthrough is wrong until the backend says otherwise (`rulesVersion`).
* **The export is read as written.** Lists stay in their order (never re-sort: `sort_custom` is not stable), and empty values keep the meaning the export gives them. Godot's JSON parser returns every number as a float, so integers are read with `int()` (`CEJson`).
* **Scenes bind by slug, never by id.** Ids are database ids and change between databases. Slugs are stable, and the backend refuses to export a game missing one the client needs.
* **Text fallbacks everywhere.** A location without a scene opens a generic text room (its place description and populations). An interactable without a node shows in a "you can see…" list. Art replaces text one piece at a time.
* **Static typing throughout.** Typed variables, typed arrays and dictionaries, `class_name` for shared classes. Engine classes are prefixed `CE` so they don't collide with a game's own classes.

## Porting from the backend

The port follows the PHP code line by line (`Playthrough` → `CEPlaythrough`, `GameStateService` + `PlaythroughService` + `EngineOperations` → `CEEngine`, and so on), and these are the places where a literal translation goes wrong:

* **PHP loops walk a snapshot.** Iterating a Doctrine collection copies it first, so PHP code that removes obstacles from the list it is walking works there. Here, walk `.duplicate()`.
* **Sorting.** PHP's `usort` is stable and GDScript's `sort_custom` is not. Either keep the export's order (it is already the engine's), sort with a total order (an id tiebreak), or use a stable sort (`CEMessages.stable_sort_by_priority()`).
* **Integers.** Everything is an `int`, the toll split included (`split_by_largest_remainder()`: integer division and remainders only). Never let a JSON float into the rules.
* **Draws.** The two random draws happen exactly where the backend draws, and only then: an obstacle with other conditions that do not hold rolls nothing; a single best text override picks nothing.
* **Refusals in the backend's order.** No world, then a finished or forced run, then an unknown id, then a run in progress, then the gate. The first that applies is the answer.
* **When the run is loaded.** A world keeps a run only once something is selected on it; until then each operation works on a fresh, unsaved one (`CEEngine._load_run()`), as the backend does.
* **No references back to the world.** States are `RefCounted`, and a cycle (world → party → world) would never be freed: what needs the world takes it as a parameter.

A rule the backend changes on purpose bumps its `rulesVersion` and re-records; the port catches up until the recordings pass again.

## Naming

| Export (JSON) | GDScript |
| --- | --- |
| `camelCase` fields | `snake_case` properties (`baseStatEffect` → `base_stat_effect`) |
| a reference: id or `null` | `int`, `0` for none (`ChallengeEngine.NONE`; ids start at 1) |
| "none when empty" numbers (`cooldown`, `maxUses`, obstacle conditions) | `int`, `0` for none (what the engine itself reads as none) |
| other nullable numbers (`minimum`, `maximumValue`, `turnLimit`, `maxMembers`, text range bounds) | `Variant`: `int` or `null` |
| nullable strings (`premise`, `description`, `slug`…) | `String`, `""` for none |
| a missing condition slot, message, loot or defeat conditions | `null` |

## The contract and keeping in sync

The backend owns the contract: the export's JSON Schema and an example export now, the recorded playthroughs later. `contract.lock` names the backend commit `contract/` was copied from:

```bash
tools/sync_contract.sh            # copy contract/ from the commit in contract.lock
tools/sync_contract.sh --update   # move the lock to the backend's HEAD (or: --update <ref>), then copy
```

The backend is read from `../exploration-game-backend` (override with `BACKEND_REPO=…`). The copy is committed, so a pull request that moves the lock shows exactly what changed in the contract, and with recorded playthroughs, which behaviour moved.

What the port implements is stated in `addons/challenge_engine/challenge_engine.gd` (`FORMAT_VERSION`, `RULES_VERSION`). The tests check them against the synced contract, and replay every recorded playthrough (`tests/unit/recorded_playthroughs_test.gd`): a failure names the first step and field where the port answered differently, e.g. `step 10, state.playthrough.progress: expected 6, got 7`.

## Tests

```bash
tools/test.sh
```

This fetches the pinned Godot on first use (`tools/get_godot.sh`, into the ignored `tools/.bin/`, checked against the release's SHA-512), imports the project headless, and runs `tests/run_tests.gd`. A failed assertion, a test that asserts nothing, or any script error fails the run, so CI can use the same script.

Writing one: add `tests/unit/<thing>_test.gd` extending `TestCase`, with `test_*` methods that call its `assert_*` helpers.
