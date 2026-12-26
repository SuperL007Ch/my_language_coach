# Third-party notices

This inventory reflects the versions resolved in `pubspec.lock` and `functions/package-lock.json` at this checkout. Dependency graphs change when lockfiles change; re-check licence files before each release. The package source archives and installed package directories contain their full licence texts. This project does not relicense third-party material. This inventory is not a legal clearance opinion.

## Direct Flutter and Dart packages

| Package | Locked version | Licence | Source / notices |
|---|---:|---|---|
| Flutter SDK | Environment-managed; not pinned in pubspec.lock | BSD 3-Clause-style Flutter licence | [Flutter](https://github.com/flutter/flutter); see the SDK `LICENSE` and included notices for the exact SDK version used. |
| `material_ui` | 1.14.0 | BSD 3-Clause | [pub.dev package](https://pub.dev/packages/material_ui); package `LICENSE` retains Flutter Authors copyright and required redistribution terms. |
| `web` | 1.1.2 | BSD 3-Clause | [pub.dev package](https://pub.dev/packages/web); package `LICENSE` retains Dart project authors' copyright and terms. |
| `flutter_lints` (development) | 6.0.0 | BSD 3-Clause | [pub.dev package](https://pub.dev/packages/flutter_lints); retain its package `LICENSE`. |

The lockfile also resolves Dart/Flutter packages including `async`, `characters`, `clock`, `collection`, `fake_async`, `flutter`, `flutter_test`, `matcher`, `material_color_utilities`, `meta`, `path`, `sky_engine`, `source_span`, `stack_trace`, `stream_channel`, `string_scanner`, `term_glyph`, `test_api`, `vector_math`, and related SDK packages. Their exact versions and package metadata are in `pubspec.lock`; preserve each resolved package's own licence and copyright notice when redistributing dependency contents.

## Backend development dependencies

| Package | Locked version | Licence | Source / notices |
|---|---:|---|---|
| TypeScript | 5.9.3 | Apache-2.0 | [typescript](https://github.com/microsoft/TypeScript); retain its Apache licence and any NOTICE file when redistributing package contents. |
| `@types/node` | 22.20.8 | MIT | [DefinitelyTyped](https://github.com/DefinitelyTyped/DefinitelyTyped); retain package licence. |
| `undici-types` | 6.21.0 | MIT | [undici](https://github.com/nodejs/undici); retain package licence. |

There are no runtime npm dependencies declared by `functions/package.json`; the backend uses Node.js built-ins, including `node:sqlite`. Node.js itself has separate licensing and bundled third-party notices; consult the exact Node.js distribution used. Do not bundle Node without retaining its applicable notices.

The planned Linux package bundles official Node.js 22.22.1 and the AppImage type-2 runtime. Node's upstream `LICENSE` is included in the package. The type-2 runtime and its statically linked components require separate notice review; see [bundled runtime notices](packaging/linux/third-party-runtime-notices.md). This packaging inventory does not claim complete legal clearance.

## Assets and optional components

The app uses Flutter Material icons and platform launcher/launch assets. No separately downloaded font or pronunciation package is declared in the current Flutter configuration, and there is no built-in pronunciation component. Review the origin and licence of any future replacement app icons, fonts, screenshots, or sound assets before adding them. Platform project scaffolding may contain notices from the relevant Android, Apple, or Flutter toolchains.

## Review limitations

The dependency list above is an inventory, not a complete redistribution bundle. A release must generate and review a complete licence report for the exact Flutter SDK, all transitive locked packages, platform assets, Node.js runtime (if packaged), and generated web output. Compatibility and attribution for every bundled asset remain to be confirmed by release review.
