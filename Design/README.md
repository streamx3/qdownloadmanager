# QDownloadManager design references

The [current design contract](../docs/design.md) describes desktop 0.4.1 and
extension 0.3.1: local-app connection flow, integrated header, themes, image
controls, validated download settings, and platform icons.

[Progress and open work](../docs/progress.md) records which behavior is implemented,
which checks have passed, and what remains unresolved or proposed.

The [Nocturne mockup](mockup/readme.md) is the original visual exploration. Its
HTML screens and simulated interactions are retained for reference. Relay-server
connections, mock OS permission prompts, the gear button, and three concurrency
choices are superseded by the Qt implementation. Use the current contract when
making product changes rather than extending those historical flows.

Runtime layout and tokens live in `qml/`; extension visuals live in `extension/`.
Brand artwork, native macOS icon sources, and regeneration instructions live in
[assets/icons](../assets/icons/README.md).
