# KomaPort Design & Architecture

## Visual System (Monochrome Liquid Glass)

- **Backdrop:** Deep graphite studio gradient in dark mode (`#0E1015 → #07080B → #030305`) and alabaster studio gradient in light mode (`#F8F9FC → #F0F2F7 → #E8ECF4`).
- **Color restraint:** Strictly monochrome navigation chrome, hairlines, and grouped cards so manga cover art and extension icons remain the only color on screen. Sapphire (`#0A84FF` dark / `#007AFF` light) is reserved for prominent primary CTAs, borderless text links, active switches, and trailing checkmarks.
- **Surface hierarchy:** Refractive Liquid Glass (`liquid_glass_renderer`) is reserved for floating chrome (desktop floating sidebar, compact bottom dock, empty-state emblem, floating progress pill, prominent buttons). Scrolling lists use solid inset-grouped cards (`GlassGroupedSection(surfaceStyle: GlassSurfaceStyle.solid, shape: komaSectionShape)`).
- **Adaptive shell:**
  - `width >= 840pt`: Collapsible `28pt`-superellipse floating sidebar (`248pt` wide) with top-left `[sidebar | gear]` pill, top-right `+` quick open button, and monochrome `44pt` capsule destination rows.
  - `width < 840pt`: Clean header bar and floating bottom Liquid Glass capsule dock.

## Package Boundaries

- `packages/komaport_core` has zero dependency on Flutter, `dart:io`, `dart:ffi`, `http`, or concrete runtime loaders — it compiles cleanly to both Dart VM and Web (`dart2js`).
- `packages/komaport_cli` and `lib/features/migration/runtime_bootstrap_io.dart` compose concrete `AidokuUnisourceLoader`, `PaperbackUnisourceLoader`, and `TachiUnisourceLoader` directly from `package:unisource/unisource.dart`.
- `lib/` follows a strict one-way layered structure (`features/` → `app/`) with no hand-written `part` files and directional layout primitives throughout.
