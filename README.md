# **BuffCheck3**
WoW Forever / Classic Era addon to monitor consumes

![alt text](https://i.imgur.com/hejONHO.png)

**Usage:**<br/>
Add each consume with `/bc update`. The bar only shows a consume while its buff is missing,
or when it has less than 5 minutes left (it flashes under 2 minutes). Right-click an icon to use it.

Weapon buffs (oils, stones, poisons, Spellstone/Firestone) apply straight to your weapon:
right-click applies to your main hand, Shift + right-click to your off hand.

Consumes that don't stack count as covered: with Elixir of Greater Strength up, Juju Power stays
hidden (and the other way round), even if only one of them is on the bar. Any food buff covers every food.

**Keybinds:** Key Bindings > AddOns > BuffCheck3. "Consume slot 1" always uses the first icon on the bar.

**Notes:**
* The bar can't add, remove or rearrange icons in combat (a game restriction). It updates as soon as combat ends.
  Timers keep counting down in combat.
* 4.0 stores consumes by item ID, so lists from 3.x and earlier are reset once. Re-add them with `/bc update`.

**Commands:**<br/>

| Command | |
|---|---|
| `/bc update` | add/remove consumes (Shift-click an added one to move it up) |
| `/bc options` | open the options panel |
| `/bc show`, `/bc hide` | show/hide the bar |
| `/bc lock`, `/bc unlock` | lock/unlock the bar (drag it while unlocked) |
| `/bc horizontal`, `/bc vertical` | bar direction |
| `/bc resize <25-400>` | scale the bar, default is 100 |
| `/bc reset` | move the bar back to the center |
| `/bc missing` | print added consumes that aren't in your bags |
| `/bc debug` | print API/buff diagnostics (include this in bug reports) |
| `/bc debug item <link>` | print the IDs BuffCheck3 sees for an item |
| `/bc debug buffs` | print your current buffs with their spell IDs |

This addon was made by Kaymon-Netherwind \<Scuba Cops>. If you find
any bugs or issues with the addon contact him in game or on discord Kaymon#3528.
