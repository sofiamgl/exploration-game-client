# Exporting a game from the backend

How to take a game authored in the backend and play it in this client. The export is one JSON file: the client reads it from `data/game.json` and falls back to the contract's example game when there is none.

The commands assume both repos side by side (`~/repos/exploration-game-backend`, `~/repos/exploration-game-client`) and are run from WSL.

## 1. Start the backend

```bash
cd ~/repos/exploration-game-backend
docker compose up -d --wait
```

Docker Desktop has to be running first. `docker compose ps` should show `php`, `database` and `nginx` up.

## 2. Find the game's slug

Every command below names the game by its slug:

```bash
docker compose exec php bin/console dbal:run-sql "select id, name, slug from game"
```

```
  id   name                           slug
  1    The enchantment test           default
  3    Pokémon: Pallet Town Episode   pallet-episode
```

(Without `--game`, commands use the `CURRENT_GAME` environment variable, or else the first game in the database. Naming it is safer.)

## 3. Check whether it can be exported

Do a trial export into the container's `/tmp`, so nothing lands in either repo:

```bash
docker compose exec php bin/console app:game:export --game=pallet-episode --out=/tmp/check.json
```

It prints two lists:

* **Warnings** (`[WARNING]`) never stop the export. Most say a slug is missing where nothing hangs off it yet (story and challenge-type tags), or that the game uses something the export does not carry yet (see step 7).
* **Problems** (`[ERROR] … cannot be exported yet`) do. Nearly always it is missing slugs: the client binds scenes and art by slug, so challenges (and their actions and obstacles), stats, characters, parties, location tags and resource tags need one.

If it ends with `[OK] Exported …`, skip to step 5.

## 4. Fill the missing slugs

Since slugs became automatic, saving anything in the admin fills an empty slug from its name. Content saved before that, or written by a seeder, can still have none. One command fills them all:

```bash
# see which slugs it would give, without saving
docker compose exec php bin/console app:game:fill-slugs --game=pallet-episode --dry-run
# save them
docker compose exec php bin/console app:game:fill-slugs --game=pallet-episode
```

It only fills **empty** slugs, made from the name the way the admin would make them (`Oak's Lab` → `oak_s_lab`). A slug already set is never changed. Actions and obstacles only need a slug unique within their challenge, so two challenges can both have a `rest`. A name with a variable in it makes an odd slug (`{c.rival.name}'s taunts` → `c_rival_name_s_taunts`), which is worth renaming in the admin. To pick a slug yourself, edit the entity in the admin instead (before or after; both work).

Then run step 3 again: it should end with `[OK]`.

## 5. Export

```bash
docker compose exec php bin/console app:game:export --game=pallet-episode --out=var/game.json
```

The backend folder is mounted into the container, so this writes `~/repos/exploration-game-backend/var/game.json` (`var/` is ignored by git). The last line says which formats it wrote:

```
[OK] Exported "Pokémon: Pallet Town Episode" to var/game.json (formatVersion 2, rulesVersion 1).
```

## 6. Put it in the client and play

```bash
cp ~/repos/exploration-game-backend/var/game.json ~/repos/exploration-game-client/data/game.json
```

Open the project in the Godot editor and press **F5**. The game starts on its opening challenge, if it has one, or else on the setup screen.

If the export cannot be read, the window shows why instead of the game. The usual case is `This client reads formatVersion 2, not 3`: the backend's export format moved on. Update the client's copy of the contract (`tools/sync_contract.sh --update`) and the port, or export from an older backend commit.

To go back to the example game, delete `data/game.json`.

> **Test games stay out of commits.** In the template, `.gitignore` ignores `data/game.json`. A game made from this template keeps its export there and commits it: delete that line in its repo.

## 7. What the client plays today

The export holds the whole game as it is played: the **challenge loop** (the game's settings, stats, tags, characters, parties, special powers and challenges, with their actions, obstacles, messages and loot), the **interactables and places**, and the **world events**. Between runs, the party walks the **room scene** of its location when the game has one (`game/rooms/<location slug>.tscn`: see [BUILDING_ROOMS.html](BUILDING_ROOMS.html)), and otherwise sees a text room for where it stands (the location's description, "you can see…" the interactables and instances it can reach, and the events on offer); challenges are entered through interactables; world events run as on the web, loot events and listeners included, and ask what they ask on a screen of their own (a text, a party, who leaves, the roster, equipment). The game saves itself after every step, and into slots by hand.

> **Saves and new exports.** A save remembers which export it was made against (the game's slug, `formatVersion` and `rulesVersion`) and refuses to load into another, or into one that no longer has something it names (a deleted character, say). Adding content and exporting again keeps old saves working; deleting content the save uses does not. Saves are kept in Godot's user folder (`user://saves`; *Project → Open User Data Folder* in the editor).

With the game's **developer shortcuts** on (and only in a debug build, which includes running from the editor), the text room also lists the party picker and every open challenge, as the web runner's setup does, and a room has a **Text room** button to reach it.

Exporting again is always safe: run step 5 and copy again (step 6) after editing the game in the backend.

### The Pokémon test game in particular

*Pallet Town Episode* leans on what is not exported yet, so expect only part of it. Checked against the dev database on 2026-12-07:

* **Before exporting,** run step 4. It fills the slugs of what was seeded before slugs were automatic, actions and obstacles included (53 on 2026-12-08). The story tags and challenge-type tags only warn.
* **What plays** (checked headless on 2026-12-08): the forced opening, Oak asking your name and your rival's, the three Pokéballs on the lab table, the forced rival battle the one you take leads to, and what the episode tells after it.
* **Rooms** are text until the game has room scenes: the lab is its description and a list. A `game/rooms/<the lab's location slug>.tscn` makes it a room to walk.
