# In-game checks for contributors

Start a fresh Gathering Storm game with BBG, Online speed, an Ancient start and Prince difficulty. Put one human and an AI teammate against two AI opponents. Check the defaults in the [settings table](../README.md#advanced-options).

On Windows, open `%LOCALAPPDATA%\Firaxis Games\Sid Meier's Civilization VI\Logs`. Check `Database.log` and `Modding.log` for failed actions and `Lua.log` for errors and `[Real Practice]` entries. Remove personal information before sharing excerpts.

- **Era timing:** If Classical begins on turn 31, check that its latest end is turn 52. Repeat with Standard era timing for turn 61.
- **Wonders:** Override lobby size to 4v4+ and use game seed 1. Save on turn 41 with an opponent able to finish the Colosseum. Check the turn 42 claim, the winning tile and the losing city's production credit. Reload and compare. Also try a game where no opponent has the unlocks and check the fallback placement.
- **Culture and trade:** Check opposing city yields after the turn 25 adjustment. At turn 60, a route to an allied capital with only a City Center should gain 5 gold and 1 production. Compare actual income with the preview. Pillage a district or change capitals and check the next turn.
- **Great People:** Compare the totals in the Great People screen with the log. Check that only opposing teams get points. Save during a project and compare the completion turn and points after reloading. Recruit the target early and check that the project stops. Confirm that an opponent can recruit with the added points.
- **City-states:** Compare team totals with the log from turn 25. Check that ordinary placements count, a tie gets challenged and seven envoys deter extra bids. Verify that only humans can declare war directly on a city-state while protection is on.
- **Teammates:** Check that founding a second city consumes one Settler and blocks further training and purchases. Complete Civil Service and check alliance eligibility before ending the turn.
- **Multiplayer:** Change options as host and verify them on a second client. Compare results across clients before and after a reload. Check for duplicate grants and desyncs.

Repeat with Standard era timing and all optional changes off. Also try Standard game speed with the defaults. Culture, trade, envoy and Great Person bonuses should be inactive at that speed.
