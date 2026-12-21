# Stairways and playtest coverage

The public Pages site is retired. The repository and Windows downloads remain public. The browser workflow contains no deployment step.

## What changed

Floor destinations now distinguish upward flights from descending stairwells, including basements, roofs and tunnels. Homes have wood treads and railings, Centers have shorter blue railings, and the museum flights start at their actual transfer tiles. The museum stair base no longer generates furniture. Cerulean's three adjacent outdoor stair tiles form one flight.

Downstairs treads and cave shafts sit inside openings cut through the floor and its backing slab. A nearby teal chevron points up and an amber one points down. The floor number appears over the entry tile when available. Neighboring flights in Silph Co. and Celadon Condominiums keep their separate destinations. The Game Corner switch reveals a single flight to B1F. The Department Store rooftop return now shows the descent to 5F.

## What was checked

- The map audit checks all 416 map textures, 130 building footprints and the landing coordinates of each modeled flight. The Adventure audit checks 1,281 warp targets. The renderer loaded all 416 maps. This does not establish that each route is walkable under every quest state.
- The stair test audits 162 flights and 142 ladders across 166 maps. It checks unique anchors, opposite directions on paired transfers, mesh area and 151 floor openings. Two cave ladders exit directly to outdoor routes. It places the player on six transfer tiles across the player's home, Viridian Center and Pewter Museum and checks destinations and free arrivals. Graphical checks also cover adjacent flights, cave ladders and the Game Corner before and after the switch.
- The combat smoke test, battle sprint, doubles, controller UI, daily coverage, Gyms, trainers, NPC programs, audio, inventory and storage, breeding, pickups, Vs. Seeker, services, Trainer Tower, National Dex, save deletion and sprite cache checks passed. The cache test exercised 776 normal and shiny variants.
- One continuous campaign test checked 50 simulated battle wins and nine checkpoints through the Sevii Network Machine. Puzzle checks replayed 143 pushes and 305 transition cases. See [test methodology](campaign-and-puzzle-verification.md) for what the harness simulates. An uninterrupted manual playthrough and a balance evaluation are still outstanding.

## Recommended next work

1. Profile cold and repeat transitions around Viridian Forest and Viridian City. Initial scene builds on the test PC took 313 ms and 132 ms respectively. Measure frame times during actual crossings before tuning preload distance or the cache. Build time alone is not the duration of a visible freeze.
2. Replace isolated generic blocks along Cerulean's northern bank with connected retaining walls or fence ends. Preserve blocked tiles. Inspect the shore while walking north and south.
3. Give museum exhibits distinct shapes and labels, and improve the Center reception desk and PC silhouettes. The first-floor display cases currently look very similar from the gameplay camera.
4. Play a fresh Adventure without skips and record daily challenge difficulty across representative seeds. Automated wins and type coverage cannot measure how easy attacks are to dodge or whether new players can find their next objective.
