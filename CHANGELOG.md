# Changelog

## 4.0.1

- The main hand is checked for a weapon buff for every class again: on Forever a sharpening stone
  or oil works alongside Windfury. "Ignore main hand for weapon buffs" (`/bc options`) is now off
  by default and is turned off once for characters that had it on; turn it back on if you want.

## 4.0.0

Rewrite for WoW Forever (interface 16001), also loading on Classic Era (11509).

- Consumes are stored by item ID instead of name; consume lists from 3.x and earlier are reset once.
- Buffs are matched by spell ID, with localized and English name fallbacks. Weapon checks use
  item class IDs instead of per-language weapon-type names.
- All game API access goes through `Compat.lua` (C_Item / C_Container / C_UnitAuras with
  fallbacks to older globals).
- Combat safe: secure buttons are only changed out of combat. Aura data that is restricted
  (Forever's "secret values") is never read. Timers keep counting down in combat from the last
  known expiration time.
- Keybinds now match bar position: "Consume slot 1" is always the first icon.
- Keybinds work with both "cast on key down" settings.
- Weapon buffs apply directly: right-click for main hand, Shift + right-click for off hand
  (replaces the hover popup).
- New options: ignore main hand for weapon buffs (defaults on for Horde warriors and rogues),
  `/bc reset`, `/bc debug`.
- Options panel is in the game's settings UI.
- Consume list scrolls, can be reordered (Shift-click), closes with Escape, and shows uncached
  items once their data loads.
- Updates on aura/bag/equipment events, with a 1s refresh as a fallback (was a 0.5s poll).
- Stacking: consumes whose buffs don't stack (Juju Power / Elixir of Greater Strength, Juju Might /
  Winterfall Firewater, Mongoose / Greater Agility, Zanza / Blasted Lands, ...) cover each other,
  including buffs from consumes that aren't on the bar.
- Savory Turtle Stew is tracked as food.
- `/bc debug buffs` lists current buffs with spell IDs.
- Fixed a Lua error every second when Forever restricts aura data outside combat.
- Fixed: cached buff name lookup, undefined variables in bag scan and error message, option
  checkboxes, accidental globals.
