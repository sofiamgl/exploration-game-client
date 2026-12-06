# Exploration Game Client

A Godot 4.7 template game that plays games authored with [exploration-game-backend](../exploration-game-backend): clone it, drop in an export, replace the placeholder art. It embeds a port of the backend's challenge engine and plays offline.

**Status:** the challenge loop is ported and plays every recorded playthrough exactly as the backend does (`tools/test.sh`). Interactables, world events, saving and the screens come next. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the layout and the rules the code follows.

## Opening it

* **Editor (Windows):** open `project.godot` from `\\wsl.localhost\<distro>\home\<you>\repos\exploration-game-client` with Godot **4.7.2**. Run it (F5): until a game is in `data/game.json`, it loads the contract's example game and shows what it read.
* **Headless (WSL / CI):** `tools/test.sh` runs the tests with a pinned Godot it downloads on first use.

## Playing your own game

```bash
# in the backend
docker compose exec php bin/console app:game:export --out=var/game.json
# then
cp ../exploration-game-backend/var/game.json data/game.json
```

## Keeping up with the backend

`contract/` is a copy of the backend's contract (export schema, example export, later the recorded playthroughs) at the commit in `contract.lock`:

```bash
tools/sync_contract.sh --update   # take the backend's current contract
tools/test.sh                     # does the client still read it?
```
