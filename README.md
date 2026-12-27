# Language Coach

Every day, people use artificial intelligence to correct their writing. Too often, the corrections are copied, pasted and forgotten.

Language Coach turns everyday writing into personalised language learning. It helps learners understand their mistakes, practise what they have learned and gradually become more confident and independent.

Language Coach is a free, open-source, self-hosted application. The software has no ads, paywalls, application subscription fees, developer analytics, or separately billed API fallback. AI use depends on the user's own eligible ChatGPT plan, its allowances and settings, and any applicable credits.

Language Coach is an independent community project. It is not affiliated with or endorsed by OpenAI.

## What it does

- Corrects writing and provides a professional rewrite and an additional polished version, with explanations and highlighted changes.
- Offers AI-generated translation practice and feedback, saved exercise history, repeat practice, and discussion of exercise answers.
- Tracks learning topics, corrections, exercise attempts, vocabulary, and course statistics.
- Supports these practice directions: English → German, German → English, German → French, German → Latin, and Latin → German.
- Provides per-course levels from A1 to C2. Latin levels are approximate. German output uses Swiss Standard German spelling where applicable; English explanations are available in the German learning flow.
- Keeps learning data on the user's host in SQLite with local JSON backups. Private access from a user's own devices can be set up with Tailscale Serve and device pairing.

There is no built-in speech or pronunciation practice at this time. The course and AI features depend on the capabilities and availability of the user's authorised ChatGPT account.

## Privacy and AI use

The host stores ChatGPT OAuth credentials locally with restrictive file permissions. Learning history is stored under the host user's configuration directory in account-separated SQLite files and local backups. In browser-only development or during legacy-data recovery, records may also be present in that browser's IndexedDB.

Writing submitted for correction, exercise-generation context, and answers submitted for AI evaluation are sent to OpenAI through the user's authorised ChatGPT connection. Do not submit confidential company material unless you have permission to do so. See [Privacy](PRIVACY.md) for details, export, deletion, and network behaviour.

## Installation

The planned Linux x86_64 distribution is a self-contained AppImage, with a portable `.tar.gz` alternative for computers without AppImage/FUSE support. macOS Apple Silicon packaging is being prepared; no macOS release is available yet. See [installation](docs/installation.md), [Linux installation](docs/linux-installation.md), or [macOS installation status](docs/macos-installation.md).

Quick start from the project directory:

```sh
flutter pub get
cd functions && npm ci && cd ..
bash start-private.sh
```

The script builds the web frontend and TypeScript backend and starts the PC and private-device listeners on loopback. It requires a signed-in Tailscale host configuration. For ordinary local development, follow the instructions in [docs/installation.md](docs/installation.md).

## Linux distribution

The packaging command is `bash scripts/build-release-linux.sh`. It bundles the production web app, Node.js runtime, SQLite backend, original teal icon, and licence notices. User state stays in `~/.config/my-language-coach/` across application upgrades. See [docs/linux-installation.md](docs/linux-installation.md) for the non-technical guide. The source currently has no pronunciation or eSpeak implementation; this is not included in the package.

## macOS Apple Silicon preparation

The source for a self-contained M1-or-newer package is in preparation. It has not been built or tested on macOS and is not ready for installation. Maintainers with an Apple Silicon Mac can review [macOS packaging](docs/macos-packaging.md); end users should wait for a signed and notarised DMG.

## Mobile access

The web interface is responsive. Optional private iPhone access uses the host PC, Tailscale Serve, HTTPS, and one-time device pairing; it is not a public hosted service. The PC must remain available. See [private device access](docs/private-device-access.md). Local browser storage does not synchronise between devices by itself.

## Known limitations and roadmap

- ChatGPT sign-in is an OpenAI preview integration and depends on account eligibility, available models, service limits, and OpenAI's current terms.
- No built-in pronunciation or speech-recognition component is implemented.
- Tailscale device access has not been verified on every operating system or every phone/browser combination.
- Learning history is self-hosted; users must protect their host, browser profile, exported files, and backups.
- Planned work includes broader clean-install testing, accessibility improvements, more language directions, and optional pronunciation learning.

## Contributing

Contributions from developers, language teachers, linguists, translators, learners, and accessibility specialists are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening an issue or pull request. Use fictional examples when describing private writing or exercise content.

## Licence and disclaimer

Original project code is provided under [GNU AGPL version 3 only](LICENSE), SPDX `AGPL-3.0-only`. Third-party packages and assets retain their own licences; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Language Coach provides learning assistance, not certified translations, legal advice, or professional review. Check important translations and corrections yourself. ChatGPT and OpenAI are names and services of their respective owner; this community project is independent and is not endorsed by OpenAI.
