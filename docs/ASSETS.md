# Asset policy & provenance ledger

One illegitimate asset can poison the entire project. These rules are strict
because they have to be.

## The rules

1. **Original work, CC0, or CC-BY only.** No exceptions, no "temporary"
   rips, no AI generations prompted to imitate a specific copyrighted work.
   Content from any Grand Theft Auto product (or any other commercial game)
   is banned outright — models, textures, audio, fonts, logos, map layouts.
2. **Every asset has a ledger row** (below) added in the same PR that adds
   the file. PRs with unledgered binaries are closed.
3. **CC-BY attribution** is collected in this file and shipped in the game's
   credits screen.
4. **Size:** nothing over 50 MB per file. Source files (.blend, .psd) stay
   out of the repo unless they are the canonical editable original and under
   the cap; prefer linking a source archive in the ledger.
5. Binary formats route through **Git LFS** automatically via
   `.gitattributes` — verify with `git lfs status` before pushing.
6. Use the **Asset submission** issue template before producing large work,
   so style direction is agreed first (see style notes below).

## Style direction (short version)

Sun-bleached contemporary coastal city: saturated daylight, neon-wet nights,
worn concrete + stucco + palms. Realistic proportions; the stylization budget
is spent on lighting and color rather than shapes. Study reference goes in
`reference/` (gitignored — **never** commit study footage; see
`reference/README.md`).

## AI-generated assets

Allowed only if: the generator's terms permit redistribution under CC BY 4.0,
the prompt did not target a specific artist/game/franchise, and the ledger
row marks it `AI (<tool>)`. Maintainers may reject anything that looks too
close to existing commercial work regardless of provenance.

## Provenance ledger

| Path | Description | Author | Source | License |
| --- | --- | --- | --- | --- |
| `game/icon.svg` | Project icon (sun over road) | project contributors | original | CC BY 4.0 |
| `game/audio/sfx/*.wav` | Sound effects and ambience | project contributors | original, synthesised by `tools/environment/audio/make_sounds.py` | CC BY 4.0 |
| `game/audio/music/*.ogg` | Menu, exploration, mission, chase and radio music | project contributors | original, synthesised by `tools/environment/audio/make_music.py` | CC BY 4.0 |
| `game/characters/assets/*_body.glb` | Bodies and skeleton | MakeHuman team, adapted | MakeHuman base mesh, built by `tools/characters/` | CC0 |
| `game/characters/assets/` (the rest) | Clothes, hair, skin, fabric | project contributors | original, `tools/characters/`; clothes are fitted on the MakeHuman mesh | CC BY 4.0 |
| `game/environment/sky/*` | Atmosphere, clouds, moon, Milky Way | project contributors | original, `tools/environment/` | CC BY 4.0 |
| `game/interface/art/*`, `game/interface/map/*` | Menu pictures and chart | project contributors | original, `tools/interface/` | CC BY 4.0 |
| `game/interface/icons/*.svg` | Interface icons | project contributors | original, `tools/interface/gen_icons.py` | CC BY 4.0 |
| `game/interface/fonts/barlow_*` | Barlow | The Barlow Project Authors | licence text beside the files | OFL 1.1 |
| `game/interface/fonts/big_shoulders_*` | Big Shoulders | The Big Shoulders Project Authors | licence text beside the files | OFL 1.1 |
| `game/interface/fonts/libre_caslon_*` | Libre Caslon Text | The Libre Caslon Text Project Authors | licence text beside the files | OFL 1.1 |
| `game/inventory/icons/*`, `game/inventory/models/*`, `game/weapons/models/*` | Items and equipment | project contributors | original, `tools/gameplay/` | CC BY 4.0 |
| `game/vehicles/models/*`, `game/vehicles/materials/*` | Vehicles, wheels, number plates | project contributors | original, `tools/vehicles/` | CC BY 4.0 |
| `game/world/assets/textures/*` | Ground, walls, signs, foliage | project contributors; ambientCG | computed by `tools/world/`, except three wall layers from ambientCG scans | CC BY 4.0, scans CC0 |

*(Append one row per asset. Path relative to repo root. "Source" is `original`
or a URL. License must be CC0, CC-BY-4.0, or CC-BY-4.0-compatible.)*
