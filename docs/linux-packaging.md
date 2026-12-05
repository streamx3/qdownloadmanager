# Build a Linux Debian package

Run the packaging script **on Debian or Ubuntu**, as your regular user. It asks
for the Qt kit to build with, bundles its runtime privately, and writes a checked
`.deb` to `dist/`. It does not install packages or change Chrome registration.

Build on the same distribution release and CPU architecture as the test machine.
For several target releases, use the oldest supported release with a compatible
Qt kit and test each target. This is a native build, not a macOS cross-compiler or
a universal Linux package.

## Prerequisites

Install build tools and the development/runtime libraries needed by the Qt kit.
For a typical Debian/Ubuntu desktop:

```sh
sudo apt update
sudo apt install build-essential cmake ninja-build python3 dpkg-dev binutils \
  file patchelf libgl1-mesa-dev libegl1-mesa-dev libxkbcommon-dev \
  libfontconfig1-dev libfreetype-dev libx11-xcb-dev libxcb-cursor-dev \
  libxcb-icccm4-dev libxcb-image0-dev libxcb-keysyms1-dev \
  libxcb-render-util0-dev libxcb-randr0-dev libxcb-shape0-dev \
  libxcb-xfixes0-dev libxcb-xkb-dev libxkbcommon-x11-dev \
  libsm-dev libice-dev libglib2.0-dev libdbus-1-dev libssl-dev \
  libwayland-dev ca-certificates xdg-utils
```

Package names and optional plugin dependencies vary by release and kit. CMake
must be 3.21+ and Python 3.10+. See Qt's
[Linux requirements](https://doc.qt.io/qt-6/linux-requirements.html) if a selected
plugin has additional dependencies. The script reports missing tools or libraries.

Install a **shared Qt 6.9+ Linux desktop kit**, including Core, Gui, Network,
Qml, Quick, Quick Controls 2, and Widgets. Include Qt Wayland for native Wayland
testing. The package requires the XCB and offscreen platform plugins as well.
Qt Test is not required by this packaging path. Node is not required.

Select the kit prefix, for example `~/Qt/6.10.2/gcc_64` or
`~/Qt/6.10.2/linux_gcc_arm64`, containing both `bin/qtpaths` (or `qtpaths6`) and
`lib/cmake/Qt6/Qt6Config.cmake`. Select neither the parent version directory nor
the `bin` directory. A distribution's multiarch `/usr` Qt layout is not supported
by this prompt; use a standalone SDK prefix. Its tools must run on the build host.

## Build

From the repository root:

```sh
./scripts/build-deb.sh
```

Enter the Qt directory when prompted. Spaces in the path are supported; enter
the path without surrounding quotes. `~/` is expanded. For an unattended build:

```sh
./scripts/build-deb.sh --qt-prefix "$HOME/Qt/6.10.2/gcc_64" --jobs 4
```

The result is typically `dist/qdownloadmanager_0.4.1-1_amd64.deb` (or `arm64`).
The app version comes from CMake. To distinguish a rebuilt package of the same
app version, use `--revision 2`; existing output files are never replaced.
`--output-dir PATH` changes the destination. `--help` lists all options.

Each invocation uses a fresh `build/deb/package.*` directory so a previous Qt
selection cannot leak through the CMake cache. Build files, staging files, and
logs remain there for troubleshooting. Remove individual old build directories
when no longer needed.

The script builds in Release mode, runs CPack, extracts the package, checks its
required files and every ELF file's dynamic dependencies, and rejects Qt library
references outside the extracted package. It then runs the real app/bridge
integration test with isolated settings, an offscreen UI, and a local HTTP
fixture. Only a successful result is copied to `dist/`. This test does not launch
Chrome or access Reddit. `--skip-smoke-test` skips that integration run for
diagnosis; file and dependency checks still run.

For distribution, `--maintainer 'Name <email@example.com>'` sets the Debian
Maintainer field. `--qt-license-dir /path/to/notices` includes license notices
for the supplied Qt distribution. The package includes the application's MIT
license and Dr Stein attribution; those do not replace Qt's or its dependencies'
licenses. Supply the notices appropriate to the Qt build you redistribute.

## Install and connect Chrome

Copy the `.deb` to the matching Linux machine, then install it with apt so system
dependencies are resolved (substitute the actual filename):

```sh
sudo apt install ./qdownloadmanager_0.4.1-1_amd64.deb
qdownloadmanager
```

There is also a QDownloadManager application-menu entry. The target machine does
not need the selected Qt SDK. The package carries the app, bridge, extension,
Qt libraries, QML imports, plugins, translations, and icons. System libraries
such as glibc, graphics libraries, and OpenSSL come from apt dependencies. Qt
deployment uses the official
[runtime deployment API](https://doc.qt.io/qt-6/qt-deploy-runtime-dependencies.html)
and [CPack's Debian dependency scanning](https://cmake.org/cmake/help/latest/cpack_gen/deb.html).

Install Google Chrome separately, then:

1. Launch QDownloadManager and choose a save folder.
2. Click **Register Chrome bridge** in the app. This writes a per-user Google
   Chrome native-host manifest pointing to the installed bridge.
3. Open `chrome://extensions`, enable Developer mode, and choose **Load unpacked**.
   Select `/usr/lib/qdownloadmanager/bin/extension` (the app's extension-folder
   action also opens it).
4. Check that the extension connects. After upgrades, reload the unpacked
   extension and refresh the affected tabs; quit/reopen the app.

Registration is intentionally performed by the user, not by a root package
install hook. Re-register if an earlier development build used another bridge
path. Automatic registration targets Google Chrome, not Chromium or browsers
inside Snap/Flatpak sandboxes. Existing settings/history are preserved.

Private runtime files live under `/usr/lib/qdownloadmanager/`; the command in
`/usr/bin/qdownloadmanager` launches the private executable. The bridge and
extension stay beside that executable. Menu entries, icons, documentation, and
licenses live under `/usr/share/`.

Uninstall with `sudo apt remove qdownloadmanager`. Per-user settings, saved
images, and Chrome registration remain. If permanently uninstalling, remove the
extension in Chrome and its `cc.qdownloadmanager.bridge.json` manifest from
`${XDG_CONFIG_HOME:-$HOME/.config}/google-chrome/NativeMessagingHosts/`.

## Linux validation and troubleshooting

On the test machine, check startup from the menu and terminal, theme changes,
header controls, resizing, close-to-tray and Quit, folder opening, bridge
registration, image transfer, duplicate filename policy, and restart persistence.
Test both X11 and Wayland sessions where available. The packaged offscreen test
does not validate window-manager behavior or Chrome integration. Reddit and the
previous unreproduced missing-overlay report remain deferred separately.

- **Wrong Qt folder/version:** choose the Linux kit itself, with Qt 6.9+.
  A macOS, Windows, or different-architecture kit cannot run here.
- **Configure or deployment reports a missing library:** install the matching
  development/runtime package on the build machine and rerun. Missing system
  libraries prevent dependency scanning and are not silently bundled away.
- **CPack fails (for example `dpkg-shlibdeps: error: cannot find library`):**
  the full CPack output, including the lines that scroll off the terminal, is in
  `cpack.log` inside the retained build directory.
- **Qt platform plugin fails:** run `QT_DEBUG_PLUGINS=1 qdownloadmanager` from a
  terminal. Use a Qt kit containing the required plugin and install its reported
  dependencies. `QT_QPA_PLATFORM=xcb qdownloadmanager` can test XWayland when
  native Wayland is unavailable and XWayland is installed.
- **Custom header misbehaves:** try `qdownloadmanager --native-title-bar` and
  record the desktop environment and display protocol with the report.
- **Apt reports unavailable dependencies or GLIBC version errors:** rebuild on
  the target release with a compatible Qt kit. A package built on a newer distro
  is not guaranteed to run on an older one.
- **Output already exists:** use a new `--revision` or output directory.

As of 2026-12-05, a real package build passes on Linux Mint 22.3 with Qt 6.12.0,
including the extracted-package dependency check and the packaged integration
suite. Clean-machine installation and a desktop/Chrome session test are still
pending.
The script runs packaged-binary checks on Linux; it does not sign packages or
publish an apt repository.
