# CraftBridge

Search Craft documents and blocks via the `cr` keyword.

Commands:

* `cr <query>`: search Craft documents and blocks.
* `ct`: preview today's Daily Note and today-tagged tasks.
* `cn <title>`: create a Craft document.

Modifiers:

* Enter opens the selected Craft item.
* Cmd+Enter copies a Craft URL.
* Option+Enter copies a Markdown link when available.
* Ctrl+Enter opens Craft search for the selected item or query.

Configure the workflow variables in Alfred:

* `provider`: `auto`, `api`, or `local`.
* `api_url`: optional Craft API base URL.
* `api_key`: optional private API key; not exported.
* `auth_header`: defaults to `Authorization`.
* `auth_prefix`: defaults to `Bearer `.
* `space_id`: optional override. When blank, CraftBridge infers the largest local Craft space.
* `default_folder_id`: optional folder for `cn`.
* `local_index_dir`: optional override for Craft local SearchIndex files.
* `max_results`: maximum Alfred results, capped at 40.

API mode is optional. In `auto` mode, CraftBridge uses the Craft API when
configured; otherwise it tries the read-only local Craft SearchIndex fallback.
