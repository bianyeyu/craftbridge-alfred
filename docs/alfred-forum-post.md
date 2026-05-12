# Alfred Forum Draft

Title: CraftBridge - Search Craft and open today's Daily Note from Alfred

CraftBridge is a small native Swift workflow for searching Craft from Alfred.

Current beta commands:

* `cr <query>` searches Craft documents and blocks.
* `ct` previews today's Daily Note and today-tagged tasks.
* `cn <title>` creates a Craft document.

API setup is optional. Without a Craft API connection, the workflow uses Craft's
local read-only SearchIndex fallback. The local fallback is useful for testing
and day-to-day personal use, but it depends on Craft's private local index
layout and may change if Craft changes its internals.

The workflow is a GitHub/community beta. It is not yet Alfred Gallery ready
because the bundled Swift binary is not signed and notarised.

Repository:
https://github.com/bianyeyu/craftbridge-alfred

Download:
Use the latest GitHub release and import `CraftBridge.alfredworkflow` into
Alfred.

Feedback I am especially interested in:

* Whether Craft local SearchIndex paths work across different macOS setups.
* Whether the `ct` daily preview finds the expected tasks.
* Keyword conflict reports for `cr`, `ct`, and `cn`.
