# Supported Formats & Workspace

## Backup Formats

| Format | Read | Write | Notes |
| --- | :---: | :---: | --- |
| **Aidoku** (`.aib`) | Yes | Yes | Full library, chapters, reading history, tracking |
| **Paperback** (`.pas4` / `.zip`) | Yes | Yes | Paperback 0.8 & 0.9 archives, progress markers, tabs |
| **Tachiyomi / Mihon / SY / J2K / Yokai / Neko** (`.tachibk`) | Yes | Yes | Mihon protobuf schema with legacy field preservation |
| **Tachimanga** (`.tmb`) | Yes | Direct | Direct field-preserving conversion with Mihon |
| **Mangayomi** (`.backup`) | Yes | — | Reads Mangayomi backup archives into the migration pipeline |

## Workspace Packages

- `packages/komaport_core` — Pure, web-compatible Dart codecs, normalized library model, chapter reconciler, loss accounting, and migration pipeline built on `unisource`.
- `packages/komaport_cli` — Command-line converter (`komaport`), backup merger, and local web conversion server.
- `packages/komaport_ui` — Monochrome Apple Liquid Glass design system.
- `lib/` — Adaptive Flutter desktop, tablet, mobile, and web app.

## CLI Usage

```bash
dart run packages/komaport_cli/bin/komaport.dart convert --help
```
