# Working on Wish Hero in a cloud chat

For Claude, when there is no `plan/` folder here. You then have this repository and nothing else: the design plan, the notes and some of the art stay on the owner's PC, because the repository is public.

## How to work

- Write short, plain messages without code talk. They're often read on a phone.
- Before anything big (a new screen, look, rule or balance change), send a short plan or one picture and wait for a yes. Small fixes can just be done.
- Show what a change looks like. `tools/pictures.sh ui menu,reward` and `tools/pictures.sh hits treant` take pictures without a screen. Look at them yourself, then send the one that matters.
- Run `tools/test.sh` before you push, and add a check to `tests/test_battle.gd` for what you fixed.
- If Godot can't be downloaded, push anyway: GitHub runs the same tests on every `claude/...` branch. Read the result with `gh api repos/{owner}/{repo}/commits/BRANCH/check-runs`.
- Stay on your own branch and push it. Never push to `main`, and don't start a phone build. The owner starts it: Actions, TestFlight, Run workflow, your branch.
- End with what changed, what you couldn't check, and the name of your branch.

## What isn't here

- The goblins (Warchief, Brute and Hexer included), the wolves, the boar and a newer Old Bramble. Their art may not be shared, so the game leaves them out wherever it's missing (`ResourceLoader.exists`). Don't draw stand-ins. What you change for every enemy changes them too, so say so.
- Only add art or sounds from a pack if its licence allows sharing the files, and credit them in `README.md`.

## Look and tone

- Serious dark fantasy. Nothing modern, goofy or cheap, in the art, the words or the wishes.
- Pixel art with one pixel size everywhere, and lettering in the game's own font. Enemies face left, towards the wizard. The wizard stays as he is.
- Text that doesn't fit on one line goes on two (`FitText`). Try the longest names at phone size.
- Numbers and words over an enemy can always be read, even on bosses whose heads reach the buttons (`scripts/hit_text.gd`).
- Blows, wishes and anything that flies or falls are slow enough to enjoy. Big moments are grand, without zooming in.
- Enemies talk only if they can, seriously, and when it matters. Tips are short and shown once.

## Rules of the game

- How an enemy looks hints at its weakness. Combos, rare wishes and what a wish can do on the map are for players to find: no tip, hint or message gives them away.
- The wish bar decides how strong a wish is, the words decide what it is. Each wish works once per run. Describing words such as giant or frozen never burn, poison or stun.
- World 1 is meant to be hard: a new player loses most runs, and nobody wins every time. Unlocks add choices, not big numbers.
- Every enemy move leaves the player something to decide.
- Look for exploits before adding a rule. In the tests, `--only=staller` and `--only=freezer` play cheaters, `--only=careless` and `--only=clever` a beginner and an expert. Those two won about 8% and 63% of 24 runs in this version on 2026-12-30.
- Everything works offline.

## Where things are

- `scripts/roster.gd`: every enemy, spell, item, charm, wish path and combo, as data. Tune the game here.
- `scripts/battle.gd`: the rules of a battle. `battle_hud.gd` has its menus; `enemy_show.gd`, `wish_show.gd` and `boss_entrance.gd` are what you see.
- `data/wishes.json` and `scripts/wish_book.gd`: what can be wished for, and how words are understood. `data/similar.json` has near misses, `data/events.json` what happens on the map, `data/voices.json` what enemies say.
- `scripts/run_map.gd` and `map_screen.gd`: the map. `event_scene.gd`: campfires, merchants and other places. `run.gd`: one run. `progress.gd`: what stays between runs.
- Every script says at the top what it's for. Write comments the same way: plain words, and only where they help.
