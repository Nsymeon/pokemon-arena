# Data and artwork

- The stadium title illustration and the clearing, grove, plaza and terrain artwork in `assets/stadium-horizon.png` and `assets/field-*.png` were generated for this project with OpenAI ImageGen.

- Pokémon species data, modern base stats, types, move metadata and recorded learnsets: [Pokémon Showdown](https://github.com/smogon/pokemon-showdown), via the public JSON endpoints at `https://play.pokemonshowdown.com/data/`. Exact source URLs and snapshot SHA-256 hashes are saved in `data/sources.json`.
- Pokémon sprites: [PokéAPI sprites repository](https://github.com/PokeAPI/sprites), `sprites/pokemon/{national-dex-number}.png`. The repository distributes Pokémon artwork; these are not original drawings by this project. Pokémon characters and original artwork belong to their respective rights holders.
- Arena visuals, interface, combat implementation and synthesized sound effects: this prototype.
- Trainer battle sprites: original Pokémon FireRed/LeafGreen (Generation III) artwork by Game Freak / Nintendo / Creatures, distributed through the [Pokémon Showdown trainer archive](https://play.pokemonshowdown.com/sprites/trainers/). The 14 `*-gen3.png` files are stored unchanged in `assets/trainers/`; source URLs and SHA-256 hashes are in `assets/trainers/sources.json`. Display mirroring, positioning, shadows and Poké Ball effects are handled at runtime. No community redraw variants are used.
- Animated battle sprites: [PMD SpriteCollab](https://github.com/PMDCollab/SpriteCollab). All 388 species have local Idle, Walk, Attack, Shoot and Hurt sheets where provided. See [per-species artist credits](assets/animated/CREDITS.md), original credit histories, and pinned source revision in `assets/animated/source.json`. Community contributions are covered by the repository's noncommercial attribution policy (CC BY-NC 4.0); original Mystery Dungeon artwork is credited to Chunsoft and the respective rights holders.

This is an unofficial Pokémon fan prototype. The project does not claim ownership of Pokémon artwork or affiliation with the franchise.


Shiny variants: PokeAPI/sprites portraits and PMDCollab/SpriteCollab animations, pinned to the same revision as assets/animated/source.json. Artist credits are preserved in assets/shiny/<species>/CREDITS.md. Normal ability slots use pret/pokefirered src/data/pokemon/species_info.h; later guest slots and move flags use the existing Pokemon Showdown source snapshot. See docs/shinies-and-abilities.md.

- Kanto map layouts, metatiles, palettes and overworld character sprites: original Pokémon FireRed artwork/data, Game Freak / Nintendo / Creatures, reconstructed from [pret/pokefirered](https://github.com/pret/pokefirered). Pinned revision and generated map count: assets/kanto/source.json. The pret project provides the decompilation; original artwork is not claimed as original or freely licensed by this prototype.

- Pokemon cries: original Pokemon game audio distributed by [PokeAPI/cries](https://github.com/PokeAPI/cries), latest cry variants. Per-file source URLs and SHA-256 hashes: assets/audio/cries/sources.json. Audio belongs to the Pokemon rights holders. Attack, impact and footstep effects are synthesized by this project.

- Town music: original Pokemon FireRed/LeafGreen soundtrack (Game Freak / Nintendo / Creatures), looped versions distributed by [ENLS](https://enls.eu/prelooped/album/?game=FRLG). Exact download URLs and SHA-256 hashes are in assets/audio/music/manifest.json. Lavender Town uses the Lets Go Pikachu/Eevee arrangement, extended loop distributed by [101soundboards / shadowrealm](https://www.101soundboards.com/sounds/32002447-lavender-town-pokemon-lets-go-pikachu-eevee-music-extended); original composition/arrangement belongs to the Pokemon rights holders.
- Pokedex descriptions, categories and dimensions: original FireRed data from the pinned pret/pokefirered checkout, exported to assets/kanto/pokedex-entries.json.
- Unown, Castform and Deoxys form animations: PMD SpriteCollab at the same pinned revision as the main library. Original sheets are preserved; contributor histories accompany every normal/shiny form in `assets/forms/`, with an index in [form credits](assets/forms/CREDITS.md).
- Breeding groups, egg moves, cycles and rules: the pinned [pret/pokefirered daycare implementation](https://github.com/pret/pokefirered/blob/master/src/daycare.c) and species tables. The Egg image is cropped from the original FireRed `graphics/pokemon/egg/front.png`; original artwork belongs to Game Freak / Nintendo / Creatures.
