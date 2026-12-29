# Nearby Friendlies

A World of Warcraft: Forever addon that shows the friendly players around you as a grid of small,
raid-style cells. Click a name to target that player. Players carrying one of your blessings are left
off, so the grid is a list of who still needs one.

It only handles finding and targeting people. Pair it with an addon that picks and casts the right
buff, such as EzBlessings.

**See [FEATURES.md](FEATURES.md) for everything it does, and for the limits the game sets.**

## Requirements

- World of Warcraft: Forever (interface 16001)
- Friendly player nameplates turned on. They are the only way an addon can find strangers nearby.
- A paladin, for the blessing and range features. Other classes can still list and target players.

## Install

Copy the inner `NearbyFriendlies` folder into the game's `_forever_/Interface/AddOns` folder, then
restart the game.

For development, link it instead, so the game reads the files straight from the repo (macOS):

```sh
ln -s "$PWD/NearbyFriendlies" "/Applications/World of Warcraft/_forever_/Interface/AddOns/NearbyFriendlies"
```

With the link in place, `/reload` picks up edits to existing files. Restart the game after adding a
file or changing the `.toc`.

## Use

| Action | Result |
|---|---|
| Click a cell | Target that player |
| Drag the header | Move the grid |
| Drag the grip at the bottom right | Resize the cells |
| Click the minimap button, or type `/nearby` | Turn the list on or off |
| Drag the minimap button | Move it around the minimap |

## Code

| File | Purpose |
|---|---|
| `Roster.lua` | List ordering. Pure logic, no game calls. |
| `Scan.lua` | Reads the game: who is nearby, range, line of sight, your blessings |
| `Grid.lua` | The grid, the once-a-second pulse, turning on and off |
| `MinimapButton.lua` | The minimap button |

## Game API docs

- [Blizzard's generated API docs for Forever](https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated),
  from a public mirror of the game's own UI code. Start with `NamePlateDocumentation.lua`,
  `UnitDocumentation.lua` and `UnitAuraDocumentation.lua`. `SecretPredicatesDocumentation.lua` explains
  when the game hides values from addons. Use the `forever` branch; other branches cover other versions.
- [Warcraft Wiki](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API) has plainer explanations, but
  covers every version of the game, so check anything important against the Forever docs.

## Tests

From the repo root, with Lua installed:

```sh
lua tests/run.lua
```

The tests load the real addon files against a small fake of the WoW API. They check the addon's logic,
not how the game client behaves, so try changes in game too.

## License

[MIT](LICENSE)
