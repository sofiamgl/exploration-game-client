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
2. **Scenes bind to content by slug.** A file convention (`challenges/<challenge slug>.tscn`, `rooms/<location slug>.tscn`) and nodes with an `@export var slug`. Never by id: ids change between databases.
3. **Everything has a default.** A game with no custom scenes at all plays on the built-in ones (today's screens grow into these). Custom scenes replace defaults one at a time: one challenge, one room, one menu.
4. **The engine decides, scenes present.** Scenes never change game state themselves. They read the run and call the same operations (`play`, `select_challenge`…). That keeps every game exactly as playable as the recorded playthroughs say.
5. **Text is always there.** Every message is recorded in a **journal** the game always keeps, even when a scene shows events graphically instead of in words. The author decides whether and where the player can open it. It also serves accessibility, players who missed something, and debugging a scene.

## What a game is made of

### Rooms (exploring)

* A **location** (a location tag) is a **room scene**: a top-down 2D map by default (Godot's TileMap), where the player's party walks around.
* An **interactable** is a node placed in the room (`InteractableNode`, `@export slug`, under an `Area2D`). Walking up to it and pressing the interact key opens what it offers: its challenges and world events. Populations decide how many there are, and which are present.
* A location with no room scene opens a generic text room: its place description and a "you can see…" list. This is the text fallback.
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

* **Slugs on actions and obstacles.** Today only the game, stats, tags, characters, parties and challenges carry one (`contract/export.schema.json`). Reactions and hotspots bind to actions and obstacles, so those need slugs: in the backend's entities and admin, the export, and `ExportValidator`. Special powers and loot probably too (a power's icon, a reward's picture).
* **What a step changed, as events.** For reactions to watch: the action played, the powers used, progress gained, stats changed, obstacles that came and went, tags granted and removed, actions unlocked and locked, how the run ended. These can be worked out on the client by comparing the run before and after a step, so neither the rules port nor the contract needs to change.
* **Interactables, places and world events in the export.** This is already the next layer of the roadmap (`CLIENT_EXPORT_SKETCH.md`, phase 6).

## How this reorders the work

The roadmap's step 6 widens the engine in layers. With this target, the presentation work around it goes in this order:

1. **Parts and the default stage.** Split today's screens into independent parts, and make the challenge screen the default stage made of them. Cheapest now, while the screens are small. Add the journal.
2. **Step events** on the client (before/after comparison), and the first reactions.
3. **Slugs for actions and obstacles** in the backend and the export, then hotspots and reactions bound to them. One sample custom stage in the template, to prove the pattern and to copy from.
4. **Interactables, places and world events** in the export and the port, then rooms: the top-down player, interactable nodes, the generic text room.
5. **World-event inputs, saving, menus.**

Art stays placeholder throughout. Each game replaces it.

## Still open

* **Moving between rooms.** Doors and exits as nodes bound to a location slug? And does the backend know about connections between locations, or only the client?
* **Party on the map.** Does the whole party walk (followers), or one leader sprite?
* **Combat feel.** Does any challenge want real-time input (timing, dodging), or are all choices turn-based menus and hotspots? This template assumes turn-based.
* **Editor helpers.** Later, a small editor plugin could offer slug pickers (a dropdown of the export's challenges instead of typing a slug). Not before the patterns settle.
