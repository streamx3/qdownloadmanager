# QDownloadManager icon

`qdownloadmanager.svg` is the source: the existing download arrow in teal
(`#3fc9c4`) on a dark (`#0c1619`) rounded square with flat sides. The background is fixed across app
themes so the brand remains recognizable in Finder, the Dock, and Chrome.

The checked-in PNGs supply Qt's runtime icon on Windows/Linux and the tray icon.
Windows uses the ICO through a compiled resource.

On macOS, `QDownloadManager.icon` is the native Icon Composer source. Its arrow
is generated from the SVG; `icon.json` defines the opaque dark background.
Apple's compiler creates `Assets.car` for current macOS and
`qdownloadmanager.icns` for older releases. Both are checked in and copied into
the bundle. `Info.plist.in` selects the catalog with `CFBundleIconName` and the
fallback with `CFBundleIconFile`. macOS owns the outline and appearance; the app
does not replace its native Dock icon with a PNG at runtime. This avoids the
bright, uneven rim produced when macOS adapted the previous transparent shape. Chrome uses edge-to-edge versions in
`extension/icons`, including its toolbar, extension manager, and page headers.
Their SVG viewport excludes the desktop artwork's outer transparent margin;
the squircle reaches all four edges, with only its rounded corners transparent.

`settings.svg` is the Icons8 gear supplied by the user, preserved unchanged.
The current settings button uses a three-line menu glyph drawn in `qml/Icon.qml`.

To regenerate on macOS with Xcode 26 or later selected, install Sharp for Node and run:

```sh
node scripts/generate-icons.mjs
```

Alternatively set `QDM_SHARP_MODULE` to an existing Sharp entry module. The script
uses Apple's `actool` to compile the native catalog and fallback ICNS.
Ordinary CMake builds use the checked-in assets and do not need these tools.
