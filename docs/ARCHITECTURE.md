# Client architecture

The Godot client is a **template game you clone**: it becomes the graphics of a game authored with the backend's tooling (`exploration-game-backend`). It embeds a port of the backend's challenge engine and plays a game offline from a JSON export. Out of the box it is 2D, with placeholder art and one interface per kind of choice the engine offers. Every piece of content also has a text fallback, so any export is playable before any art exists.

Where it is heading: [VISION.md](VISION.md). Background, in the backend repo: `CHALLENGE_ENGINE_ARCHITECTURE.md` (the rules), `CLIENT_EXPORT_SKETCH.md` (the export and the recorded playthroughs), `contract/README.md` (how to read an export).

## Layout

```
addons/challenge_engine/   The engine port. Pure logic: RefCounted classes, no nodes, no scenes.
  challenge_engine.gd        Versions this port implements (format, rules) and shared constants.
  data/                      The export, read into typed classes (CEGameData and friends) by CEExportLoader.
  core/                      The rules: the run (CEPlaythrough), world, party, character and interactable states,
                             places' populations (CEPopulations), world events (CEWorldEvents), prerequisites,
                             message variants, text variables, and the save shape (CEWorldSave: write, restore).
  api/                       CEEngine: the engine's operations, the same steps a recorded playthrough scripts, and
                             the refusals they can answer with (CERefusal).
  random/                    CERandomSource: real randomness in play, values a script gives in tests.
bridge/                    (later) Small nodes that bind scenes to engine data by slug: an interactable node with an
                           @export slug (works under Area2D or Area3D), a registry of location slug → map scene.
ui/                        The template's interface. main.tscn is the entry scene: it loads the game, shows the
                           flow's screen, and holds the journal overlay.
  game_flow.gd               GameFlow: which screen the player is on, the steps screens take, the journal (no nodes).
  game_text.gd               GameText: names and messages as shown (variables filled; text is BBCode).
  screens/                   The roots: GameScreen, RunScreen (a screen about the run), ChallengeStage (the root of any
                             challenge's scene), the setup screen and the results screen.
  stages/default_stage.tscn  The stage a challenge plays on when the game has none of its own.
  parts/                     Independent pieces placed under a screen: title, stats, situation, turn log, action menu,
                             action hotspot, power picker, progress, turns, obstacles, tags, outcome, loot, buttons,
                             notice.
  widgets/                   Plain controls the parts use: a message (with placeholder portrait), a chip.
  reactions/                 Nodes that change a scene as the run moves: ShowWhen, ReactTo, ProgressFollower; and
                             RunChanges (what an action changed), Slugs (content by slug, typos reported).
  journal/                   Journal (what the game has said) and its overlay.
  theme/main_theme.tres      The one Theme every screen uses (set in Project Settings → GUI → Theme).
game/                      The game's own scenes, bound by slug: challenges/<slug>.tscn (a stage), later rooms/….
examples/                  The example game's scenes: challenges/pass.tscn, a sample stage to copy from. Only used
                           when playing the contract's example game; a cloned game can delete the folder.
art/placeholder/           (later) Placeholder art, meant to be replaced by each game.
save/                      (later) SaveManager: a world, in the save shape of the backend's sketch (2.5).
data/                      The game being played: put an export here as game.json (`app:game:export`).
contract/                  A copy of the backend's contract/ folder, pinned by contract.lock. Never edit it by
                           hand: tools/sync_contract.sh overwrites it.
tests/                     Headless tests: run_tests.gd runs every test_* method in tests/unit/*_test.gd.
  recorded/                  ScenarioPlayer: plays contract/recorded/* on the port and compares with the recording.
tools/                     Shell scripts: a pinned Godot for headless runs, contract sync, the test runner.
docs/                      This document; VISION.md (where the template is going); EXPORTING_A_GAME.md.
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

## Screens

* **One flow.** `GameFlow` decides the screen from the engine's state (no challenge: setup; a finished run: results; otherwise the challenge, once the player pressed Start, or at once for a forced or started run). Screens call flow steps when the player chooses, and emit `changed`.
* **Screens stay up for their run.** After a step, `main.gd` refreshes the screen in place while it shows the same run (`RunScreen.refreshed`: every part redraws), and builds a new one when the flow moves on. A challenge stage therefore lives through the whole challenge, which is what reactions and animation will need.
* **Parts, not layouts.** A screen is a root plus parts (`ui/parts/`), each a node with its own `class_name` (so it is in the editor's Add Node dialog) that finds its screen by walking up the tree (`GameScreen.of()`) and draws from the run. Parts can sit anywhere under the root and be deleted freely: nothing refers to them by path. A part that lists things (obstacles, tags, actions, stats) keeps the children placed in it in the editor (a heading) and hides itself when it has nothing to show. A stage with no `PowerPicker` gets the default one when an action first needs it.
* **Stages by slug.** A challenge plays on `res://game/challenges/<challenge slug>.tscn` when that exists, else on `ui/stages/default_stage.tscn`. To make one, duplicate the default stage (or the sample) there and change it; its root must stay a `ChallengeStage`. The contract's example game looks in `res://examples/challenges/` instead, so the sample never takes over a real game's challenge that happens to share its slug (`main.tscn`'s **Stages** overrides the folder).
* **The sample stage** (`examples/challenges/pass.tscn`) is the vision's mountain: the pass drawn on the left, the climber moving up the trail with progress, Climb as a ledge to click on the mountain (and left out of the menu), Gale and Rockfall shown while active, a camp that lights up when the party rests, a flag once it is won; the text, stats and menu in a column on the right. Placeholder shapes only, and no script of its own.
* **Reactions.** What an action changed is worked out by comparing the run just before and after it (`RunChanges`, kept as `GameFlow.last_changes`), so neither the rules port nor the contract changes for it. The stage emits it as `stepped`, before its parts redraw and before the results replace it. Reaction nodes name content by slug and are set up in the Inspector:
  * `ShowWhen` (state): shows its parent, or a target, while a condition holds (a tag held, a stat at least or below a value, progress, turns left, the outcome, an obstacle active, an action on offer). Checked as the stage opens and after each action; emits `became_true` / `became_false`.
  * `ReactTo` (event): when an action changed something (a given action played, progress, a stat up or down, a tag gained or lost, an obstacle appeared or lifted, an action became available or stopped being, the run won or lost), plays an animation and emits `triggered(changes)` for anything else.
  * Actions and obstacles are named by their slug in the stage's challenge (slugs are unique only within a challenge). New kinds of condition and change are added at the end of their enum, since a scene stores the choice as its number.
  * `ProgressFollower`: a `PathFollow2D` that moves along its path with progress (the climber on the mountain).
  * A stage's **Hold Before Results** keeps it up for a few seconds after the last action, so its reactions are seen.
* **Hotspots.** An `ActionHotspot` is one action as something to click in the scene: a `TextureButton` (its pictures set in the Inspector, or none for an invisible area over the background) that plays its action by slug, after the power picker as the menu would. It hides, or shows disabled, while the action is not on offer. An `ActionMenu`'s **Leave Out** lists the actions a stage offers some other way.
* **The generic text room** (`setup_screen`): where the party stands, in words, until room scenes exist (and later for any location without one). The location and its place's description (read between runs: `CEEngine.place()`), "you can see…" the interactables and instances the party can walk up to (labelled from how each stands in the world, numbered when a place holds several: `GameText.interactable_label()`), then the one it is at: what it says, its challenges when there is a choice, and *Walk away*. The party picker shows only while no party leads, and, like a list of every open challenge, with the game's developer shortcuts on in a debug build.
* **World events.** The text room offers the events always available ("Things to do") and those of the interactable the party is at. While an event waits on the player, its question is the screen (`GameFlow.Screen.EVENT`, `event_screen`): a text to type (asked again, with why, when it does not do), a party to lead, or who leaves a full party. The roster and equipment screens are not built yet: the engine refuses an event that reaches one (`event-unsupported`). What events said waits as news for the next text room or results screen (a `WorldNews` part, once) and goes into the journal; a forced challenge opens with it instead.
* **The engine reloads its world.** Every operation ends by writing the world and reading it back (`CEWorldSave.restore()`), as the backend does at the end of every request: lists keep the backend's order, and a world event that stops to ask, or is rejected, leaves the world as it was.
* **The journal.** `GameFlow` records each challenge's situation as it opens and what every action caused (`Journal`), whether or not the player can read it. The overlay opens with a `JournalButton` part or the `open_journal` input action (J). `main.tscn`'s **Journal Openable** turns both off.
* **As the web runner, for now.** The default stage and the results keep the web runner's layout (two pages: the situation and the run's status on the left, the last turn and the actions on the right). A run that ends is finished at once, so the results show a world that already holds them. Between runs, setup is the generic text room (below).
* **Text.** Game text is BBCode (`[b]`, `[i]`, `[color=…]`, `[shake]`, `[wave]`), which `RichTextLabel` reads as written. Run variables were filled when a message was queued; `GameText` fills the static ones (`{t.*}`, characters not in the world yet) when shown, and the run's into names (`label()`, the backend's `game_label`).
* **Message keys** show where art will go: `style` = `narrator` gives a ribbon of the keys over the text; any other keys an empty portrait box beside it, alternating sides (`MessageView`). A game replaces these with its portraits.
* **Interface text is translatable.** Every string the interface writes goes through `tr()` (or is a node's text in a scene, which Godot translates by itself), with the English text as the key. Game text is never looked up (`auto_translate_mode` disabled). To add a language: Project Settings → Localization → POT Generation (the UI files are listed) → generate a `.pot`, translate it into a `.po`, add the `.po` under Translations.
* **Styling.** Parts use type variations of the one theme (`HeaderLarge`, `Chip`, `ChipDanger`, `Portrait`, `Notice`, `EmptyNote`, `ScreenMargin`, `Pages`…). A game restyles by editing or replacing `ui/theme/main_theme.tres`; node structure only changes for a different layout.
* **Tested headless.** `tests/unit/ui_flow_test.gd` plays the flow over the example game and mounts each screen, pressing its buttons (always on the example: `main.tscn`'s **Game File** picks the export, data/game.json when empty). The runner starts tests after the tree is live, so screens added to it get `_ready()`.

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
