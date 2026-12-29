# Real Practice

Practice a multiplayer opening against the AI in Civilization VI with Better Balanced Game. Race for wonders and Great People, plan for shorter eras and compete for city-states. Timing targets come from recorded multiplayer games.

## Install

Use **Gathering Storm** and **Better Balanced Game (BBG)**. Choose **Online** speed for all features. You can play alone.

1. Subscribe to [Real Practice on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3865474847) and to BBG.
2. Enable both in **Additional Content → Mods**.
3. Start a new game. In multiplayer, everyone needs the same mod versions and the host chooses the settings.

### Install without Steam

1. Close the game. If you have an older copy named Practice Eras or BBG Practice, move its folder out of `Mods`. They share a mod ID, so keep only one.
2. Extract the download from GitHub into `Documents\My Games\Sid Meier's Civilization VI\Mods`. The folder directly inside `Mods` should contain `RealPractice.modinfo` alongside `Config`, `Data`, `Scripts` and `Text`.
3. Enable BBG and Real Practice as above. Don't subscribe on Steam as well.

## Advanced Options

| Setting | Default | What changes |
| --- | --- | --- |
| [Era timing](docs/eras.md) | Multiplayer | Caps the length of the Classical through Industrial eras. |
| [Wonder races](docs/wonders.md) | Real lobby | AI cities can finish wonders on hidden deadlines. |
| [Lobby size](docs/wonders.md) | Auto | Uses the largest team to set wonder timing. |
| [Culture opposition](docs/culture.md) | Real lobby | Helps AI opponents keep up in culture. |
| [AI teammate trade](docs/trade.md) | Real lobby | Adds gold and production to routes to allied AI capitals. |
| [Great Person races](docs/great-people.md) | On | Helps opponents earn points and simulate district projects. |
| [Envoy competition](docs/envoys.md) | Focused | Helps AI teams contest and defend city-states. |
| [AI teammate settlers](docs/settlers.md) | Two cities | Helps teammates settle a second city, then blocks new Settler orders. |
| [City-state protection](docs/protection.md) | On | Blocks direct AI declarations of war on city-states. |
| [AI teammate Civil Service](docs/civil-service.md) | On | Shares Civil Service with AI teammates when you finish it. |

Culture, trade, envoy and Great Person bonuses require Online speed. Wonder deadlines use Online turn numbers at **every** speed. To disable all changes, set era timing to **Standard** and switch every other option with an **Off** choice to **Off**.

## Compatibility

Played on BBG 7.5.1 and the BBG 7.6.1 beta. This is a separate mod, not made by the BBG team. Multiplayer with several human players is untested. Mods that change era lengths, wonder placement or trade yields may affect the results.

## Report a bug

Open an issue with your game and mod versions, enabled mods, speed, teams, settings and turn number. Describe what you expected, what happened and how to reproduce it. Include a save from just before the problem if you can share it. The [testing guide](docs/testing.md) explains where to find log entries.
