# CraftBridge for Alfred

CraftBridge is a small native macOS CLI and Alfred workflow for working with
Craft from the launcher. It can search Craft content, preview today's Daily Note
and tasks, and create new Craft documents.

## Usage

Search Craft documents and blocks via the `cr` keyword.

* Enter opens the selected result in Craft.
* Cmd+Enter copies the Craft deeplink.
* Option+Enter copies a Markdown link.
* Ctrl+Enter opens Craft's in-app search for the query.

Preview today's Daily Note and today-tagged tasks via the `ct` keyword.

* Enter on the first item opens today's Daily Note.
* Enter on a task opens that item in Craft.
* Cmd+Enter copies the selected Craft URL.
* Option+Enter copies a Markdown link for task items.
* Ctrl+Enter opens Craft search for task items.

Create a new Craft document via the `cn` keyword.

```text
cn Project brief
```

## Installation

Download `CraftBridge.alfredworkflow` from the latest GitHub release and open it
with Alfred.

CraftBridge currently ships as a GitHub/community beta. The workflow contains a
compiled Swift binary that is not yet signed and notarised, so it is not ready
for Alfred Gallery submission. Gallery readiness needs a signed/notarised binary
and more conservative default keywords.

## Configuration

Open the Workflow's Configuration in Alfred and set only what you need.

API mode is optional. Without an API connection, CraftBridge uses Craft's local
read-only SearchIndex fallback.

Configuration variables:

* `provider`: `auto`, `api`, or `local`.
* `api_url`: optional Craft API base URL.
* `api_key`: optional private API key; not exported by Alfred.
* `auth_header`: defaults to `Authorization`.
* `auth_prefix`: defaults to `Bearer `.
* `space_id`: optional override. When blank, CraftBridge infers the largest local
  Craft space from local SearchIndex filenames.
* `default_folder_id`: optional folder for `cn`.
* `local_index_dir`: optional override for Craft local SearchIndex files.
* `max_results`: maximum Alfred results, capped at 40.

Provider modes:

* `auto`: use the Craft API when `api_url` exists, otherwise local SearchIndex.
* `api`: use the Craft API only.
* `local`: use local SearchIndex files only.

## Privacy

CraftBridge runs locally. In local mode, it reads Craft's local SearchIndex
SQLite files from the standard macOS Craft container:

```text
~/Library/Containers/com.lukilabs.lukiapp/Data/Library/Application Support/com.lukilabs.lukiapp/Search/SearchIndex_*.sqlite
```

Search and `ct` preview are read-only. `cn` opens Craft's URL scheme to create a
document. The workflow does not install extra software, does not auto-update, and
does not send local-index data anywhere by itself.

If you configure `api_url`, requests are sent only to that Craft API endpoint.

## Development

Build and test the Swift package:

```sh
swift build
swift test
swift run craftbridge config-check
swift run craftbridge alfred-search "daily note"
```

Build the Alfred workflow package:

```sh
./Scripts/package.sh
```

The package is written to:

```text
build/CraftBridge.alfredworkflow
```

## Release Checklist

For a GitHub beta:

* Run `swift test`.
* Run `./Scripts/package.sh`.
* Confirm `build/CraftBridge.alfredworkflow` exists.
* Create a GitHub release and attach the workflow package.

For Alfred Gallery:

* Sign and notarise the bundled `craftbridge` binary.
* Use default keywords with three or more characters.
* Keep a main icon of at least 256x256 px.
* Follow Alfred's Gallery Style Guide.
* Share on the Alfred Forum first and collect feedback.
