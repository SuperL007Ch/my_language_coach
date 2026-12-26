# Installation

Language Coach is a self-hosted application. This guide describes the existing Linux development setup and points to the one-file Linux beta package when it is available. The project has been exercised on Linux; Windows and macOS have not been verified.

## Linux beta package

For ordinary desktop use, follow [Linux installation](linux-installation.md). It covers the AppImage and portable archive, first launch, ChatGPT sign-in, practice, upgrades, and keeping or removing personal data. No developer tools are needed to run a built package.

## Run from the source checkout

The source workflow requires Flutter, Node.js 22, npm, and a modern browser.

1. Install Flutter and Node.js 22 using their official project instructions.
2. From the repository root, install the locked dependencies:

   ```sh
   flutter pub get --enforce-lockfile
   cd functions
   npm ci
   cd ..
   ```

3. Start the backend in one terminal:

   ```sh
   cd functions
   npm start
   ```

4. Start the Flutter development frontend from the project root in another terminal:

   ```sh
   flutter run -d chrome --web-port 5173
   ```

5. On the host computer, open the local app and complete ChatGPT sign-in. The OAuth callback remains on `127.0.0.1:1455`.

The backend stores user configuration, credentials, SQLite learning records, and backups under `~/.config/my-language-coach/` by default. `COACH_DATA_DIR` can select an alternate directory. Keep this directory private and backed up. See [Privacy](../PRIVACY.md).

## Optional private phone access

Private mobile access is an advanced, optional setup. It requires the owner to configure Tailscale and use the existing private device access workflow. Follow [Private device access](private-device-access.md). Desktop operation does not require Tailscale. Never enable Funnel or router port forwarding for this app.

## Build a Linux release package

Maintainers can build the Linux x86_64 packages with `bash scripts/build-release-linux.sh`. The requirements and verification scope are in [Linux packaging](linux-packaging.md).
