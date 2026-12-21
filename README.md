# German Learning Coach

Flutter app for preparing German corrections and practice exercises.

## Use ChatGPT with your subscription

The app does not use a separately billed OpenAI API. Enter German text, choose **Copy prompt for ChatGPT**, then paste the copied prompt into ChatGPT while signed in to your account. The app does not authenticate to ChatGPT or receive the response; review results in ChatGPT itself.

The Firebase callable backend remains in the project for future work, but rejects AI requests by default. `OPENAI_API_ENABLED` defaults to `false` in `functions/src/index.ts`.

## Run

Install Flutter and Dart, then run:

```bash
flutter pub get
flutter run -d chrome
```

For native development, use `flutter run -d <device-id>` after connecting or starting a device. No Firebase emulator or API key is needed for the subscription prompt workflow.

## Tests

```bash
flutter test
cd functions
npm ci
npm test
npm run build
```
