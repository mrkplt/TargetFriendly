# Features

## The list

- Shows up to 40 friendly players, five to a column, by full name in their class color.
- Leaves out NPCs, enemies and yourself.
- Updates once a second.
- Keeps its order between updates. When someone leaves, the gap closes. Newcomers, and anyone who
  comes back, go on the end.
- The header shows how many players are left to bless.

## Targeting

- Clicking a cell targets the player named on it, in or out of combat.
- Clicking someone who has gone clears your target, so you don't buff the previous player by mistake.

## Blessings

- A player leaves the list as soon as your blessing lands, and stays off until it ends.
- Every blessing you cast counts: Might, Wisdom, Kings, Salvation and Light, their Greater versions,
  and Freedom, Protection and Sacrifice.
- Another paladin's blessings don't count.

## Dimming

| Look | Meaning |
|---|---|
| Bright | In range and in view, or the game won't say |
| Dimmed, class color | Out of Blessing of Might range, or out of line of sight |
| Dimmed, grey text | No longer detected nearby (only seen in combat) |

Addons can't ask the game about line of sight. It is worked out from how far the game has faded the
player's nameplate, so treat it as a good hint.

## Window

- Drag the header to move the grid.
- Drag the grip at the bottom right to resize every cell. Long names wrap when a cell is tall enough
  and are cut off when it isn't. Hover to see the full name.
- The minimap button and `/nearby` turn the list on and off. Off also stops all scanning.
- Position, cell size, button position and the on/off state are saved.

## Limits set by the game

- **Nameplates:** strangers are only found while they have a nameplate. By default that means within
  40 yards, and players behind the camera may drop off the list.
- **Combat:** the list freezes, because addons can't change clickable buttons during a fight. Dimming
  still updates. The grid can't be moved, resized or turned on or off until combat ends.
- **Hidden buffs:** the game hides buffs from addons in combat, so players you bless during a fight
  leave the list when it ends. In battlegrounds and arenas buffs stay hidden between fights, so
  blessed players may stay listed.
- **Instances:** friendly nameplates are restricted in dungeons, raids and battlegrounds, so the list
  may only show your group. Group members can be listed from beyond blessing range.
- **Line of sight:** your current target may stay bright, and nameplate addons that change
  transparency can interfere.
