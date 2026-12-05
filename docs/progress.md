# QDownloadManager progress

Last reviewed **2026-11-22**. Desktop **0.4.1**, extension **0.3.1**, local protocol
**v1**. Latest app release commit: [`a56c16a`](https://github.com/streamx3/qdownloadmanager/commit/a56c16a).
The project is a working development build with an unpacked Chrome extension.

## Current status

| Area | Status |
| --- | --- |
| Desktop + native bridge + extension | Implemented; user-launched UI and Chrome-launched headless bridge. |
| Browser image bytes | Implemented; bounded chunks, source-page referrer, browser-managed credentials, format preservation. |
| Download queue | Implemented; 1–20 simultaneous jobs, pause/resume, cancel, history, safe writes. |
| Duplicate filenames | Implemented; Skip/Overwrite, live checks, busy detection, checkmarks. No hash/recursive deduplication. |
| Reddit | Implemented with automated layout fixtures; live-session validation remains open. |
| Other built-in sites | Removed; custom domain configuration is still available. |
| Themes | Implemented; four palettes, three scheme preferences, desktop-authoritative extension colors. |
| Window header | Implemented; native macOS traffic lights and native-title-bar fallback. Windows/Linux need platform testing. |
| Brand icons | Native macOS catalog and fallback ICNS; portable and Chrome assets regenerated. |
| Shared SQLite catalog | Design and executable schema draft only; not integrated. |
| Linux packaging | Qt-kit prompt, private runtime deployment, `.deb` generation, extracted-package checks, and integration-test hook implemented. Real build passes on Linux Mint 22.3 / Qt 6.12.0; clean-machine install pending. |
| Distribution | Unpacked extension; other platform installers, signing/notarization, store publishing, and updates pending. |

## Completed milestones

| Date | Commit | Outcome |
| --- | --- | --- |
| 2026-11-22 | See this record's Git history | Linux package preparation: interactive/noninteractive Qt selection, CPack DEB, private runtime, menu/icon integration, and build/install guide. |
| 2026-11-22 | `a56c16a` | App 0.4.1 / extension 0.3.1: native macOS icon rendering, cleaner rounded-square shape, removal of the observed bright edge artifact, matching portable/Chrome assets. |
| 2026-11-02 | `10c48cc` | App 0.4.0 / extension 0.3.0: QDownloadManager naming, three-line settings glyph, validated 1–20 spinbox and backend limit, Reddit-only defaults. |
| 2026-11-01 | `4a08886` | Supplied settings gear and full-canvas Chrome icons; gear later superseded by the menu glyph. |
| 2026-11-01 | `18402b9` | Image-overlay buttons and notices follow the desktop's rendered theme. |
| 2026-11-01 | `91ff2a8` | Bundled teal icon, corrected crescent, centered header glyphs. |
| 2026-11-01 | `bfe670d`, `281c3b3` | Qt theme authority across extension pages and corrected optional host-permission requests. |
| 2026-11-01 | `e5c0e1f` | Dr Stein palettes and integrated window header. |
| 2026-11-01 | `75b19b3`, `c966c9f` | Hover/overlay cleanup and Reddit image/gallery support. |
| 2026-11-01 | `586789f` | Desktop, bridge, extension, chunked browser transfers, filename policies, shutdown fix, and shared-catalog proposal. |

## Validation record

These are completed checks from the implementation sessions, not a claim that
every suite was rerun for this documentation update.

**Linux package build, 2026-12-05:** `scripts/build-deb.sh` with Qt 6.12.0 on
Linux Mint 22.3 produced `qdownloadmanager_0.4.1-1_amd64.deb`; the dependency
check (130 ELF files, all Qt inside the package) and the packaged integration
suite passed. Two Qt 6.12 deployment changes needed fixes: policy QTP0008 had
emptied the QML plugin list, so their Qt libraries were not bundled and
`dpkg-shlibdeps` failed, and only the `xcb` platform plugin was deployed by
default. The package was not installed on a clean machine.

**Linux packaging preparation, 2026-11-22:** Nine script/dependency-verifier tests
passed using fixture files and mocked build tools. Bash syntax and ShellCheck
passed. The existing macOS CMake build passed with the install changes. No Linux
Qt build or `.deb` installation was run on this Mac; those remain the next checks.
The packaging script runs dependency checks and the real packaged app/bridge
integration suite on Linux unless the integration run is explicitly skipped.

**Icon update, 2026-11-22:** CMake build and isolated app launch passed. All
portable sizes were checked for white alpha-edge pixels; Chrome artwork reached
all four canvas sides. The compiled bundle catalog/ICNS and icon-name metadata
were verified. macOS's native icon lookup reproduced the old speckled rim and
rendered the updated bundle with a clean edge. A targeted filesystem notification
refreshed the cached icon at the original build path. Spotlight's own UI was not
separately automated. The legacy ICNS was extracted and visually inspected;
older macOS releases were not run.

**App 0.4.0 / extension 0.3.0, 2026-11-02:** Qt backend and UI suites passed,
including twenty active transfers, queue advancement, persistence, spinbox
keyboard/focus/invalid-input behavior, theme rendering, and centered glyphs.
The real app/bridge integration suite passed byte equality, collision handling,
disconnect cleanup, HTTP errors, and graceful quit with unfinished transfers.
All 24 Node tests and JavaScript syntax checks passed. Isolated Chrome checks
covered extension settings/permissions, theme synchronization, hover/focus,
state glyphs, lazy images, and Reddit shadow-DOM/gallery/viewer fixtures.

**Catalog proposal:** draft schema tests cover relational integrity, aliases,
hash collisions, file locations, versioned edits, and optimistic conflicts.
They do not validate a deployed multi-app catalog. See the
[database proposal](database/README.md) and [validation commands](../README.md#validation).

## Open work

The user deferred live Reddit checks and the unreproduced overlay report while
preparing Linux testing; both remain recorded below.

1. **Missing image overlay — reported 2026-11-11, unresolved.** The native
   connection is shown as healthy, but the image button is absent. No affected
   page URL/version or reproduction has been supplied yet. Capture the URL,
   installed extension version, enabled domains, hover behavior, and whether all
   images or a particular layout fail. Then distinguish disabled-site/injection
   issues from image-host eligibility and hit-testing. The icon artwork update
   does not fix this report.
2. **Validate live Reddit sessions.** Fixtures pass; a prior signed-out probe
   encountered a human-verification challenge. Confirm logged-in feed, gallery,
   and media-viewer behavior against the current site, including overlays.
3. **Review the shared catalog before implementation.** Confirm the image/version/
   location model, alias meanings, normalization, and shared writer contract.
   Implement migration/indexing/read-only queries before downloader integration;
   add a durable operation journal before destructive deduplication or editing.
4. **Validate Windows and Linux.** On Linux, run the new
   [package script](linux-packaging.md), install its `.deb` on a matching clean
   machine, then test registration, X11/Wayland window controls, resizing, tray
   behavior, and filesystem rules. Windows build/deployment validation remains open.
5. **Prepare distribution.** Linux test packaging is implemented; release packaging
   validation, other platform installers, signing/notarization, extension-store
   identity, and update delivery remain future work.

No SQLite integration, deduplicator, or library manager work has started in this
repository. Those applications remain intended consumers of the proposed format.

## Handoff and update checklist

- Pull the repository and build with Qt 6.9+; generated icon assets are already
  tracked, so Xcode's icon tools and Sharp are only needed to regenerate artwork.
- For Linux test handoff, use `./scripts/build-deb.sh` on Debian/Ubuntu and follow
  the [Linux packaging guide](linux-packaging.md). The Qt SDK path is selected there.
- Fully quit/reopen the rebuilt app. Reload the extension and refresh web pages.
- Register the bridge on a new machine, or again when its executable path moves.
- Preserve the stable extension key and native-host identity when using the
  existing registration. Never copy a registration path from another machine.
- Existing desktop settings/history stay in the legacy internal data directory
  when present. The extension's one-time 0.3.0 migration resets site lists to
  Reddit defaults; later edits persist and an empty website list stays disabled.
- Consult [design](design.md), [protocol](protocol.md), and the [README](../README.md)
  before changing cross-component behavior. Update this record when an open item
  is reproduced, resolved, or explicitly deferred.
