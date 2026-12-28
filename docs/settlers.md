# AI teammate settlers

The game selects AI teammates of humans on the first turn and remembers them after a reload. Opponents and AI players who take over a human slot later are unaffected.

**Two cities** helps a teammate with one city and a Settler found a second city at turn start. It uses one Settler and favors fresh water and productive land. With normal city spacing, the site must be:

- Four to six tiles from the teammate's capital on the same landmass.
- At least five tiles from any human city and closer to the capital than to a human city.
- At least four tiles from human Settlers.

If no site qualifies, the AI keeps its Settler and the mod tries again next turn. Once the teammate owns two cities, including captured cities, it cannot train Settlers or buy them with gold or faith. Losing a city does not lift the restriction. Existing Settlers can still found more cities.

**Starting only** blocks training and purchases from the first turn. Teammates keep their starting Settlers. **Off** leaves expansion to the AI.
