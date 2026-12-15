# WipeInsurance

For paladins. Shows who in your group can get everyone back up after a wipe. In combat, click a name to Divine Intervention them: they ride out the wipe, then rez the rest of you.

Get it on [CurseForge](https://www.curseforge.com/wow/addons/wipeinsurance).

## The list

Best pick on top:

1. **Rezzers without a Soulstone**: priests, then paladins, shamans, druids.
2. **Anyone with a Soulstone**: they'll get up on their own anyway, so they go last, dimmed. You can hide them.

Within each of those, people in range of Divine Intervention come first. The order keeps up with who's in range until the fight starts, then it stays put.

The first name is your best pick. Its line is taller than the rest, so it's easier to click in a hurry.

Icons show what each person has: their rez, a Soulstone, a shaman's Reincarnation. Hover a name for details.

In a fight, a name fades when they're out of range. When someone dies, their name turns small and grey with a skull beside it, so you can skip them at a glance.

The title line shows your Divine Intervention: **Ready**, minutes left on the cooldown, or **No Symbol of Divinity** if you're out of reagents. Zoning into a dungeon or raid without one also warns you in chat.

## Key binding

Set one under **Key Bindings > WipeInsurance**. It casts on your first pick who isn't dead, then the second, then the third. The key shows next to the title, or **[No keybind]** if you haven't set one. Click it to jump to the key bindings. It isn't shown while you have no Symbol of Divinity.

If your pick is out of range the cast just fails, so click another name.

## Good to know

- **Combat only.** Clicking a name or hitting the key out of combat does nothing, so you can't burn DI by accident before the pull.
- **The list is locked in during a fight.** The game won't let addons change what a button casts on in combat. If your group changes mid-fight, the title says **Updates after combat**.
- **Some things can't be seen:** whether a shaman's Reincarnation is up, whether they've got an Ankh, or who has Jumper Cables. Addons can't see other players' cooldowns, bags or professions.
- **Boss fights hide buffs from addons.** The list remembers the Soulstones it saw before the pull.

## Options

Gear icon on the list, `/wi`, or **Esc > Options > AddOns > WipeInsurance**.

**Shift-drag** the list to move it (there's a **Lock it** option if you keep bumping it).

- **Show it:** in a group, only in dungeons and raids, or never (the key still works).
- **Names:** how many to show.
- **Grows:** down, or up for a list sitting near the bottom of your screen.
- **List people with a Soulstone.**
- **Size.**
- **Show a sample:** fake names so you can place it without a group (`/wi test`).

There's a **Profiles** page too, if you want different settings per character.

Every option is also a command. `/wi help` lists them, e.g. `/wi list grow up`.

## Testing without a raid

Fake groups that go through the same sorting as a real one:

| Command | What you get |
|---|---|
| `/wi debug 5`, `10`, `20`, `40` | A random party or raid that size |
| `/wi debug nobody` | Nobody can rez |
| `/wi debug stones` | Every healer has a Soulstone |
| `/wi debug status` | Steps the title line through its states |
| `/wi debug off` | Back to your real group |

People randomly die and wander out of range while it runs. Chat prints the order and who got left out. Clicking a fake name casts nothing.

## Daylight UI

With [Daylight UI](https://daylightui.com), the list picks up its look: window, font, colors, icons. Turn off Daylight's Skins module and it goes back to its own look.

## My other addons

All on CurseForge:

- [EmergencyAnnounce](https://www.curseforge.com/wow/addons/emergencyannounce): tells your group when you use a protective cooldown on someone or a defensive cooldown on yourself.
- [CantHealAnnounce](https://www.curseforge.com/wow/addons/canthealannounce): for healers, tells your group when you can't heal and when you can again.

## Licence

Copyright (C) 2026 Garreth Stonecrash. GPL-3.0-or-later. See [LICENSE](LICENSE).

Uses [Ace3](https://github.com/WoWUIDev/Ace3) (see `Libs\Ace3-LICENSE.txt`) and [LibWindow-1.1](https://www.wowace.com/projects/libwindow-1-1) (public domain).
