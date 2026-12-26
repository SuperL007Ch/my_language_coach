# Installation

## Current support status

The current project and build commands have been exercised in a Linux development environment with Flutter and Node.js 22.22.1. This is not a clean-install certification. Windows and macOS are not yet verified. iPhone access is an optional advanced setup described in [private device access](private-device-access.md).

## Requirements

- Linux host for the currently documented setup.
- Flutter SDK compatible with the Dart constraint in `pubspec.yaml`.
- Node.js 22 and npm.
- A browser with modern web platform and IndexedDB support.
- An eligible ChatGPT account for AI features. Availability and allowances depend on the user's plan, settings, and applicable credits.

## Desktop setup

1. Clone the repository and enter the project directory.
2. Install project dependencies:

   ```sh
   flutter pub get
   cd functions
   npm ci
   cd ..
   ```

3. In the first terminal, start the backend:

   ```sh
   cd functions
   npm start
   ```

4. In a second terminal at the project root, start the Flutter development server:

   ```sh
   flutter run -d chrome --web-port 5173
   ```

5. Open the local frontend on the host and complete ChatGPT sign-in there. OAuth callbacks remain on the host's loopback backend.

For the combined build-and-private startup flow (which requires a configured Tailscale host), from the project root run:

```sh
bash start-private.sh
```

This builds Flutter web and TypeScript, then starts the local and private-device servers. It requires Tailscale signed in on the host and its device DNS/login information. After an existing build, `bash start-private.sh --skip-build` skips compilation.

Do not expose backend or frontend ports with router forwarding or Tailscale Funnel.

## Optional iPhone access

Use the advanced [private device access guide](private-device-access.md). The host PC stays in control of ChatGPT OAuth and SQLite data. Tailscale Serve provides the private HTTPS route; a phone is paired with a temporary code and can be revoked in Settings. This is not automatic browser storage sync or a public hosting service.

## Data locations

By default, the backend uses `~/.config/my-language-coach/`; `COACH_DATA_DIR` can select another directory. Back up this directory securely. The host stores OAuth credentials separately from account-scoped learning databases. See [Privacy](../PRIVACY.md) before using personal or business content.
