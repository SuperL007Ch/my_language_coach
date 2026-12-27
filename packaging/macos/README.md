# macOS packaging source

The production builder is `../../scripts/build-release-macos.sh`. Run it on an Apple Silicon Mac. It assembles `Language Coach.app` and a drag-to-Applications DMG under the ignored `release/` folder.

The source bundle launcher starts the bundled Node runtime and existing local backend. The backend serves the compiled Flutter web app and remains on loopback. `launcher.mjs` stores mutable user data under `~/Library/Application Support/Language Coach`, never inside the app. It verifies both application health endpoints and an instance nonce, uses a per-user lock, and does not stop unidentified listeners.

The launcher has Linux-runnable unit tests. They do not establish that LaunchServices, Apple signing, Gatekeeper, notarisation, Finder, Keychain, or Apple Silicon Node behaves correctly; those need a real macOS test machine. See [macOS packaging](../../docs/macos-packaging.md).
