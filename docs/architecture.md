# Architecture

## Components

- **Flutter Web client:** the four main screens are Write, Practice, Statistics, and Settings. In the unified/private deployment, Node serves the built web assets from a same-origin local server.
- **Node.js 22 TypeScript backend:** binds to loopback, handles the official ChatGPT sign-in flow on the host, calls the authorised ChatGPT service, serves approved web/API routes, and mediates learning-history persistence.
- **SQLite history store:** account-separated `history.sqlite` files live below the configured data directory. Local JSON snapshots support recovery. Save operations validate and merge records without replacing unrelated account data.
- **Browser IndexedDB:** supports local legacy records and migration/recovery from the original browser profile. It is not cross-device synchronisation by itself.
- **Optional Tailscale Serve:** exposes the private web listener to an authenticated tailnet over HTTPS. Application pairing creates revocable device sessions. OAuth callback and host credentials remain local to the PC.

## Request and data flow

```text
Host browser ── same-origin web/API ──> Node backend ──> OpenAI authorised service
                                          │
                                          └──> per-account SQLite + local JSON snapshots

Paired tailnet browser ── HTTPS / Tailscale Serve ──> loopback private web/API ──┘
```

Correction text and AI exercise answers are sent to OpenAI when the user requests relevant AI work. Learning records are persisted locally by the host. Private-device clients do not receive the host OAuth credential. Pairing is time-limited and revocable; Tailscale Serve is optional and must remain private.

## Trust boundaries and data

The host operating-system account is the primary storage boundary. Anyone with access to the host account or unprotected backups may read local data. Paired devices are trusted clients with access to shared learning history and the host's authorised AI functionality. Keep listeners on loopback and restrict tailnet membership. See [Privacy](../PRIVACY.md) and [Security](../SECURITY.md).
