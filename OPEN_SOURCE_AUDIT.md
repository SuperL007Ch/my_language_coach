# Open-source release readiness audit

Audit date: 2026-12-26  
Scope: read-only audit of the checkout and its available local artifacts. No application source, Git history, credentials, or learning data was changed for this audit.

## Current project status

- Checkout: `feature/ai-practice`, at `adcdbc1`, equal to `origin/feature/ai-practice`; the working tree was clean at audit completion.
- `origin/main` is at `19aad3b`. The feature branch contains 42 paths not present in the `origin/main...HEAD` name-status comparison, including the later practice, SQLite recovery, private-device, course, and writing work. These are committed on the feature branch, not uncommitted at audit time.
- The inspected feature branch had no local commits ahead of its feature remote. It is not merged into `main`.
- No generated `build/` or `functions/dist/` outputs are tracked. Both are ignored. Flutter platform scaffolding and app icons are tracked; these are normal source assets, not build outputs.
- The workspace contains an ignored `google-chrome-stable_current_amd64.deb` (145 MB). It is not in the index or commit history based on the path scan; remove it from the workspace separately if it is not needed. It was not deleted during this audit.
- The backend uses Node's built-in `node:sqlite`; `functions/package.json` has no runtime npm dependencies. Node 22 is required.

## Critical issues

1. **No project license is present.** `pubspec.yaml` says `publish_to: none`, but there is no root `LICENSE` file. AGPL-3.0 compatibility cannot be established until the project chooses and adds an appropriate license and audits all included material. Third-party dependencies carrying BSD/MIT/Apache licenses do not themselves make this application AGPL-compatible or replace the project's license decision.
2. **Private setup guide is committed.** `PRIVATE-ACCESS.md` is tracked in the feature branch. Its current contents provide generic Tailscale Serve instructions; path-based scans found no private IPv4 address, Tailscale hostname, email, or credential pattern in that file. Because its name signals private deployment notes, review whether it belongs in a public repository.
3. **README is stale and contradictory.** It describes browser-local IndexedDB and says device sync is future work, while the feature branch has a SQLite backend, recovery/backup behavior, private-device support, and distinct production startup. The README's local two-terminal instructions do not describe the current private deployment path.
4. **Open-source redistribution and branding review remains.** Confirm the ChatGPT subscription integration's current terms and eligibility for open-source self-hosted use; retain required attribution and follow OpenAI's current sign-in UI guidance.
5. **Current test/build status is not a release sign-off.** Commands passed (details below), but this audit did not exercise OAuth live, Tailscale Serve on a personal device, account revocation against a live service, or a fresh browser end-to-end migration.

## Git, files, and privacy scan

The audit scanned indexed and untracked non-ignored project files and all reachable Git blobs for common API-key/token formats, email-address patterns, and private IPv4 ranges. No likely credential/token patterns or private IP ranges were found. The email detector matched only iOS asset manifests because standard asset filenames contain `@2x`/`@3x`; these are false positives, not email addresses. A path-oriented scan also found no machine home-directory paths in application source; `127.0.0.1` values are intentional local endpoints. A test contains the reserved example hostname `pc.example.ts.net`, not a personal tailnet name.

The scan is heuristic: it cannot prove the absence of every credential format or private detail. No credential file or personal learning record was read for content. A committed `PRIVATE-ACCESS.md` is the only file requiring human sensitivity review by name. `functions/quality.mjs` and test fixtures should be kept synthetic; the scanner did not find credential-looking material in them.

The ignored Chrome `.deb` is a large local installation package, not an accidentally tracked artifact. `.gitignore` covers Flutter build output, Dart state, backend `node_modules` and `dist`, `*.deb`, and `PRIVATE-ACCESS.md` for future additions. Existing tracked `PRIVATE-ACCESS.md` remains tracked despite that ignore rule; `.gitignore` does not untrack files already in Git.

## Authentication and deployment review

The implementation uses the OpenAI Sign in with ChatGPT open-source flow: first registration uses `dynamic_agent_client`, saves the issued client ID, keeps OAuth state/nonce/PKCE verifier server-side, validates the ID token and granted scopes, persists rotating tokens with restricted file modes, and calls the Responses API using the user's authorised subscription. These match the current documented flow: [OpenAI registration and sign-in](https://developers.openai.com/siwc/token-sharing-open-source/sign-in), [overview](https://developers.openai.com/siwc/token-sharing-open-source), and [accounts and sessions](https://developers.openai.com/siwc/token-sharing-open-source/profiles-and-sessions).

Each self-hosting user runs their own local host and completes their own OAuth registration/authorization; there is no shared application API key in the project. Tokens stay on the host. The remote-device path is guarded by Tailscale identity plus application pairing/session checks and explicitly approved routes. Deployment still depends on the user securing their own tailnet and restricting who can reach the Serve endpoint. The audit did not launch Tailscale or expose a listener.

Potential compatibility review: OpenAI documents the OSS token-sharing integration as preview functionality with eligibility and model/request limitations ([preview limitations](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations)). Release docs must avoid implying that all subscription accounts/models are supported or that plan access is unlimited. No separate API-key billing fallback was found.

## Dependency and license inventory

### Direct Flutter dependencies

| Package | Source | License evidence |
|---|---|---|
| Flutter SDK | Flutter installation | Flutter framework license (BSD-style); SDK version is environment-managed |
| `material_ui` 1.14.0 | pub.dev | Local package `LICENSE` is BSD-style Flutter Authors text |
| `web` 1.1.2 | pub.dev | Local package `LICENSE` is BSD-style Dart authors text |
| `flutter_lints` 6.0.0 (dev) | pub.dev | Local package includes `LICENSE`; audit inventory identifies it as BSD-style |

The lockfile contains transitive test/runtime packages including `async`, `collection`, `matcher`, `meta`, `intl`, and `vector_math`; cached package directories contain `LICENSE` files. Generate a complete machine-readable attribution bundle from the exact resolved graph before publishing rather than relying on this abbreviated inventory.

### npm backend dependencies

| Package | Role | License |
|---|---|---|
| TypeScript 5.9.3 | dev/build | Apache-2.0 |
| `@types/node` 22.20.8 | dev types | MIT |
| `undici-types` 6.21.0 | transitive types | MIT |

No runtime npm package is declared. Node built-ins used include `node:sqlite`, HTTP, crypto, and filesystem modules. Review the Node runtime redistribution obligations if shipping a bundled executable.

**AGPL-3.0:** no compatibility conclusion is made by this audit. Decide the project's own license, check all source/assets and any copied snippets, include notices, and have counsel or a qualified reviewer evaluate the combined distribution before labeling it AGPL-3.0.

## Machine-specific paths and documentation

- Source defaults use portable `homedir()` plus `.config/my-language-coach`; the developer README uses `~/Projects/my_language_coach`, which is a reasonable shell example but should explain platform differences.
- The backend deliberately binds to `127.0.0.1`; private remote access is provided through a separate loopback listener and Tailscale Serve flow.
- README currently says learning data is browser-local and device sync does not exist. This is obsolete relative to the committed feature branch's SQLite central history and private-device implementation.
- README says the `/correction` request returns structured JSON after streaming, but the client uses `/correction/stream`; update documentation to match actual current transport and the compiled unified/private server.
- Add setup docs for Node 22, Flutter, Tailscale identity requirements, private Serve, backup location/recovery, logout/revocation, supported OSes, and troubleshooting.

## Functional verification

| Command | Result |
|---|---|
| `flutter analyze` | Passed: no issues found |
| `flutter test` | Passed: 27 tests, all passed |
| `flutter build web` | Passed; Flutter emitted its normal wasm dry-run suggestion and icon tree-shaking notice |
| `cd functions && npm test` | Passed: TypeScript build plus 43 backend tests, 0 failures |
| `cd functions && npm run build` | Passed |
| `git diff --check` | Passed |

The first parallel Flutter invocations waited on Flutter's startup lock; both later completed successfully. Backend tests emitted expected Node experimental warnings for built-in SQLite/mock timers. These checks are local and do not validate live OAuth or personal-device deployment.

## Prioritised release checklist

### P0 — Before public repository visibility

- [ ] Choose and add the project license; resolve AGPL-3.0 compatibility and attribution.
- [ ] Decide whether `PRIVATE-ACCESS.md` is suitable for public distribution; replace private operational notes with generalized setup documentation if needed.
- [ ] Review all Git history and all assets with human review for secrets, personal details, and correspondence; rotate any credential if a real secret is ever found.
- [ ] Update README and installation docs to match SQLite, current features, Node 22, ChatGPT eligibility/limits, and private-device architecture.
- [ ] Publish a complete dependency license/NOTICE inventory from lockfiles and include notices.
- [ ] Review security boundaries and threat model for the Tailscale Serve identity header, device session cookie, pairing-code attempts/expiry, local listener, logout/revocation, and backup/import/export.

### P1 — Release validation

- [ ] Test a clean clone and fresh installation on each supported OS.
- [ ] Test ChatGPT sign-in, refresh, model selection, usage-limit errors, local logout, and account switching with eligible test accounts.
- [ ] Test Tailscale Serve from a real second device, device pairing/revocation, synced history, and recovery after backend restart.
- [ ] Test migration from legacy browser IndexedDB, backup rotation/recovery, corrupt database handling, and empty history.
- [ ] Check accessibility, responsive layouts, keyboard operation, and browser support on desktop and iPhone.
- [ ] Remove or externally document local installation binaries; verify no generated outputs are tracked in the release tree.

### P2 — Maintenance

- [ ] Pin or constrain `material_ui: any` to a reviewed version and update dependencies deliberately.
- [ ] Add CI for formatting, Flutter analysis/tests/web build, TypeScript build/tests, and a privacy scan.
- [ ] Add contribution, support, security-reporting, versioning, and release-note documentation.
- [ ] Establish a policy for Node/Flutter minimum versions and migration/backup format compatibility.
