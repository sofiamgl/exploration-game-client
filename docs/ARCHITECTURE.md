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
ui/                        The template's interface. main.tscn is the entry scene: it loads the game, shows the
                           flow's screen, and holds the journal overlay.
  game_flow.gd               GameFlow: which screen the player is on, the steps screens take, the journal (no nodes).
  game_text.gd               GameText: names and messages as shown (variables filled; text is BBCode).
  screens/                   The roots: GameScreen, RunScreen (a screen about the run), ChallengeStage (the root of any
                             challenge's scene), the setup screen, the results screen, the event screen (what a world
                             event asks), and ArrangeScreen's two: the roster and equipment screens.
  stages/default_stage.tscn  The stage a challenge plays on when the game has none of its own.
  parts/                     Independent pieces placed under a screen: title, stats, situation, turn log, action menu,
                             action hotspot, power picker, progress, turns, obstacles, tags, outcome, loot, buttons,
                             notice.
  widgets/                   Plain controls the parts use: a message (with placeholder portrait), a chip, a card to press or
                             drag and the zone it is dropped on (the roster and equipment screens).
  reactions/                 Nodes that change a scene as the run moves: ShowWhen, ReactTo, ProgressFollower; and
                             RunChanges (what an action changed), Slugs (content by slug, typos reported).
  rooms/                     Rooms: Room (the root of a room scene), RoomLeader, InteractableNode, InteractableSpawner,
                             ArrivalPoint; the HUD (room_hud.tscn) and its parts; the default leader and a placeholder
                             interactable (leader.tscn, thing.tscn).
  journal/                   Journal (what the game has said) and its overlay.
  menus/                     The menus over the game (game_menus.tscn: title, pause, save slots, settings) and
                             GameSettings (the player's settings, kept in user://settings.cfg).
  theme/main_theme.tres      The one Theme every screen uses (set in Project Settings → GUI → Theme).
game/                      The game's own scenes, bound by slug: challenges/<challenge slug>.tscn (a stage),
                           rooms/<location slug>.tscn (a room).
examples/                  The example game's scenes: challenges/pass.tscn, a sample stage to copy from, and
                           rooms/forest.tscn and summit.tscn, two rooms joined by a trail. Only used when playing the
                           contract's example game; a cloned game can delete the folder.
art/placeholder/           Placeholder art, meant to be replaced by each game: room_tiles (a tile sheet and its TileSet).
save/                      SaveManager: saves as JSON files in user://saves (the autosave and numbered slots), each a
                           world in the save shape of the backend's sketch (2.5) under a header naming its game.
data/                      The game being played: put an export here as game.json (`app:game:export`).
contract/                  A copy of the backend's contract/ folder, pinned by contract.lock. Never edit it by
                           hand: tools/sync_contract.sh overwrites it.
tests/                     Headless tests: run_tests.gd runs every test_* method in tests/unit/*_test.gd.
  recorded/                  ScenarioPlayer: plays contract/recorded/* on the port and compares with the recording.
tools/                     Shell scripts: a pinned Godot for headless runs, contract sync, the test runner.
docs/                      This document; VISION.md (where the template is going); EXPORTING_A_GAME.md;
                           the guides for authors, BUILDING_STAGES.html (challenge stages: parts, hotspots, reactions)
                           and BUILDING_ROOMS.html (room scenes, interactables, doors), which share guide.css and
                           guide.js (the look, light or dark).
```

`(later)` folders do not exist yet. They are created when their code arrives.

## Rules

* **The engine never touches nodes.** Everything under `addons/challenge_engine/` extends `RefCounted` (or is static), so it runs headless, in tests, and the same way in 2D or 3D. Scenes talk to it through the UI. Switching the template to 3D means replacing the room nodes (`ui/rooms/`), nothing else.
* **The engine API is made of steps, not coroutines.** An operation returns a result ("here is what happened", "this needs input", "refused because…"). The UI may `await` its own signals on top, but the engine itself never waits. The conformance runner drives the same API that the UI does.
* **Behaviour comes from the backend.** The PHP engine is the reference. A rule is ported to match it, never improved in place. A port that disagrees with a recorded playthrough is wrong until the backend says otherwise (`rulesVersion`).
* **The export is read as written.** Lists stay in their order (never re-sort: `sort_custom` is not stable), and empty values keep the meaning the export gives them. Godot's JSON parser returns every number as a float, so integers are read with `int()` (`CEJson`).
* **Scenes bind by slug, never by id.** Ids are database ids and change between databases. Slugs are stable, and the backend refuses to export a game missing one the client needs.
* **Text fallbacks everywhere.** A location without a room scene opens the generic text room (its place description, "you can see…" what the party can reach). Art replaces text one piece at a time.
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
* **Stages by slug.** A challenge plays on `res://game/challenges/<challenge slug>.tscn` when that exists, else on `ui/stages/default_stage.tscn`. To make one, duplicate the default stage (or the sample) there and change it; its root must stay a `ChallengeStage`. The contract's example game looks in `res://examples/challenges/` instead, so the sample never takes over a real game's challenge that happens to share its slug (`main.tscn`'s **Stages** overrides the folder). The guide for authors is `docs/BUILDING_STAGES.html`.
* **The sample stage** (`examples/challenges/pass.tscn`) is the vision's mountain: the pass drawn on the left, the climber moving up the trail with progress, Climb as a ledge to click on the mountain (and left out of the menu), Gale and Rockfall shown while active, a camp that lights up when the party rests, a flag once it is won; the text, stats and menu in a column on the right. Placeholder shapes only, and no script of its own.
* **Reactions.** What an action changed is worked out by comparing the run just before and after it (`RunChanges`, kept as `GameFlow.last_changes`), so neither the rules port nor the contract changes for it. The stage emits it as `stepped`, before its parts redraw and before the results replace it. Reaction nodes name content by slug and are set up in the Inspector:
  * `ShowWhen` (state): shows its parent, or a target, while a condition holds (a tag held, a stat at least or below a value, progress, turns left, the outcome, an obstacle active, an action on offer). Checked as the stage opens and after each action; emits `became_true` / `became_false`.
  * `ReactTo` (event): when an action changed something (a given action played, progress, a stat up or down, a tag gained or lost, an obstacle appeared or lifted, an action became available or stopped being, the run won or lost), plays an animation and emits `triggered(changes)` for anything else.
  * Actions and obstacles are named by their slug in the stage's challenge (slugs are unique only within a challenge). New kinds of condition and change are added at the end of their enum, since a scene stores the choice as its number.
  * `ProgressFollower`: a `PathFollow2D` that moves along its path with progress (the climber on the mountain).
  * A stage's **Hold Before Results** keeps it up for a few seconds after the last action, so its reactions are seen.
* **Hotspots.** An `ActionHotspot` is one action as something to click in the scene: a `TextureButton` (its pictures set in the Inspector, or none for an invisible area over the background) that plays its action by slug, after the power picker as the menu would. It hides, or shows disabled, while the action is not on offer. An `ActionMenu`'s **Leave Out** lists the actions a stage offers some other way.
* **Rooms.** Between runs, `main.gd` opens `res://game/rooms/<location slug>.tscn` for the party's location (the example game: `res://examples/rooms/`; `main.tscn`'s **Rooms** overrides the folder), and the text room when there is none, no party leads, or the developer shortcut asked for it (`GameFlow.text_room`). Its root is a `Room` (a `GameScreen`): it stays up while the party stays in the location, refreshing after each step, and a door that moves the party builds the next room. The guide for authors is `docs/BUILDING_ROOMS.html`.
  * **The room reads the engine, never keeps state of its own.** The encounter menu is open while the run is at an interactable here with a choice to make; walking up to one that offers a single thing does it at once; the run is walked away from when the party is at a touch interactable, at one with a single thing to do (just done), or at one not in this room (a door moved the party). So a room rebuilt after an event's question or a challenge shows the same thing.
  * `RoomLeader` (a `CharacterBody2D`): the active party's first member, walked with the move actions; the interact action uses the nearest `InteractableNode` it stands by. Its look is whatever is under it; a room without one gets `ui/rooms/leader.tscn`.
  * `InteractableNode` (an `Area2D`, by slug): shown, and noticing the leader, only while the engine offers it (`offered()`: active, here, prerequisite). **Interact** (the default) or **Touch** (fires on stepping on it, never a menu: its one open option, or the one named in **Fires**; with none open nothing happens and a debug build prints why; with several, a menu and a warning). Touches count only a few physics frames after the room opens, and again only once the leader has stepped off: arriving on a door does not fire it.
  * `InteractableSpawner` (by slug): one copy of its scene per instance offered, instance *n* at its *n*-th `Marker2D` child (by the instance's number, so one stays put when another goes).
  * `ArrivalPoint` (a `Marker2D`): where the leader appears, by the location slug it arrives from, or the default one. Back from a challenge or an event, the leader stands where they were (`GameFlow.leader_spot`, kept per location shown).
  * The HUD (`ui/rooms/room_hud.tscn`, in a `CanvasLayer`) is parts like any screen's: the location's name (`LocationName`), news with an OK button (`WorldNews`, which shows what is new after each step on a screen that stays up), the always-available events (`ThingsToDo`), the interact prompt (`InteractPrompt`), the encounter menu (`EncounterMenu`), the notice, the journal button and the developer toggle to the text room (`TextRoomToggle`).
  * A `Camera2D` under the leader (off in the default) scrolls a room larger than the screen; the journal sits in its own canvas layer so it is not moved, and the screen is paused while the journal is open.
* **The generic text room** (`setup_screen`): where the party stands, in words, for any location without a room scene. The location and its place's description (read between runs: `CEEngine.place()`), "you can see…" the interactables and instances the party can walk up to (labelled from how each stands in the world, numbered when a place holds several: `GameText.interactable_label()`), then the one it is at: what it says, its challenges when there is a choice, and *Walk away*. The party picker shows only while no party leads, and, like a list of every open challenge, with the game's developer shortcuts on in a debug build.
* **World events.** The text room offers the events always available ("Things to do") and those of the interactable the party is at. While an event waits on the player, its question is the screen (`GameFlow.Screen.EVENT`, `event_screen`): a text to type (asked again, with why, when it does not do), a party to lead, or who leaves a full party. An effect the port does not know (an export newer than it) is refused (`event-unsupported`).
* **The roster and equipment screens** (`RosterScreen`, `EquipmentScreen`, both `ArrangeScreen`s) are for effects that take many small changes. Each change is one answer, as the web forms post them (`{"add": {character: party}}`, `{"equip": {character: power}}`…), and Done is `{"confirm": 1}`; the engine replays them all on every answer, as the backend does on every request. The screen stays up while the same effect waits (`main.gd` keys event screens by event and effect), so the focus comes back to the card it was on (`ArrangeCard.key`, or `refocus_on` for the character just moved). Every change can be made with a click or the accept key (pick a character, then *Add to…*, *Move to…*, *Take out*; press a power to put it on or take it off), and by dragging an `ArrangeCard` onto a `DropZone` (a party's box, *Can join*, a character's *Wearing* or *Can put on*), which lights up (theme type `DropZoneActive`) while it would take the card. A refusal comes as a code (`too-few`, `too-many`, `no-slot`, `no-changes-left`) and is worded here, translatable. Their fields point at nodes in the scene, like the room HUD's parts, so the layout can change freely. What events said waits as news for the next text room or results screen (a `WorldNews` part, once) and goes into the journal; a forced challenge opens with it instead.
* **The engine reloads its world.** Every operation ends by writing the world and reading it back (`CEWorldSave.restore()`), as the backend does at the end of every request: lists keep the backend's order, and a world event that stops to ask, or is rejected, leaves the world as it was.
* **The journal.** `GameFlow` records each challenge's situation as it opens and what every action caused (`Journal`), whether or not the player can read it. The overlay opens with a `JournalButton` part or the `open_journal` input action (J). `main.tscn`'s **Journal Openable** turns both off.
* **As the web runner, for now.** The default stage and the results keep the web runner's layout (two pages: the situation and the run's status on the left, the last turn and the actions on the right). A run that ends is finished at once, so the results show a world that already holds them. Between runs, setup is the generic text room (below).
* **Text.** Game text is BBCode (`[b]`, `[i]`, `[color=…]`, `[shake]`, `[wave]`), which `RichTextLabel` reads as written. Run variables were filled when a message was queued; `GameText` fills the static ones (`{t.*}`, characters not in the world yet) when shown, and the run's into names (`label()`, the backend's `game_label`).
* **Message keys** show where art will go: `style` = `narrator` gives a ribbon of the keys over the text; any other keys an empty portrait box beside it, alternating sides (`MessageView`). A game replaces these with its portraits.
* **Interface text is translatable.** Every string the interface writes goes through `tr()` (or is a node's text in a scene, which Godot translates by itself), with the English text as the key. Game text is never looked up (`auto_translate_mode` disabled). To add a language: Project Settings → Localization → POT Generation (the UI files are listed) → generate a `.pot`, translate it into a `.po`, add the `.po` under Translations.
* **Styling.** Parts use type variations of the one theme (`HeaderLarge`, `Chip`, `ChipDanger`, `Portrait`, `Notice`, `EmptyNote`, `ScreenMargin`, `Pages`…). A game restyles by editing or replacing `ui/theme/main_theme.tres`; node structure only changes for a different layout.
* **Saving.** `main.gd` writes the autosave after every step and as the window closes (**Autosave**, in `main.tscn`'s *Saving* group), and saves into numbered slots by hand (**Save Slots**, 3 by default; 0 for none): only between runs (rooms and the text room) unless **Save Anywhere** is on, so a bad roll cannot be reloaded and replayed. A save (`SaveManager`, one JSON file each in `user://saves`) is the engine's world and run in the save shape (`CEWorldSave.write`; `read_run` reads the run back), the world event in progress with the answers given so far (`CEWorldEvents.progress()`, which the backend keeps in its session; loading asks the question again), and what the flow keeps: the journal, news not shown yet, whether the challenge screen was entered, and where the leader stood (`GameFlow.save_state()`). Its header names the game's slug, `formatVersion` and `rulesVersion`, when it was made and a label (where the party is and who leads, or the challenge). A save for another game or version, or one naming content the game no longer has (`CEWorldSave.missing()`), refuses to load with a reason the player reads. It is written to a temporary file and renamed, so a crash never leaves half a save. A new world (`GameFlow.start()`) clears the journal. Every recorded playthrough is also played saving and loading back through JSON after every step (`ScenarioPlayer.reload_after_each_step`), and must still match. Tests save into `user://test_saves`, never a player's saves.
* **Menus.** The game opens on what `main.tscn`'s **Start With** says: the title menu (the default), a new world, or the autosave (both handy while building a game). `GameMenus` (`ui/menus/game_menus.tscn`, a canvas layer over everything) shows one menu at a time: the **title menu** (the game's name, *Continue* when the autosave loads into this game, *New game*, *Load*, *Settings*, *Quit*), the **pause menu** (the `pause` action: Escape, a gamepad's Start; *Resume*, *Save* (off, saying when one can, where saving by hand is not allowed now), *Load*, *Settings*, *Quit to title*, *Quit game*), the **save slots** (to save into, or to load from, the autosave included; empty slots and saves for another game or version are shown but cannot be loaded, with why) and the **settings**. *Back*, Escape or the gamepad's Start goes back to the menu it was opened from; the title menu stays. The screen waits while a menu (or the journal) is open. *Quit to title* and *Quit* write the autosave first. *Quit* is hidden on the web. Each panel's fields point at its nodes, like the room HUD's parts, so the menus restyle and rearrange freely.
* **Settings** (`GameSettings`, static, kept in `user://settings.cfg`, applied as the game starts and on every change): window mode, a volume per audio bus (`Master`, and `Music` and `Effects` from `default_bus_layout.tres`, for a game's sounds to play on), the language (among the translations the project has; the picker hides with fewer than two) and the **text speed**: letters per second, 0 for all at once (the default). Above 0, `MessageView.fill()` types new text with a `Typewriter` (the accept key or a click shows it all); text a redraw shows again appears at once, and the journal never types. Tests keep their settings in `user://test_settings.cfg`.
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
