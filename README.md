# German Learning Coach

A local Flutter web application for German correction through the official Sign in with ChatGPT open-source flow. ChatGPT OAuth credentials remain in a loopback-only Node backend; the Flutter browser never receives tokens. No Firebase project, API key, or separate API billing path is used.

## Start locally

Terminal 1:

```bash
cd ~/Projects/my_language_coach/functions
npm install
npm run build
npm start
```

Terminal 2:

```bash
cd ~/Projects/my_language_coach
flutter pub get
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 5173
```

The backend binds to `127.0.0.1:1455` and permits the Flutter web origin `http://127.0.0.1:5173`. On first use, select **Continue with ChatGPT**, approve both identity and ChatGPT plan usage in the official browser flow, and return to the app. Correcting German uses the authorized model and returns structured, validated JSON after a streamed Responses API request completes.

Backend credentials are written to `~/.config/my-language-coach/siwc-credentials.json` with owner-only directory and file permissions. Set `COACH_DATA_DIR` to use another private local directory. Set `COACH_ALLOWED_ORIGINS` only when intentionally changing the frontend origin.

## Prevent additional ChatGPT credit use

In ChatGPT open **Settings → Usage**. Turn off **Allow apps to use credits after reaching your usage limit**. Under **App limits**, set German Learning Coach below 100% or disable its plan usage. Also review automatic credit-purchase settings separately. The app never falls back to API-key billing.

## Checks

```bash
flutter analyze
flutter test
flutter build web --web-hostname 127.0.0.1
cd functions
npm test
npm run build
```

See [the integration notes](docs/SIWC_INTEGRATION.md) for the flow and current limitations.

## Learning data and device use

Learning metadata is stored in this browser's IndexedDB and keyed by the ChatGPT account email returned during sign-in. Original correspondence is never written to that database. Browser data is local to this browser and device; it does not sync to an iPhone. Cross-device sync requires a secured authenticated cloud repository and explicit conflict and privacy rules. The repository boundary is in `lib/learning/learning_store.dart` for a future Firebase implementation.

## Performance diagnostics

The local backend writes timing-only diagnostics to its terminal: credential reuse/refresh time, model discovery on cache misses, model response time, first model text time, JSON validation, and total backend request time. The browser console reports response body and JSON parse time. These diagnostics do not include credentials or submitted text. A before/after live ChatGPT comparison requires an authorised account and a controlled repeated test; no account was connected during this implementation, so the results cannot be presented as a measured live improvement.

The current practice release builds deterministic short exercises from correction topics. It does not yet include every requested exercise format, full review scheduling, trend charts, export UI, or reminder controls. These are known follow-up items rather than simulated features.
