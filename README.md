# Bullseye 0.5.0: live hunter range meter for WoW Forever

A big yardage number to your target that glides red to yellow to green, a
ruler with your Auto Shot zones painted on it, a dead zone alarm, a pet tether
and a one-line report after every fight.

## Download
**[Bullseye-0.5.0.zip](https://github.com/fus-rodahh/bullseye/raw/main/dist/Bullseye-0.5.0.zip)**

## Install
1. Unzip `Bullseye-0.5.0.zip` into `World of Warcraft/_forever_/Interface/AddOns/`
   so you get `AddOns/Bullseye/Bullseye.toc`. On Windows, open the zip and drag the
   `Bullseye` folder out; "Extract All" adds an extra folder and WoW will not see it.
2. Log in on your hunter and target anything. Drag the meter where you want it,
   then type `/bullseye lock`.
3. `/bullseye test` runs a demo sweep from 0 to 45 yards so you can see every color.

## What it shows
| Zone | Color | When |
|---|---|---|
| Melee | blue | 0 to 5 yd (Raptor Strike range) |
| Dead zone | red, screen edges pulse, alarm | 5 yd to your Auto Shot minimum (8) |
| Too close | yellow | first 3 yards past the minimum |
| Sweet spot | green | the middle of your Auto Shot range |
| Max range | yellow | last 5 yards before your maximum |
| Out of range | red | past your Auto Shot maximum (35, more with talents) |

**Shot coach:** a bar under the meter times every Auto Shot. Green MOVE means
move freely; yellow STAND STILL is the last half second, when moving delays the
shot; red STOP! if you move then. If your target is in range but Auto Shot has
stopped (after a Tab, a step during the aim, or a silent stop), the bar turns
red with NOT SHOOTING and an alarm. Aimed Shot and other casts don't trigger it.
The after-fight report counts the seconds you were in range but not shooting.

**Yardage on the enemy:** every hostile nameplate shows its range in the zone
color, your target's plate gets a big "20-25 yd", and the number also sits on
the target frame portrait. All three can be switched off in the settings.

Prefer something tiny? `/bullseye compact` switches to a slim one-line bar
filled with the zone color (`/bullseye full` switches back).

Other classes get a simple meter: green up to 30 yd, yellow to 40, red past it.

## How it measures (and why it works in combat)
The game gives add-ons no exact distance, so Bullseye brackets it ("20-28 yd")
from every "is the target within N yards?" check the Forever client answers on
enemies, in and out of combat:
* **Auto Shot** (`C_Spell.IsSpellInRange`): yes means 8 to 35 yards. Its real
  min and max are read from the game, so talents move the zones with you.
* **Interact checks**: 8 yards and 28 yards.
* **Item range checks** at 20, 30 and 35 yards (the item need not be owned).
  Items the client doesn't answer are skipped, never counted as "out of range".
* **Melee** comes from a 5 yard item check when the client answers it, or from
  your own main-hand swing landing (`PLAYER_SWING`). Melee abilities can't be
  used: on Forever they answer "in range" at any distance.

Friendly targets and your pet use LibRangeCheck-3.0. Any answer the client hides
as a secret value counts as unknown, never as an error.

## Commands
`/bullseye` settings · `lock` / `unlock` · `test` · `compact` / `full` · `scale 1.2` · `reset` ·
`stats` · `selftest` · `on` / `off`

## Please test
Run `/bullseye selftest` once out of combat and once in combat with a hostile
target, and send the chat lines (also saved in `WTF/.../SavedVariables/Bullseye.lua`).
That confirms which checks your client answers.

## Credits and licenses
* Based on **RangeDisplay** by mitch0 (public domain), the most downloaded range
  add-on on CurseForge (about 4 million downloads). Bullseye is a new add-on that
  follows its approach; no RangeDisplay code or sounds are copied.
* Range data from **LibRangeCheck-3.0** by the WoWUIDev Community, MIT license
  (bundled unchanged with its LICENSE in `libs/LibRangeCheck-3.0/`).
* Blue melee state and the slim bar style are inspired by **Forever Deadzone**
  by Thunderz96 (MIT). Written fresh, no code copied.
* Forever range facts (which checks answer, the 0-0 melee trap, `PLAYER_SWING`)
  and the hostile item table come from the measurements in Thunderz's
  forever-addon-kit and Forever Deadzone (MIT).
* **LibStub**, public domain.

## Files
* `Bullseye/` the add-on: Core, Range (measuring), Meter (display), Alerts
  (alarm, sounds, fight report), Coach (shot coach), Plates (nameplates and portrait), Options, SelfTest.
* `tests/` mock client and 102 checks: `lua5.1 tests/test_bullseye.lua Bullseye`
* `mockups/src/` screenshot builder: `dump.lua` runs the real add-on code,
  `build.py` and `shoot.js` render the PNGs in `curseforge/`.
