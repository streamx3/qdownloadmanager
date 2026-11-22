# QDownloadManager

A Qt 6 desktop app, a Chrome Native Messaging bridge, and a Manifest V3
extension for saving images to this computer. The compact QML interface provides
connection status, downloads, recent files, and settings. Themes and the
integrated window header follow [Dr Stein](https://github.com/streamx3/dr_stein).

**Current versions:** desktop **0.4.1**, extension **0.3.1**, local protocol **v1**.
Reddit is the only built-in website; custom domains remain configurable.

- [Current design](docs/design.md): UI behavior, themes, icon assets, and architecture.
- [Progress and open work](docs/progress.md): completed milestones, validation, and unresolved reports.
- [Local protocol](docs/protocol.md): framing, transfers, filename checks, and appearance messages.
- [Proposed shared catalog](docs/database/README.md): SQLite design; not integrated yet.

```text
Image button → extension service worker → Chrome native host → local IPC → Qt app
```

The user launches the app. Chrome launches only the headless bridge. There is no
remote relay server, account, or listening TCP port in the product.

## What works

- Image buttons on `reddit.com` and its subdomains, including old Reddit.
  Linked originals are preferred to thumbnails. Lazy-loaded and dynamically inserted
  images are discovered; small avatars and icons are skipped.
- Chrome fetches the original image with the source page's referrer and streams
  bounded chunks to the app, preserving file formats and animated GIFs. An optional URL mode lets the desktop
  app fetch public files itself. The app also has an **Add link** button.
- Shared queue with 1–20 simultaneous downloads, pause/resume, cancel, live progress,
  persistent recent history, folder selection, and reveal in Finder/Explorer.
- Filename checks with **Skip** (default) or **Overwrite** settings. Overwrite
  replaces the old file only after a successful transfer; skip avoids fetching it.
- Hover-only image buttons with a checkmark for existing filenames and a
  spinner while saving. Keyboard focus also reveals the button. Visible images
  refresh their status from the app every three seconds.
- Safe filenames, temporary files, disconnect cleanup, and
  request/response correlation. Clearing history never deletes saved files.
- Four Dr Stein palettes (teal, blurple, Apple blue, grey), each with dark/light
  schemes and a system-following option. Theme changes apply immediately.
- An integrated title bar: native traffic lights on macOS; caption controls on
  Windows/Linux. The header stays visible while the content scrolls.
- Optional system-tray/menu-bar behavior and completion notifications where the
  OS supports them. Closing the app normally quits unless background mode is on.
- Local native-host registration from the setup screen or a Python utility.
- A stable development extension ID from the public key in its manifest:
  `mffndkhpgldamhbcnnaofcklhemocinb`.

## Build

Requires CMake 3.21+, a C++17 compiler, and Qt 6.9+ with Core, Gui, Network, Qml,
Quick, Quick Controls 2, Widgets, and Test (when testing is enabled). Node 20+ and
Python 3.10+ are needed for tests, Linux packaging, and the optional registration utility.
The extension has no npm dependencies and requires Chrome 116+.

```sh
cmake -S . -B build -G Ninja \
  -DCMAKE_PREFIX_PATH=/path/to/Qt/6.x/platform \
  -DCMAKE_BUILD_TYPE=Debug
cmake --build build
```

On this Mac, the Qt prefix is `/Users/andrii/Qt/6.10.2/macos`.

```sh
cmake -S . -B build -G Ninja -DCMAKE_PREFIX_PATH=/Users/andrii/Qt/6.10.2/macos
cmake --build build
open build/qdownloadmanager.app
```

On Linux, run `build/qdownloadmanager`. On Windows, run `qdownloadmanager.exe`
from the build output directory (often `build/Debug` for Visual Studio generators).
Run in a Qt-configured environment or deploy the Qt DLLs with `windeployqt`.
`qdm-native-host` must be beside the app executable. On macOS both binaries are
inside `qdownloadmanager.app/Contents/MacOS`.

For a Debian/Ubuntu test package, run this **on Linux** as your regular user:

```sh
./scripts/build-deb.sh
```

It prompts for the Qt 6.9+ kit directory, builds and checks a `.deb` with a private
Qt runtime, and writes it to `dist/`. See the [Linux packaging guide](docs/linux-packaging.md)
for prerequisites, noninteractive options, installation, and Chrome setup.

## Connect Chrome

1. Launch QDownloadManager and choose the save folder.
2. Click **Register Chrome bridge**. This registers the current executable path
   for your user, without administrator access. Register again if you move it.
3. Open `chrome://extensions`, enable **Developer mode**, click **Load unpacked**,
   and select this repository's `extension` folder. The desktop app's **Show
   extension folder** button opens it for you.
4. Finish the app's setup. Open the extension popup and click **Connect**.
5. Visit Reddit, hover over a large image, and click its ↓ button. Keep the desktop app
   running until the image is saved. Reload previously open pages if necessary.

In the extension's settings, add website domains and additional image-CDN domains.
Chrome requests host access for additions. Removing a website removes its buttons
and blocks new requests; Chrome's previously granted permission remains until you
revoke it in the browser. The default network grants cover Reddit and its
`i.redd.it`, `preview.redd.it`, and `external-preview.redd.it` image hosts.

### Downloads and appearance

The three-line menu opens settings. **Downloads at once** is an editable spinbox
from **1 to 20**; changes commit on Enter or when the field loses focus. Invalid
or unfinished input restores the last valid value. The desktop queue enforces
the same range for browser transfers and native URL downloads.

Choose **Skip** (default) or **Overwrite** for an existing filename. Checks cover
the selected folder only. A checkmark means a matching filename exists; it does
not mean the bytes or hashes match. Clearing history leaves the saved files alone.

Settings → Appearance offers **Teal**, **Blurple**, **Blue**, and **Grey**, plus
**Dark**, **Light**, and **System**. The sun/moon button switches light and dark.
The default is blurple/dark. Qt exports its actual rendered colors and resolved
scheme to the popup, extension settings, and image overlays. Open extension pages
and visible-image status checks refresh the theme about every three seconds.
Offline extension surfaces keep the last valid theme. There is no extension-side
theme selector.

The integrated title bar is enabled by default. macOS retains native traffic
lights and its system window frame. Windows uses app-drawn caption buttons;
Linux uses a frameless window with resize edges. The header stays visible while
content scrolls. Turn off **Integrated title bar** and restart to restore the
system title bar, or use `--native-title-bar` for one launch. Close honors
**Keep running when closed**; Quit exits. Windows/Linux window behavior still
needs platform validation, and Windows Snap Layouts on hover are not implemented.

The brand icon is a teal download arrow on a dark rounded square. macOS uses a
native icon catalog and system rendering, with a fallback ICNS for older releases;
it does not override the Dock icon with a PNG. Chrome artwork fills the icon canvas.
See [icon sources and regeneration](assets/icons/README.md) and
[Dr Stein attribution](third_party/dr_stein/README.md).

### Reddit coverage

Supported layouts include post images, displayed gallery slides, the
`/media?url=…` viewer, and expanded old-Reddit images. Known preview URLs resolve
to their original `i.redd.it` media-ID filename. External-preview URLs retain
signed query strings and may still be previews. Open shadow roots, including
roots attached later, are scanned. Galleries save one displayed image at a time.
Video players, closed shadow roots, and bulk gallery downloads are not supported.
Automated fixtures cover these supported layouts; live logged-in Reddit behavior
still needs confirmation. See the [open overlay report](docs/progress.md#open-work).

### Transfer mode and bridge registration

Keep **Chrome transfers the image file** selected to send the image **body**
through Native Messaging. Chrome makes a new request with browser-managed
credentials and a source-page referrer; it does not extract the page's cached
response. **Desktop app downloads the URL** sends only the URL, without the
browser's session or referrer, so it may receive a different image variant.

The equivalent command-line registration on macOS is:

```sh
python3 scripts/register_host.py \
  --host "$PWD/build/qdownloadmanager.app/Contents/MacOS/qdm-native-host"
```

On Linux/Windows, pass the corresponding native-host executable path. Add
`--manifest-dir build/native-manifest` to inspect a generated manifest without
changing Chrome registration. Remove registration with
`python3 scripts/register_host.py --uninstall`.

The bridge identifies as `cc.qdownloadmanager.bridge`. Changing the extension's
manifest key or publishing under another ID requires updating
`extension/identity.json`, rebuilding, and registering again. The checked-in
manifest contains a public key only.

### Updating an existing installation

1. Pull the repository changes and rebuild the desktop app.
2. Fully quit and reopen QDownloadManager; closing the window may leave it in the tray.
3. Reload QDownloadManager at `chrome://extensions`, then refresh website tabs.
4. Register the bridge again only if the app or bridge executable moved.

The extension ID and native-host identity survived the rename, so reinstalling
is unnecessary. Existing installations retain their original internal
`DownloadHelper` data directory, settings, history, and chosen save folder;
new installations use `QDownloadManager`.

On the first upgrade to extension 0.3.0 or later, saved site and image-host lists
reset to Reddit defaults. An explicitly empty website list stays disabled.
Subsequent custom edits are retained. Re-add custom domains in settings if needed.
App 0.4.1 / extension 0.3.1 update the icon artwork; the local protocol stays v1.

### Connected, but no image button

“App connected” confirms the native connection, not page injection or image eligibility.
Check the popup's **Enabled** list, reload the website, and hover a fully loaded
image. Both its natural and displayed dimensions must be at least 100×80 pixels;
the image must be visible and its host allowed. Keyboard focus also reveals the
button. A page element covering an image or a closed shadow root may prevent detection.
Direct image-host pages need their domain in **Enabled websites**, not just
**Additional image hosts**. If the issue persists, record the page URL, extension
version, enabled domains, and whether it happens on all images or one layout.
The reported missing-overlay issue remains unresolved; see [progress](docs/progress.md).

## Validation

```sh
ctest --test-dir build --output-on-failure
npm test
npm run check
python3 tests/database_test.py
python3 tests/linux_package_test.py
python3 tests/integration.py \
  --app build/qdownloadmanager.app/Contents/MacOS/qdownloadmanager \
  --host build/qdownloadmanager.app/Contents/MacOS/qdm-native-host
```

The Qt UI tests load the actual QML, click the theme/settings controls, render
all eight palette/scheme combinations, check system-following behavior and native
title-bar fallback, centered header glyphs, spinbox validation/keyboard entry, and
close-to-tray behavior. Backend tests cover the 20-transfer queue limit. On macOS, run
`QT_QUICK_BACKEND=software build/qdm-ui-tests` to additionally check native
traffic-light metrics; CTest runs its portable offscreen version.

The integration test uses isolated settings, an offscreen UI, the real bridge
process, and a temporary loopback HTTP fixture server. It checks startup order,
multi-chunk byte equality, queue advancement, name collisions, disconnect cleanup,
native downloading, HTTP failures, and graceful quit with a live client and
unfinished transfer. It does not install anything into Chrome.
Use the equivalent executable paths on Linux/Windows.

The packaging tests exercise argument handling, failure handling, and dependency
verification with fixtures and mocked build tools. They do not build a real
Linux package. The packaging script itself checks the extracted `.deb` and runs
the integration suite against its binaries by default.

The optional automated DOM/CSS test runs in a temporary headless browser profile:

```sh
npm install --no-save playwright
# Or point QDM_PLAYWRIGHT_MODULE to an existing playwright/index.mjs.
QDM_CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" node tests/browser-ui.mjs
QDM_CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" node tests/reddit-browser.mjs
QDM_CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" node tests/extension-pages.mjs
```

It loads the real content script with a controlled message responder and checks
hover/focus visibility, busy state, persistent checkmarks, disk-status refresh,
and lazy-image changes. Reddit fixtures also cover shadow DOM, recycled gallery
slides, viewer URLs, delayed components, and legacy post metadata. It does not exercise Chrome's actual native-host launch;
the separate integration test covers the real bridge and desktop app.

`extension-pages.mjs` loads the actual unpacked extension in an isolated Chrome
profile (requires Chrome with the `Extensions.loadUnpacked` debugging API). It
tests settings saves with granted sites, Chrome's manifest pattern validation,
denied-permission handling, all eight palette/scheme combinations, live theme
sync, and offline/older-app behavior. The native app boundary and a denied prompt
are controlled fixtures; it does not click Chrome's native permission dialog.
Set `QDM_CAPTURE_DIR` to save light/dark popup and settings screenshots.
To compare against actual Qt-rendered themes, run CTest with
`QDM_UI_CAPTURE_DIR=/tmp/qdm-qt-themes`, then run `extension-pages.mjs` with
`QDM_QT_THEMES=/tmp/qdm-qt-themes/themes.json`. The browser checks every exported
color and verifies that Qt's scheme wins when Chrome prefers the opposite mode.

For a browser smoke test:

```sh
python3 -m http.server 8765 --bind 127.0.0.1 --directory tests/fixtures
```

Add `localhost` to the extension's enabled websites, visit
`http://localhost:8765`, save the large image, then add a lazy image and save it.
The 40px avatar should have no button. Try pausing/cancelling a larger transfer,
closing/reopening the app, and downloading the same image twice.

For an isolated UI capture, use `--data-dir`, `--screenshot`, and `--quit-after`
(add `--settings` to capture Appearance):

```sh
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  build/qdownloadmanager.app/Contents/MacOS/qdownloadmanager \
  --data-dir build/preview-data --screenshot build/preview.png --quit-after 2000
```

The bridge honors `QDM_DATA_DIR` for the same isolated setup. Never set it in a
normal Chrome registration unless the UI is also using that directory.

## Current limits

- This is a development build, with an unpacked extension. A Linux `.deb` build
  script with private Qt deployment is available for testing; its first real
  Linux build/install validation is pending. Store publishing, signing/notarization,
  automatic updates, and other platform installers are not yet included.
- Browser transfers are capped at 2 GiB. Only HTTP(S) image resources are supported;
  page-owned `blob:` URLs, video-as-GIF players, canvas content, and DRM content
  are outside this version. Images smaller than 100×80 displayed pixels are skipped.
- Being visible on a page does not guarantee an image is fetchable. SameSite/
  partitioned cookies, anti-bot protections, hotlink checks, and redirects may
  still prevent transfer. Browser mode rejects redirects rather than fetching
  an unapproved destination. It never exports cookies to the desktop app.
- Browser-mode pause retains bytes, but a prolonged pause may cause the image
  server to close its stream. Native URL-mode pause restarts from byte zero.
  Interrupted jobs appear as failed on restart and need to be requested again.
- The app records successful and failed history locally. URLs and browser cookies
  are not written into history. Temporary files are removed on ordinary failure,
  cancellation, or disconnect; a hard process crash can leave `.qdm-*.part` files.
- macOS is the locally validated platform. Windows and Linux paths/code are
  included but need testing on those operating systems.

See [docs/protocol.md](docs/protocol.md) for framing, commands, and lifecycle rules.

The proposed shared catalog is in [docs/database/README.md](docs/database/README.md),
with an executable draft schema and tests. It is not integrated into the app.
