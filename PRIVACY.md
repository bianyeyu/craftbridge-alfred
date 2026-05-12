# Privacy

CraftBridge runs locally as an Alfred workflow plus a bundled Swift executable.

In local mode, it reads Craft's local SearchIndex SQLite files from the standard
macOS Craft container:

```text
~/Library/Containers/com.lukilabs.lukiapp/Data/Library/Application Support/com.lukilabs.lukiapp/Search/SearchIndex_*.sqlite
```

Search and today's preview are read-only. CraftBridge does not modify Craft's
local database files.

Creating a document opens Craft's `craftdocs://` URL scheme with the title you
entered in Alfred. No background sync service is installed.

If you configure `api_url`, CraftBridge sends requests only to that Craft API
endpoint. If you configure `api_key`, Alfred stores it as a password field and
marks it as non-exported from the workflow.

CraftBridge does not auto-update, does not install dependencies, and does not
send telemetry.
