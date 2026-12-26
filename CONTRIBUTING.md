# Contributing

Language Coach welcomes contributions from software developers, language teachers, linguists, translators, language learners, and accessibility specialists.

## Before opening an issue

Search existing issues, then describe one problem or proposal clearly. Include the app version or commit, operating system, steps to reproduce, and expected versus actual behaviour. Any example involving personal correspondence, exercise answers, or learning history must be fictional. Never attach credentials, OAuth files, databases, or private user text.

## Pull requests

1. Fork the repository and create a focused branch.
2. Explain the problem and the change in the pull request.
3. Add or update tests for behaviour changes.
4. Run the checks listed below and include their results.
5. Keep unrelated formatting or generated output out of the diff.
6. Link the related issue and note any privacy, migration, or compatibility impact.

## Code and learning quality

Use the existing Dart/Flutter and TypeScript conventions. Keep account data isolated, avoid logging user text or credentials, use fictional fixtures, and do not add analytics, ads, paid API fallbacks, or mandatory cloud services. Educational content must use natural, adult-appropriate language, clear objectives, sufficient context, and fair treatment of valid alternatives. Separate grammar errors from optional style advice.

For a development checkout, run:

```sh
flutter analyze
flutter test
flutter build web
cd functions
npm test
npm run build
```

## Licensing

By submitting a contribution, you agree that your contribution is provided under the project's GNU AGPL version 3 only (`AGPL-3.0-only`). Keep third-party notices and licences intact and identify any third-party material you add.
