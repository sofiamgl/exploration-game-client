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

The export holds the **challenge loop**: the game's settings (starting party, opening challenge), stats, tags, characters, parties, special powers and challenges, with their actions, obstacles, messages and loot. The export warns about what it leaves out:

| Not exported yet | What happens in the client |
| --- | --- |
| Interactables | Setup lists the challenges open to the party directly, instead of through the things in a place. |
| World events (loot that triggers events, always-available events, choosing a starter, triggered challenges…) | They don't happen. A story that moves forward through world events stops where the first one would have fired. |
| Places and maps | No map yet: everything is on the setup screen. |
| Saving | One world per session; closing the game loses it. |

Exporting again is always safe: run step 5 and copy again (step 6) after editing the game in the backend.

### The Pokémon test game in particular

*Pallet Town Episode* leans on what is not exported yet, so expect only part of it. Checked against the dev database on 2026-12-07:

* **Before exporting,** run step 4. Thirteen things have no slug: 5 challenges, 3 location tags, 5 resource tags. The story tags and challenge-type tags only warn.
* **What plays:** the forced opening (Oak asks boy or girl) with *The Trainer* as the starting party.
* **What doesn't:** picking a starter is three world events on the lab table (they add the Pokémon to the party and trigger the battle), so it doesn't happen. Later challenges show on the setup screen if their gates hold for the party as it is, without a Pokémon. Text that names the starter (`{c.player.mon}`) is shown as written, because the variable was never set. The ending and the Pokémon Center are world events too.

It shows how the screens handle real content (long messages, variants, tags, obstacles, powers) more than it plays the episode. The episode will play through once interactables and world events are in the export: the next layers of the roadmap.
