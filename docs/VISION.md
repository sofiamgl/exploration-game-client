# Where the template is going

What this template should be once it is wired up, written down early so each step heads the same way. The current screens are a first iteration (the web runner's layout, in Godot); this is the target. See [ARCHITECTURE.md](ARCHITECTURE.md) for how the code is built today.

## The point

**A game made from this template should not look like the web runner with a new theme.** If it did, there would be nothing to gain from Godot. The template exists to help an author make a more *traditional game experience* from what they authored in the backend: rooms to walk around in, things to interact with, challenges that each look and feel like their own place.

You can still make a visual novel with it. But the template's defaults and helpers lean towards a game.

## Who it is for

Someone who is **mostly an artist** should be able to pick it up and make a full, simple game without writing code. Someone who likes to **tinker** should be able to add something fun or fancy without fighting the template.

In Godot terms:

* **No code for the common cases.** The template ships small, single-purpose nodes. An author drags them into a scene and sets their fields in the Inspector (`@export` properties: a slug, a texture, an animation). Signals are connected in the editor.
* **Nothing hidden.** Each of those nodes is a short, readable GDScript file. To do something they don't, you copy one, extend it, or connect your own script to the same signals. Screens use the same public API (`CEEngine`, `GameFlow`, the stage's signals) that a game's own scripts would use.
* **No rule language of its own.** No visual scripting, no mini-language in strings. These are what turn "add something fancy" into a battle against the engine.
* **Easy to hide anything.** Every part can be left out of a scene or switched off, and the game still plays. The only exception is the journal (below), which always exists, though its button can be hidden.

## Principles

1. **The backend authors the game; Godot authors how it looks.** The backend stays presentation-agnostic: rules, content and text. Which scene a challenge uses, what reacts to an action and which parts are shown are all decided in Godot. Nothing about graphics goes into the admin.
2. **Scenes bind to content by slug.** A file convention (`game/challenges/<challenge slug>.tscn`, `game/rooms/<location slug>.tscn`) and nodes with an `@export var slug`. Never by id: ids change between databases.
3. **Everything has a default.** A game with no custom scenes at all plays on the built-in ones (today's screens grow into these). Custom scenes replace defaults one at a time: one challenge, one room, one menu.
4. **The engine decides, scenes present.** Scenes never change game state themselves. They read the run and call the same operations (`play`, `select_challenge`…). That keeps every game exactly as playable as the recorded playthroughs say.
5. **Text is always there.** Every message is recorded in a **journal** the game always keeps, even when a scene shows events graphically instead of in words. The author decides whether and where the player can open it. It also serves accessibility, players who missed something, and debugging a scene.

## What a game is made of

### Rooms (exploring)

* A **location** (a location tag) is a **room scene**: a top-down 2D map by default (Godot's TileMapLayer), where the player's party walks around.
* An **interactable** is a node placed in the room (`InteractableNode`, an `Area2D` with `@export slug`). Walking up to it and pressing the interact key opens what it offers: its challenges and world events.
* **Populated interactables** (three goblins in the cave: one generic interactable, several instances, decided by the place's populations in the backend) are placed by a **spawner** node: it names the interactable by slug, holds marker points, and puts one copy of a scene per instance standing there. The backend's count stays the truth: change it in the admin and the room follows.
* A location with no room scene opens a generic text room: its place description and a "you can see…" list. This is the text fallback.

**How an interactable is triggered** is set on its node in Godot (`@export var trigger`), not in the backend:

* **Interact** (the default): walk up to it and press the interact key. If more than one option is open (several challenges or world events whose prerequisites hold), a menu offers them.
* **Touch**: it fires as soon as the party steps on it, with no menu. This is for doors, traps and cutscene triggers. A touch interactable fires **its one open option**. Optionally the node names which option to fire (`@export var fires`: a challenge or world-event slug), for when the interactable has other uses as well.

**Doors and other transports have a single purpose.** A transport is an interactable whose world event moves the party: a `WETagChange` that grants a location tag. At most it also has a challenge that unlocks it, gated so that exactly one option is open at a time:

| Interactable "Cellar door" | Prerequisite |
| --- | --- |
| Challenge *Force the lock* (grants the story tag *cellar_open*) | not *cellar_open* |
| World event *Go down to the cellar* (grants the location tag *cellar*) | *cellar_open* |

The first touch plays the lock challenge; once it is won, the same touch takes the party down. If a touch finds no open option, nothing happens; in a debug build it also logs which prerequisites failed. If it finds more than one, that is an authoring slip: the game falls back to the menu, and a debug build warns. The backend cannot check this on export, because it doesn't know which interactables are touch-triggered, and whether two prerequisites can hold at once depends on play.

**Changing rooms.** When the party's location changes, the client opens that location's room scene. It puts the party at an arrival marker (`@export var from_location`: "arriving from the hall, appear here"), or at the room's default spawn point.
* **Only the party's leader walks** (one sprite). Later, possibly a "party" sprite that falls back to the first character, and a way to keep helper characters (a character used only to hold powers or parts) from ever being drawn.
* **Locations connect only through doors.** A world map, if a game wants one, is authored in the backend (for example a challenge whose actions move the party, gated by "been there before"), never client logic. The client's only say is where the party appears when it arrives.
* Top-down is the default; side view or point-and-click are games' own choices, made by replacing the player and room nodes.

### Challenge stages (a challenge being played)

A challenge is played on a **stage**: a scene whose root (`ChallengeStage`) holds the run and emits what happens. On it, the author places **parts** wherever they like, or leaves them out:

| Part | Shows |
| --- | --- |
| Situation | the challenge's situation text |
| Turn log | what the last action caused |
| Action menu | the actions on offer, as buttons |
| Action hotspot | one action, as something in the scene to click (the hammer on the desk) |
| Power picker | the interrupt: who uses which power |
| Stat meter | one stat, as a number, a bar or a picture |
| Progress meter | progress towards the goal (a bar, or a marker moving along a path) |
| Obstacle / tag display | what is in the way, what the party holds |
| Speaker | a message's portrait, from its message keys |

And **reactions**: nodes that watch the run and change the scene, set up in the Inspector. For example: "when action *add-flux* is played, show this sprite"; "while obstacle *rockfall* is active, play this animation"; "when stat *warmth* is below 3, tint the screen"; "when progress changes, move this marker along this path".

A challenge with no stage of its own plays on the **default stage**, which is today's challenge screen rebuilt from these same parts. The results screen and the world-event inputs (choosing a party, a roster, equipment, a text) follow the same pattern: parts with a default arrangement.

### The two examples this is for

* **Crafting at a desk.** The stage's background is the desk. The situation and turn log are left out: the author shows changes in the picture instead. Reactions put tools and materials on the desk as actions are played. Actions are either an action menu at the edge or hotspots on the desk itself. The journal still records every message.
* **Climbing a mountain.** The left of the stage is the mountain, with a progress meter drawn as the party's marker on the path, and obstacles shown as reactions (falling rocks, a storm overlay). The text and the action menu sit in a column on the right.

## What this asks of the engine and the export

* **Slugs on actions and obstacles.** Done (formatVersion 2): unique within their challenge, filled from the name like the others, required by the export. Special powers and loot probably too, later (a power's icon, a reward's picture).
* **What a step changed, as events.** For reactions to watch: the action played, the powers used, progress gained, stats changed, obstacles that came and went, tags granted and removed, actions unlocked and locked, how the run ended. These can be worked out on the client by comparing the run before and after a step, so neither the rules port nor the contract needs to change.
* **Interactables, places and world events in the export.** This is already the next layer of the roadmap (`CLIENT_EXPORT_SKETCH.md`, phase 6). The backend already gives interactables and world events slugs, so room nodes and touch triggers can name them once they're exported.

## How this reorders the work

The roadmap's step 6 widens the engine in layers. With this target, the presentation work around it goes in this order:

1. **Parts and the default stage.** Split today's screens into independent parts, and make the challenge screen the default stage made of them. Cheapest now, while the screens are small. Add the journal. *(Done: ARCHITECTURE.md → Screens.)*
2. **Step events** on the client (before/after comparison), and the first reactions. *(Done: `ShowWhen`, `ReactTo`, `ProgressFollower`; ARCHITECTURE.md → Screens.)*
3. **Slugs for actions and obstacles** in the backend and the export, then hotspots and reactions bound to them (`ReactTo` an action played, `ShowWhen` an obstacle is active). One sample custom stage in the template, to prove the pattern and to copy from. *(Done: formatVersion 2; `ActionHotspot`; the sample stage, `examples/challenges/pass.tscn`.)*
4. **Interactables, places and world events**, in three parts:
   * **4a.** Interactables and places in the export and the port (gating, context tags, instances), and the generic text room. *(Done: formatVersion 3; ARCHITECTURE.md → Screens.)*
   * **4b.** World events in the export and the port: loot events, listeners, triggered challenges, messages, and the **simple inputs** (type a text, choose a party, choose who leaves a full party) with plain default screens. The roster and equipment screens wait for step 5; until then an event that needs one is refused clearly. *(Done: formatVersion 4; ARCHITECTURE.md → Screens.)*
   * **4c.** Rooms: the top-down leader, interactable nodes (interact and touch triggers), spawners, doors and arrival markers. Then a **friendly HTML guide** for authors: building a room scene for a place, placing interactables in it, doors between rooms. *(Done: the sample rooms, `examples/rooms/`; ARCHITECTURE.md → Screens → Rooms; the guide, `docs/BUILDING_ROOMS.html`.)*
5. **The roster and equipment screens, saving, menus**, in three parts:
   * **5a.** The roster and equipment screens: their waiting shapes and answers in the contract (refusals as codes the client words), the port, and default screens where every change works by click, keyboard or gamepad, and by dragging. *(Done: the `roster` and `equipment` scenarios; ARCHITECTURE.md → Screens.)*
   * **5b.** Saving: an autosave written after every step (what *Continue* loads) and a few manual slots (`main.tscn`, 3 by default; 0 for none). Manual saves between runs only by default, with a `main.tscn` switch to allow them anywhere, mid-challenge included. A save carries the game's slug and format and rules versions, and one made for another refuses to load. *(Done: `save/SaveManager`; ARCHITECTURE.md → Screens → Saving. Its screens are 5c's menus.)*
   * **5c.** Menus: a title menu (Continue, New game, Load, Settings, Quit) and a pause menu on Esc (Resume, Save, Load, Settings, Quit to title). Settings: window mode, volume (master, music, effects buses), language (hidden with one), text speed (letter by letter), kept between sessions. *(Done: `ui/menus/`; ARCHITECTURE.md → Screens → Menus, Settings.)*

Art stays placeholder throughout. Each game replaces it.

## Still open

* **Combat feel.** Does any challenge want real-time input (timing, dodging), or are all choices turn-based menus and hotspots? This template assumes turn-based.
* **Editor helpers.** Later, a small editor plugin could offer slug pickers (a dropdown of the export's challenges instead of typing a slug). Not before the patterns settle.
