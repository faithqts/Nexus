# Nexus 12.1.7.11

Standalone Retail quality of life addon. The repository root contains Nexus.toc. The code is based on the retained 12.1.5.1 installation with the selected modules and fixes from the combined 12.1.7.6 build. Character tracking and exports live in MyAltManager. Both addons work independently.

## Commands

Every command starts with `/nx` (or `/nexus`).

- `/nx` opens the settings. Related modules share a category there, sorted by name. `/nx <module>` opens the category at that module, for example `/nx vault`.
- `/nx help` lists every module. `/nx help <module>` lists its commands.
- Most modules accept `on`, `off`, `toggle` and `status`, for example `/nx durability off`.
- `/nx layout edit` opens the layout editor. Drag a tile or resize it from a corner. Hold Alt for free movement, use the arrow keys to nudge and hold Shift for ten-pixel steps. Save applies the positions account-wide. Escape and combat cancel edits.
- `/nx deposit list` opens the Warband bank deposit list.
- `/nx gold status` shows live settings and the last result. Set the amount to keep on your character with `/nx gold set <gold>` before `/nx gold on`. Zero deposits all carried gold. Reopen the bank after changing the target. Nexus waits up to 30 seconds for bank access and submits one transfer at most per visit.
- `/nx talents target` lists the target build. Review it before `/nx talents on`.
- `/nx sell add` and `/nx sell remove` take an item ID or link. `/nx sell list` opens the item manager. `/nx sell clear` asks for confirmation.
- `/nx routes` requires APR for route selection. Keep APR installed and remove standalone APR-Faiths.

The old `/wad`, `/wbsync`, `/atl`, `/autosell` and `/mouse` commands are gone. Use `/nx deposit`, `/nx gold`, `/nx talents`, `/nx sell` and `/nx mouse`.

These shortcuts can be turned off on the Shortcuts page: `/rl`, `/cd` and `/cdm`, `/wa`, and `/em`, `/edit`, `/editmode` and `/editmenu`. Nexus leaves a command alone if Blizzard or another addon already uses it. In 12.1.7 Blizzard's own `/cdm` opens the Cooldown Manager, `/cd` starts a countdown and `/em` is an emote.

### Quest automation

Open **Nexus → Quests**. This replaces the AutoTurnIn addon and is based on it (by Alex Shubert). It accepts and hands in quests as you talk to NPCs. It starts off on a fresh installation.

- Hold the bypass key (Shift by default) as you talk to an NPC to do it yourself. The conversation stays paused until you close it.
- Each quest in an NPC's list has a cross icon. Click it to stop Nexus accepting or handing in that quest on any character. An open quest has a "Skip this quest" checkbox instead, and "Skip this NPC" covers everything an NPC offers.
- `/nx turnin list` shows and edits skipped quests and NPCs. `/nx turnin skip <quest ID>` and `/nx turnin unskip <quest ID>` do the same in chat.
- Reward rules are on **Quest Rewards**. Junk selling and repairs are on **Merchants**, coordinates on **Maps**, and cinematics on **Cinematics**.
- The first time both addons are loaded on an account, Nexus copies AutoTurnIn's settings and lists, then offers to turn AutoTurnIn off. While AutoTurnIn is on, Nexus leaves these jobs to it.

### AutoSell

Open **Nexus → Merchants**. Turn on Enable and choose Sell gear, Sell listed items or both. The merchant button sells one combined batch of up to 12 stacks. Automatic selling starts at merchant open. Keep selling until done repeats until no matching items remain or a sale stalls. Earlier sales may leave the 12-item buyback list.

- Gear defaults to soulbound weapons and armor at item levels 210–270 and quality Poor through Epic. Include unbound gear is optional. Protect upgrades compares current item levels against each matching combat slot. Empty and unknown slots stay protected. For a one-handed weapon, a two-handed main weapon covers an empty off-hand. Use `/nx sell gear` to see each carried item's level and eligibility without selling.
- The account list starts empty. It sells whole matching stacks and cannot bypass gear protections. Use `/nx sell check` to inspect eligibility without selling. Open `/nx sell list` for sales or `/nx deposit list` for deposits. Alt-click a bag item or drag it onto the item icon to add it to the visible list.
- Protect profession gear defaults on. Turning it off allows tools and accessories through the gear level, quality and binding filters without a combat-slot upgrade comparison. Saved sets, recipes, crafting reagents, trade goods and the Philosopher’s Stone are protected. The sole material exception is explicitly listed Resourceful Rebar (247725). AutoSell scans all carried bags including the reagent bag. The additional English transmutation text check is language dependent.
- Fresh installations start with sale, transfer and talent automation disabled. Existing MyAltManager selling preferences carry over.

## Local checks

Run `luacheck . --config .luacheckrc` from the repository root. A push to `master` with a new version builds and publishes the release.

Account-wide options use NexusSuiteDB, NexusVendorDB, NexusSellList, NexusDepositDB, NexusGoldDB and NexusTalentDB. NexusDepositImport is consumed once for pre-staged lists. Money events update MyAltManager independently when installed.
