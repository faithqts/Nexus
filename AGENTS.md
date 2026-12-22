# Nexus repository instructions

Shared instructions for coding assistants. Nexus is a standalone World of Warcraft Retail addon. The repository root is the addon folder and `Nexus.toc` lists every file that loads, in order.

## WoW API

- Use the `wow-api` MCP server at `http://10.80.0.21:38765/mcp` as the authoritative API reference. It covers Retail 12.1.7 (interface 120107), which is the version Nexus targets.
- The server also holds history and PTR data. Use `get_api_history` and `get_patch_changes` to see when something changed. Do not change code for a PTR version unless asked.
- A CVar missing from the client list can still matter. Search Blizzard's interface source for it before calling it unused.
- Read its `midnight-12-1-7` skill before API work. Use `search_api` to find candidates, `get_api` for exact signatures and secret-value rules, and `list_namespace` to browse a system.
- Look up every new or changed API call, event and widget method before using it. If the server is unavailable, say so and ask before using another source.
- Do not rely on Blizzard's deprecated globals. They exist only while the `loadDeprecationFallbacks` CVar is on.
- Treat secret values as opaque. Check the matching `C_Secrets` function before comparing or calculating with aura, cooldown, cast or unit stat values.
- Defer protected frame changes until combat ends.

## Modules, commands and settings

- `modules/registry.lua` holds the module list. Each module registers its key, title, aliases, commands and lifecycle there.
- Give each settings page a `category` when it fits an existing one. Categories, their pages and `/nx help` sort themselves by name.
- Every command belongs under `/nx`. The only other slash commands are true shortcuts in `modules/common/slashCmds.lua`.
- Register events, timers and frames only while a module is enabled.
- Settings pages are per module and use `modules/settings/builder.lua`. Defaults come from `NX.Defaults` in `core.lua`.
- Keep SavedVariables names, keys and setting variable names stable. Never reset user data on a version change.

## Local checks

- Run `luacheck . --config .luacheckrc` before handing work back. The release workflow stops on any warning.
- Keep test scripts, build scripts and ZIPs out of the repository. The workflow builds the release ZIP.
- To update the local Retail install, copy `Nexus.toc`, the Lua files it lists and `media/` (without the voice folders), then compare the copies with the source.

## Versions and releases

- Any change other than to `Nexus.toc` itself needs a new `## Version:` in `Nexus.toc`. The value has no `v` prefix; tags do.
- `.githooks/pre-commit` and `.githooks/pre-push` enforce this. Turn them on once per clone with `git config core.hooksPath .githooks`.
- A push to `master` runs `.github/workflows/release.yml`. It lints, creates the `v<version>` tag if it is new, builds the ZIP, publishes a GitHub release and announces it on Discord. A pushed `v*` tag must match the TOC version.
- The workflow reads `## Version:` and `## Title:` from the first root `*.toc`. The ZIP is named `<title without spaces>-<version>.zip` and contains one folder named after the TOC file.
- The ZIP excludes development files. Add new development files or folders at the root to the `rsync` exclusions in the workflow.
- The workflow needs the `GITHUB_TOKEN` and `DISCORD_WEBHOOK_URL` secrets.

## Commits

- Commit or push only when asked. The main branch is `master`.
- Do not add `Co-Authored-By` or any AI attribution to commits or pull requests.
- Include a `Release Notes:` section in the commit body with plain `- ` bullets. The workflow builds the release notes from it.
- Do not put double quotes in those bullets. Use real line breaks, not `\n`. In PowerShell, write the message to a temporary file and use `git commit -F <file>`.
