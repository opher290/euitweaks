# EUI Nuts & Bolts

Extra quality-of-life options for EllesmereUI (WoW Forever). Standalone addon that requires EllesmereUI.
Everything is off until turned on. Written to EllesmereUI's contribution rules (ASCII, line-1 client gate,
zero cost while off) so each module can be sent upstream as its own PR.

Settings live in their own "Nuts & Bolts" section of the EllesmereUI panel (`/nuts`), because EUI's plugin API only
lets an addon add a section of its own. Changes to EUI's own pages (Auto Repair cog, Blizzard Skins+ tab) have to go
upstream as PRs.

Status: Carrot on a Stick ported. Untested in game, not compile-checked (no Lua toolchain in the build sandbox).
