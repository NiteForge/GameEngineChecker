# Changelog

All notable changes to **Game Engine Checker Reforged** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **Check All Games in Library (50-Game MediaWiki Batching)**: Added **"Check All Games in Library (Batch)"** to the main menu alongside **"Check Selected Games"**, querying up to 50 titles per single HTTP request via PCGamingWiki's MediaWiki `action=query&prop=revisions` API (with automatic redirect & normalization resolution) so thousands of games are scanned in seconds.
- **Reforged Edition (`v3.1.0`)**: Adopted and modernized under **NiteForge** (`Game Engine Checker Reforged`). Bumped version to `3.1.0` so Playnite's addon updater never overwrites Reforged with upstream `3.0.0`.
- **Context Menu Support**: Added `GetGameMenuItems` so you can check engines directly from the game right-click menu as well as the main menu.
- **Background Progress & Cancel**: Runs inside Playnite's `ActivateGlobalProgress` dialog with per-game progress, cancel button, and `BufferedUpdate()` database batching.
- **Multi-Engine Tagging**: Adds all engines listed on PCGamingWiki for a game instead of only the first entry.

### Fixed
- **Fixed PCGamingWiki `cargoquery` `permissiondenied` Error**: Replaced PCGamingWiki's now-restricted `action=cargoquery` endpoint with the public MediaWiki `action=query&prop=revisions` batch API parsing `{{Infobox game/row/engine|...}}`.
- **Fixed Steam AppList 404 Breakage (#715)**: Removed the dead `ISteamApps/GetAppList/v2` download that broke the entire extension. Steam games and games with Steam store links query PCGamingWiki by `Steam_AppID`, GOG games by `GOGcom_ID`, and all other PC games directly by escaped `_pageName`.
- **Fixed `TagIds` Null Assignment**: Properly initializes `List<Guid>` instead of assigning a scalar `Guid`.
- **Fixed Single-Error Batch Abort**: Network errors on one game are logged and skipped instead of aborting the entire batch.
