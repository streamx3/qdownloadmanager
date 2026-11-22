# QDownloadManager design

Current implementation: desktop **0.4.1**, extension **0.3.1**, protocol **v1**.
Reviewed **2026-11-22**. This document describes shipped development behavior;
future work is tracked in [progress](progress.md).

## Product and architecture

Save an image from an enabled website into a user-selected local folder with one
click. The user launches the desktop app. Chrome launches a headless native host
that connects to it. The product has no relay server or remote account.

```mermaid
flowchart LR
    Page[Image overlay] <-->|Requests and status| Worker[Extension service worker]
    Worker <-->|Native Messaging| Bridge[Headless native host]
    Bridge <-->|Local socket| App[Qt desktop app]
    App --> Folder[Selected save folder]
    App --> Settings[Settings and recent history]
```

In browser mode, Chrome fetches and streams image bytes; the desktop app writes
them. Native URL mode delegates HTTP fetching to Qt. Protocol framing, chunking,
collision handling, and lifecycle rules live in [protocol.md](protocol.md).
The shared SQLite catalog is a [proposal](database/README.md), not part of this diagram.

## Desktop layout

The default window is 400×680 pixels, with a 380×580 minimum. The integrated
52-pixel header stays above scrolling content. It contains the application title,
Add link, sun/moon, and a three-line settings menu; settings replaces the title
with “Settings” and exposes Back. Icon-only controls keep glyphs centered and
provide accessible names and focus states.

On macOS the header accommodates native traffic lights. Windows uses app-drawn
caption controls; Linux adds resize edges around a frameless window. The native
title-bar fallback is available in settings and via `--native-title-bar`.

| Screen or area | Implemented behavior |
| --- | --- |
| Setup | Choose a save folder, register the local Chrome bridge, and load the extension. Reddit is enabled by default. |
| Connection card | Distinguishes waiting for Chrome, connected, paused acceptance, and local server errors. |
| Current downloads | Filename, progress, transfer state, pause/resume, and cancel; supports multiple active jobs. |
| Recent files | Persistent completed/failed entries, reveal action, and clear-history action that preserves files. |
| Footer | Selected folder and Open folder action. |
| Appearance settings | Four palettes, dark/light/system, integrated title bar; changing title-bar mode requires restart. |
| Download settings | Folder, Skip/Overwrite, and an editable 1–20 spinbox; default concurrency is 2. |
| Behavior settings | Keep running when closed and completion notifications, where supported by the OS. |

Spinbox edits commit on Enter or focus loss; invalid/unfinished values restore
the last valid value. Increment/decrement and keyboard arrows respect the bounds.
The backend enforces the same range. Reducing the limit lets active transfers
finish while queued transfers wait.

Skip checks the selected destination folder by filename. Overwrite preserves the
old file until a successful replacement. Neither setting performs recursive
searches, hashing, or content deduplication. Quit always exits; window Close can
hide the app when keep-running behavior and a system tray are available.

## Themes and visual language

The original [Nocturne HTML mockup](../Design/mockup/readme.md) established the
compact layout. It is retained as a historical prototype, including its simulated
relay/permission flows. It is not an executable specification of the product.
Runtime tokens and controls are defined in [Theme.qml](../qml/Theme.qml),
[ActionButton.qml](../qml/ActionButton.qml), and [Icon.qml](../qml/Icon.qml).

- Palettes: teal, blurple, blue, grey. Default: blurple/dark.
- Schemes: dark, light, system. Qt resolves System mode.
- Typography: Inter when installed, otherwise the application font.
- Standard corner radius: 8 pixels. Use semantic surface, text, border, hover,
  focus, accent, and error colors rather than fixed colors in controls.
- Runtime UI glyphs are drawn in QML; the supplied Icons8 gear remains an archived
  asset and is no longer used by the settings button.

The desktop exports its actual rendered semantic colors and resolved scheme.
Popup, options, and image overlays use that snapshot; Chrome's preferred scheme
does not override it. Storage updates recolor existing controls without resetting
transfer state. The last valid snapshot persists offline. There is no separate
extension theme selector. [Dr Stein attribution](../third_party/dr_stein/README.md)
records the theme and window-chrome provenance.

## Extension and image controls

Reddit is the only built-in site. Custom website and CDN domains remain editable
with Chrome host access. Post images, displayed gallery slides, media viewers,
and expanded old-Reddit images have dedicated handling; galleries are not bulk saved.

Image buttons are 32×32 pixels with a centered 18-pixel glyph and a 10-pixel
corner radius. Eligibility requires a loaded, visible image with natural and
displayed dimensions at least 100×80 pixels and an allowed image URL. Page hover
shows only the control belonging to the image under the cursor; keyboard focus
also reveals it. Otherwise the control is transparent and does not receive pointer input.

| Image state | Presentation and action |
| --- | --- |
| Available | Download arrow; clicking requests a save. |
| Existing filename | Checkmark; click behavior follows Skip or Overwrite. |
| Saving / busy | Activity spinner; repeated saves do not start a second transfer to the same target. |
| Failure | Error state and explanatory notice; a new attempt can be requested. |
| App unavailable | Cached theme remains; existence state becomes unknown rather than retaining an unverified checkmark. |

Visible-image status polls about every three seconds also refresh the app theme.
The native connection indicator alone does not establish that the content script
loaded or that a page image passed eligibility/hover checks. The missing-overlay
report is still [open](progress.md#open-work).

## Brand and platform icon assets

The brand stays teal (`#3fc9c4`) on dark teal (`#0c1619`) across UI palettes.
The download arrow is retained; the background has flat sides and rounded corners.
Brand icons do not inherit the currently selected UI palette. Image-overlay
buttons do inherit it.

On current macOS, an opaque Icon Composer background and foreground arrow compile
into `Assets.car`. The system supplies the native shape and rendering. The bundle
selects it with `CFBundleIconName`; a compiled ICNS provides a legacy fallback.
Qt does not replace the native Dock icon with a PNG. This removes the speckled
rim observed when macOS adapted the previous transparent silhouette.

Portable PNG/ICO artwork has a rounded-square background. Chrome artwork removes
the outside inset so its shape reaches all four canvas edges, with transparent
corners. All outputs are checked in. Normal builds need no icon-generation tools;
regeneration requires Sharp and Xcode 26+ on macOS.
See [asset sources and build steps](../assets/icons/README.md).

## Design boundaries

The SQLite proposal separates logical images, byte versions, and file locations
so a future downloader, deduplicator, and library manager can share metadata.
Names, hashes, notes, tags, and aliases are specified there, but no catalog UI or
runtime database integration ships today. The [Linux packaging pipeline](linux-packaging.md)
builds a Debian package with a private Qt runtime and an adjacent native bridge
and extension. It checks extracted binaries before publishing the local artifact;
per-user Chrome registration stays in the app. Real Linux build/install validation,
other platform installers, signing, automatic updates, and video saving remain pending.
