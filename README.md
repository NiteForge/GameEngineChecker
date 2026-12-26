<div align="center">
  <img src=".github/assets/social-banner.png" alt="Game Engine Checker Reforged Banner" width="100%" />

  # Game Engine Checker Reforged

  **Automatically detect and tag PC game engines in Playnite using PCGamingWiki — without Valve's deprecated Steam AppList API.**

  [![CI](https://github.com/NiteForge/GameEngineChecker/actions/workflows/ci.yml/badge.svg)](https://github.com/NiteForge/GameEngineChecker/actions/workflows/ci.yml)
  [![GitHub Release](https://img.shields.io/github/v/release/NiteForge/GameEngineChecker?include_prereleases&label=Version&color=brightgreen&logo=github)](https://github.com/NiteForge/GameEngineChecker/releases/latest)
  [![Playnite](https://img.shields.io/badge/Playnite-Desktop%2010+-7c3aed?logo=gamepad&logoColor=white)](https://playnite.link)
  [![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
  [![Support](https://img.shields.io/badge/Support-donate.goover.dev-ff69b4?logo=ko-fi&logoColor=white)](https://donate.goover.dev)
</div>

---

## ✨ Features

- **Check All Games at Once (50-Game Batching)**: Run **"Check All Games in Library (Batch)"** from the main menu to scan your entire PC library in 50-title batches via PCGamingWiki's public MediaWiki API (no restricted `cargoquery` or dead Steam AppList dependency).
- **Non-Blocking Progress & Cancel**: Uses Playnite's `ActivateGlobalProgress` and `BufferedUpdate()` so Playnite never freezes during large scans.
- **Game Context Menu + Main Menu**: Run directly from a game's right-click menu or the Extensions menu.
- **Multi-Engine Tagging**: Adds clean `[Engine] <Name>` tags for all engines reported by PCGamingWiki.

---

## 🤝 Contributors & Support

- See [CONTRIBUTORS.md](CONTRIBUTORS.md) and [CHANGELOG.md](CHANGELOG.md).
- Support my Playnite Reforged projects at [donate.goover.dev](https://donate.goover.dev).
