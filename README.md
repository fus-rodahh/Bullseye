# Bullseye 0.3.1: live hunter range meter for WoW Forever

A big yardage number to your target that glides red to yellow to green, a
ruler with your Auto Shot zones painted on it, a dead zone alarm, a pet tether
and a one-line report after every fight.

## Download
**[Bullseye-0.3.1.zip](https://github.com/fus-rodahh/bullseye/raw/main/dist/Bullseye-0.3.1.zip)**

## Install
1. Unzip `Bullseye-0.3.1.zip` into `World of Warcraft/_forever_/Interface/AddOns/`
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

**Yardage on the enemy:** every hostile nameplate shows its range in the zone
color, your target's plate gets a big "20-25 yd", and the number also sits on
the target frame portrait. All three can be switched off in the settings.

Prefer something tiny? `/bullseye compact` switches to a slim one-line bar
filled with the zone color (`/bullseye full` switches back).

Other classes get a simple meter: green up to 30 yd, yellow to 40, red past it.

## How it measures (and why it works in combat)
* The game has no exact distance for add-ons. Like RangeDisplay, Bullseye uses
  LibRangeCheck-3.0 to bracket the distance ("20-25 yd") from every spell, item
  and interact check the client still answers.
* On top of that it asks your hunter spells directly with
  `C_Spell.IsSpellInRange`: Auto Shot means "you can shoot", Raptor Strike / Wing
  Clip mean "melee". Spell range checks keep working in combat on the Midnight
  era client that Forever runs on, so the meter never goes blind mid-fight.
* Auto Shot's real min and max range are read from the game, so talents that
  add range move the zones with you.
* Any answer the client hides as a secret value counts as unknown, never as an
  error. If the client ever blocks an item check in combat, Bullseye switches to
  spells only for the rest of the session.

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
* **LibStub**, public domain.

## Files
* `Bullseye/` the add-on: Core, Range (measuring), Meter (display), Alerts
  (alarm, sounds, fight report), Plates (nameplates and portrait), Options, SelfTest.
* `tests/` mock client and 81 checks: `lua5.1 tests/test_bullseye.lua Bullseye`
* `mockups/src/` screenshot builder: `dump.lua` runs the real add-on code,
  `build.py` and `shoot.js` render the PNGs in `curseforge/`.
