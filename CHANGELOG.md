# Changelog

## Unreleased
- **Alt-click an item in your bags to keep it**: it's never mailed, whatever the rules say (handy for bind on equip gear you want to wear). Alt-click it again to undo. The item's tooltip shows *Courier: kept*. Turn the click off with `/courier altclick`.
- **Bind on equip gear**: a new row in the rules, *Bind on equip*, sends your unbound bind-on-equip armour and weapons (green and better) to one character, ready for the auction house. A single-item rule, or *keep*, beats it, and soulbound copies are never sent. Also `/courier boe Name` (or `clear`).

## v1.0.1
- The minimap button now works with addons that gather minimap buttons, such as Leatrix Plus ("Combine addon buttons"), HidingBar or ElvUI, which showed "This is a custom button" in place of its tooltip. It now uses the standard LibDBIcon library, and keeps its place on the minimap

## v1.0.0

- First release, for WoW Forever. Set who gets each kind of crafting material (Herbs, Cloth, Leather,
  Metal & Stone, Enchanting, Elemental, Cooking, Parts, Other), or single items, or keep an item.
- With Forever Alts installed, your characters' professions fill in the rules for you.
- At a mailbox, a panel beside the mail window shows what would go to whom, and **Send all** mails
  it, 12 items per letter.
- Soulbound and quest items are never sent, nor anything addressed to the character you're on.
- Item tooltips say where the item would be sent.
- **Minimap button**: left-click opens or closes the rules, right-click lists what your bags would send and to
  whom, drag it around the edge. Turn it off with the tick at the bottom of the rules window or `/courier minimap`.
- The rules window shows the version and has a **Help** button with the GitHub address to copy; `/courier help` prints both
