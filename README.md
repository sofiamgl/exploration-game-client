# Exploration Game Client

A Godot 4.7 template game that plays games authored with [exploration-game-backend](../exploration-game-backend): clone it, drop in an export, replace the placeholder art. It embeds a port of the backend's challenge engine and plays offline.

**Status:** the challenge loop is ported, plays every recorded playthrough exactly as the backend does (`tools/test.sh`), and is playable on plain screens: rooms to walk (a room scene per location, by slug, with doors between them; a text room for any location without one), the questions world events ask (a party roster and equipment included), the challenge, the power choice, the results; a title menu, a pause menu, saving (an autosave after every step, and slots) and settings. See [docs/VISION.md](docs/VISION.md) for what the template is meant to become, and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the layout and the rules the code follows.

## Opening it

* **Editor (Windows):** open `project.godot` from `\\wsl.localhost\<distro>\home\<you>\repos\exploration-game-client` with Godot **4.7.2**. Run it (F5) to play (it opens on the title menu; `main.tscn`'s **Start With** can skip it while you work): until a game is in `data/game.json`, it plays the contract's example game (one challenge, one party), on the sample stage in `examples/challenges/pass.tscn` and the sample rooms in `examples/rooms/` (walk with WASD or the arrows, E to interact). Guides for building your own game's scenes (no code needed; light and dark mode): [docs/BUILDING_STAGES.html](docs/BUILDING_STAGES.html) for challenge stages, [docs/BUILDING_ROOMS.html](docs/BUILDING_ROOMS.html) for rooms.
* **Headless (WSL / CI):** `tools/test.sh` runs the tests with a pinned Godot it downloads on first use, and fails on any warning the editor would show.

## Playing your own game

Export it from the backend into `data/game.json`: step by step, with what the client plays today, in [docs/EXPORTING_A_GAME.md](docs/EXPORTING_A_GAME.md). In short:

```bash
# in the backend
docker compose exec php bin/console app:game:export --game=<slug> --out=var/game.json
# then
cp ../exploration-game-backend/var/game.json data/game.json
```

## Keeping up with the backend

`contract/` is a copy of the backend's contract (export schema, example export, later the recorded playthroughs) at the commit in `contract.lock`:

```bash
tools/sync_contract.sh --update   # take the backend's current contract
tools/test.sh                     # does the client still read it?
```
