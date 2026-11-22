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

## Verifying an icon update

Rebuild and fully quit/reopen the desktop app. Verify the actual bundle in Finder
and Spotlight as well as the source PNG: macOS can render a legacy icon differently
from its input pixels. The 0.4.1 fix was checked through native system icon lookup.
If the old icon remains, confirm the result points to the rebuilt app rather than
another installed copy. A targeted bundle-change notification was sufficient to
refresh the local cached entry; no global cache reset was needed.

When changing the brand background, keep the portable SVG fill and the native
`QDownloadManager.icon/icon.json` fill in sync. The arrow layer is regenerated
from the SVG automatically. See [current design](../../docs/design.md) and
[validation history](../../docs/progress.md#validation-record).
