# Open-source preparation — Phase 2 report

Completed in the `feature/ai-practice` working tree on 2026-12-26. No commit, push, merge, tag, or release was made. Existing learning data and credentials were not opened, deleted, or changed.

## Files created

- `LICENSE` — complete GNU Affero General Public License version 3 text, SPDX `AGPL-3.0-only`.
- `NOTICE` — requested original-project copyright and SPDX notice.
- `PRIVACY.md`, `SECURITY.md`, `CONTRIBUTING.md`, `THIRD_PARTY_NOTICES.md`, and `CHANGELOG.md`.
- `docs/installation.md`, `docs/troubleshooting.md`, `docs/architecture.md`, and `docs/private-device-access.md` (renamed from `PRIVATE-ACCESS.md`).
- This report.

## Files changed

- `README.md` — replaced the stale overview with verified features, setup, privacy, ChatGPT eligibility, limitations, and contribution/licence links.
- `.gitignore` — added secrets, local config, SQLite, backups/exports, build output, package, archive, and personal IDE exclusions; lockfiles remain tracked.
- `functions/package.json` — added the supported SPDX licence metadata.
- `pubspec.yaml` — replaced template description and added an SPDX comment. Pubspec has no supported licence metadata field, so the comment is not a package field.
- `lib/app.dart` — added Settings → About with project identity and accessible repository, source, licence, privacy, contribution, and issue links.
- `web/index.html` — replaced template browser title and description with the project identity.
- `PRIVATE-ACCESS.md` — removed as part of the move to `docs/private-device-access.md`; the generic guide now uses explicit placeholders and keeps private Tailscale access optional.

## Licence and documentation

The root `LICENSE` was fetched from `https://www.gnu.org/licenses/agpl-3.0.txt` and compared byte-for-byte with that file. It contains the unmodified AGPL-3.0-only text. Original project attribution is in `NOTICE`. Third-party notices identify lockfile versions, licence families, official project sources, and unresolved distribution review. No third-party licence was replaced.

Documentation now explains that the application is free and self-hosted, while AI access depends on the user's own eligible ChatGPT account, plan allowances, settings, and applicable credits. It states that this is an independent project with no OpenAI affiliation or endorsement. Claims are limited to implemented behaviour; pronunciation is explicitly identified as not implemented. Supported translation directions and A1–C2 levels were checked against the source.

Local Markdown links were checked: 10 documentation files scanned, no broken local links. The new docs scan found no personal hostnames, usernames, email addresses, or private network addresses. The requested public copyright holder and repository identifier are present by design. The existing audit found no likely credential/token matches in its heuristic scan; this is not a guarantee against every secret format. A tracked private-access guide was renamed and generalised.

## Privacy and security findings

- OAuth remains host-local; the docs state credentials are stored in the host configuration directory and are not sent to paired browsers.
- Learning history remains account-separated in local SQLite with local JSON snapshots. The docs describe browser IndexedDB recovery and its per-browser-profile boundary.
- Text submitted for correction, learning context used for AI exercise generation, and submitted answers for AI evaluation are sent to OpenAI. This is disclosed; confidential company text should not be submitted without authorization.
- Tailscale Serve and device pairing are documented as optional, private-network-only features. The docs warn against Funnel, public port forwarding, and sharing pairing codes.
- Local file permissions do not claim disk encryption; host, browser, backup, and export protection limitations are stated.
- Remaining privacy/security release work includes a manual source/history review, clean-host deployment review, and private vulnerability reporting configuration if GitHub private reporting is not enabled.

## Verification results

| Command | Result |
|---|---|
| `flutter analyze` | Passed — no issues found. |
| `flutter test` | Passed — 27 tests. |
| `flutter build web` | Passed — build completed in 76.2 seconds. Flutter printed its wasm dry-run suggestion and Material icon tree-shaking notice. |
| `cd functions && npm test` | Passed — TypeScript build and 43 backend tests, zero failures. Node printed expected experimental warnings for built-in SQLite/mock timers. |
| `cd functions && npm run build` | Exit code 0. The execution wrapper printed `Failed to create stream fd: Operation not permitted` three times before TypeScript ran; the build completed successfully. |
| `git diff --check` | Passed — no whitespace errors. |

`dart format lib/app.dart` was attempted but could not run because the Dart launcher is a Snap application and reported that the current user cannot run Snap applications / cannot track the application process. Flutter analysis and compilation still passed.

## Remaining release blockers

1. The audit's dependency inventory is abbreviated. Generate and review complete notices for the exact Flutter SDK, every transitive package, all redistributed platform/web assets, and Node.js if it is bundled. `THIRD_PARTY_NOTICES.md` expressly does not claim complete legal clearance.
2. Obtain qualified review of AGPL-3.0 compatibility for all original code, bundled assets, and the ChatGPT subscription integration's current terms and eligibility. No legal conclusion is made here.
3. Perform clean-clone and fresh-host testing, especially real OAuth, eligible account/model behaviour, backup recovery, browser migration, and Tailscale pairing/revocation on physical devices.
4. Confirm the repository's GitHub private vulnerability reporting channel before public release; if disabled, configure one.
5. Verify the About links against the final public default branch and the exact source archive/commit used for any future release.
6. Only Linux was tested in this environment. Windows and macOS support remains unverified.

## Recommended next steps

Review the diff and third-party assets, regenerate the dependency attribution inventory at release time, enable private vulnerability reporting, then perform clean-install and physical-device acceptance checks. Publish or tag only after those checks and the separate release decision.
