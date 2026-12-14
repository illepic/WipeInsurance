# Changelog

## 1.0.6

- The first name in the list, your best pick, is now on a taller line with a larger name and icons, so it's easier to click in a hurry.
- Fixed: druids are now shown with Revive, the resurrect they have in WoW: Forever, instead of Rebirth. The tooltip no longer says a druid can only bring back one person.
- Someone who dies now shows as a small grey name with the skull, without their class color and icons, so they're easy to skip in the heat of the moment.
- The list now puts people in range of Divine Intervention above people out of range. Out of combat it follows people as they move, and it's sorted one last time as the fight starts. People with a Soulstone still come last.

## 1.0.5

- Fixed: a profile you picked could be forgotten at the next login, putting you back on Default. It happened when another addon, such as Questie, came with a newer Ace3 than this one. This addon now comes with the latest Ace3 code, which saves your choice under your character's full name (first name and surname).
- **After updating, check your profile.** If you picked one other than Default, you may need to pick it once more. The profiles themselves are kept.
- Removed the **Testing** section from the options. The test groups are still there as `/wi debug` commands.
- Removed `/wi debug 40 1234` (the same raid again, by its number). Every `/wi debug` makes a new group.
- The sample (`/wi test`) now works like the test groups: now and then one of its people dies or moves out of range, so you can see the fading and the skull.
- The Profiles page is the standard Ace3 one again: its "Current Profile" line is no longer widened.

## 1.0.4

- Lighter: the title line is no longer worked out while the list is hidden, and it isn't redrawn when nothing changed. Nothing changes in game.

## 1.0.3

- The key next to the title is hidden while you have no Symbol of Divinity.

## 1.0.2

- Code tidied to match EmergencyAnnounce and CantHealAnnounce. Nothing changes in game.

## 1.0.1

- Packager bump. Nothing changes in game.

## 1.0.0

- First release. Shows who in your group can get everyone back up after a wipe. In combat, click a name to Divine Intervention them.
- Rezzers first, people with a Soulstone last.
- A key binding for your first pick, under WipeInsurance in Key Bindings, shown next to the title.
- Boss fights hide buffs from addons, so it keeps the Soulstones it saw before the pull.
- Only works in combat, so a stray click before the pull does nothing.
- Shows when DI is ready, its cooldown, or that you're out of Symbols of Divinity.
- Grows down or up. Shift-drag to move it.
- Profiles, and every option as a /wi command.
- Daylight UI look when Daylight UI is loaded.
- Fake parties and raids for testing: /wi debug.
