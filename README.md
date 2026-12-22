# KomaPort

Convert manga reader backups and migrate libraries across **Aidoku**, **Paperback**, **Tachiyomi / Mihon**, **Tachimanga**, and **Mangayomi** — with full chapter reconciliation, reading progress transfer, and loss accounting.

Built with Flutter (Monochrome Liquid Glass) and powered by [`AokazeNozomi/unisource`](https://github.com/AokazeNozomi/unisource).

## Supported Formats

| Format | Read | Write | Notes |
| --- | :---: | :---: | --- |
| **Aidoku** (`.aib`) | Yes | Yes | Full library, chapters, reading history, tracking |
| **Paperback** (`.pas4` / `.zip`) | Yes | Yes | Paperback 0.8 & 0.9 archives, progress markers, tabs |
| **Tachiyomi / Mihon / SY / J2K / Yokai / Neko** (`.tachibk`) | Yes | Yes | Mihon protobuf schema with legacy field preservation |
| **Tachimanga** (`.tmb`) | Yes | Direct | Direct field-preserving conversion with Mihon |
| **Mangayomi** (`.backup`) | Yes | — | Reads Mangayomi backup archives into migration pipeline |

## Architecture

- **`packages/komaport_core`** — Pure, web-compatible Dart conversion core: backup codecs, normalized library data, chapter reconciler, loss accounting, destination writers, and migration pipeline built directly on `UnisourceSession` and `UnisourceLoader`.
- **`packages/komaport_cli`** — Command-line converter (`komaport`), backup merger, and local Relic web conversion server.
- **`packages/komaport_ui`** — Monochrome Liquid Glass design system (`KomaPortTheme`, `KomaBackdrop`, `KomaWorkspaceShell`, `KomaCover`, `KomaCheckmark`, `KomaEmptyState`, `KomaFloatingProgressPill`).
- **`lib/`** — Adaptive Flutter app (`Migrate`, `Extensions`, `Repositories`, `Settings`) with app-wide persisted extension repositories, local caching & version updates, tag-free match review with uniform portrait covers, and per-item overrides.

## Quick Start

### Flutter App

```bash
flutter pub get
flutter run
```

### CLI

```bash
dart run packages/komaport_cli/bin/komaport.dart convert --help
```

### Verification

```bash
# Pure Dart core (VM + Web)
cd packages/komaport_core && dart test && dart test --platform chrome

# CLI & native formats
cd packages/komaport_cli && dart test

# Flutter app & UI
flutter test
```

## License

MIT — see [LICENSE.md](LICENSE.md).
