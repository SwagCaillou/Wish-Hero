# Wish Hero (working title)

A turn-based roguelite for mobile where you type a wish and it gets summoned.

- Engine: Godot 4.8
- Orientation: landscape
- Target: iPhone first, through TestFlight

## Folders

- `scenes/`: the title screen and the battle
- `scripts/`: the game's code; enemies, spells, items and charms are listed in `roster.gd`
- `data/wishes.json`: every wish the game understands
- `tests/`: automatic checks; how to run them is at the top of `test_battle.gd`. `preview_*` takes pictures
- `tools/`: tests and pictures on a computer without a screen
- `docs/`: how to work on the game in a cloud chat
- `assets/`: art, audio and fonts

To run it, open `project.godot` in Godot and press F5.

## Credits

- Spell effects: PVFX Foundry (CC0)
- The hero and the people you can summon are adapted from a CC0 sprite pack
- The old mage: LuizMelo (CC0)
- Sounds: the "800 Game Sound Effects" collection (CC0)
- Music: "28 High Quality 16-bit RPG Music" by [HydroGene](https://hydrogene.itch.io/high-quality-16-bit-music) (CC0)
- Opening pictures: made for this game, please don't reuse them
- Gothic letters: Pirata One (SIL Open Font License, see `assets/ui/pirata_one_license.txt`)
