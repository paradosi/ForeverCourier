![Forever Mail Courier](https://raw.githubusercontent.com/paradosi/ForeverCourier/main/media/art/logo_400.png)

**Mails your crafting materials to the alts who use them, made for WoW Forever.**

Herbs to your alchemist, leather to your leatherworker, cloth to your tailor: set it up once, and at any mailbox one button sends everything in your bags to the right character, 12 items to a letter.

**WoW Forever only** (interface 16001). No libraries.

## Features

- **Category rules.** One recipient per Trade Goods category: Herbs, Cloth, Leather, Metal & Stone, Enchanting, Elemental, Cooking, Parts, Other.
- **Item rules** override the category (Copper Ore to the engineer even though Metal & Stone goes to the blacksmith), or **keep** an item so it's never sent.
- **Suggested from your professions.** With **Forever Alts** installed, your characters' professions fill in the rules for you; the highest skill gets the category.
- **A panel beside the mail window** shows who would get what before anything is sent.
- **Send all** mails it one letter after another, each subject listing what's inside ("Peacebloom x40, Silverleaf x20"). It stops and says why if a letter is refused, the mailbox closes or you run out of postage.
- **Never sent:** soulbound items, quest items, locked slots, and anything whose rule names the character you're playing.
- **Tooltip line** on every item with a rule: *Courier: to (name)*.
- **Minimap button** (left-click: the rules, right-click: what would be sent now, drag to move), which you can turn off.

## How to use it

1. `/courier` (or the minimap button) opens the rules.
2. Type a character's name for each category you want sent, or pick one from the list. **Suggest** fills the empty ones from Forever Alts.
3. **Bind on equip**: name a character to get your unbound bind-on-equip gear (green and better).
4. **Alt-click** an item in your bags to keep it (never sent); Alt-click again to undo.
5. For a single item, drag it onto the **+** slot, type a name or `keep`, and press **Add**.
6. Open any mailbox and press **Send all** in the Courier panel. **Stop** stops between letters.

## Slash commands

| Command | Does |
|---|---|
| `/courier` | Open or close the rules window |
| `/courier send` | Send all (at a mailbox) |
| `/courier stop` | Stop after the current letter |
| `/courier altclick` | Alt-click to keep on or off |
| `/courier boe Name` | Bind on equip gear to Name; `clear` instead of a name stops it |
| `/courier item [item] Name` | Item rule; `keep` or `clear` instead of a name |
| `/courier panel` | Turn the mailbox panel off or on |
| `/courier tooltip` | Turn the tooltip line off or on |
| `/courier minimap` | Show or hide the minimap button |
| `/courier help` | The version, the GitHub link and the commands |

## Help and bug reports

The rules window shows the installed version, and its **Help** button gives you the GitHub address to copy. Source, full documentation and issue tracker: [github.com/paradosi/ForeverCourier](https://github.com/paradosi/ForeverCourier)

Licence: MIT. The bundled fonts (Oswald, JetBrains Mono) are under the SIL Open Font License.
