# Privacy

Language Coach is self-hosted. There is no mandatory developer-operated cloud service and the project does not add advertising or application-level usage analytics. This does not mean that no information leaves the host: AI requests go to OpenAI, and optional private-device access uses the user's Tailscale network.

## Information processed

The application processes text entered for correction, course and proficiency settings, saved learning topics, generated exercises, answers and evaluation results. The backend also processes account identifiers and authentication/session metadata needed to separate records and authorize requests. Avoid submitting confidential company information unless you have appropriate authorization.

## ChatGPT authentication and OpenAI requests

ChatGPT sign-in runs on the host PC. The backend stores OAuth credentials in `~/.config/my-language-coach/siwc-credentials.json` (or under `COACH_DATA_DIR`) and restricts the file permissions on supported Unix systems. OAuth credentials are not sent to paired browsers.

When a user requests an AI operation, the relevant writing text, exercise-generation learning context, or submitted answer is sent by the host to OpenAI using the user's authorised ChatGPT subscription connection. The app also contacts OpenAI authentication and model/service endpoints as needed. OpenAI processes these requests under the user's account and the terms/settings applicable to that account. The application cannot control OpenAI retention or processing.

## Learning data location

On the host, account-separated learning history is stored in SQLite below `~/.config/my-language-coach/learning/` (or `COACH_DATA_DIR/learning/`). The backend keeps local JSON recovery snapshots named `backup.json` and `backup.json.previous` in each account's data directory. These records include correction metadata such as dates, word and mistake counts, learning topics, exercise prompts/answers, attempts, preferences, and vocabulary-related information. The application is designed not to retain original correspondence as correction history by default; exercise content is saved as part of learning history and may include generated or user-entered answers.

The browser uses IndexedDB for legacy local learning records and can merge records from the original browser profile into host storage through the recovery action. Browser records remain in that browser until removed by the browser or the app's account deletion action. A fresh browser profile does not automatically inherit another profile's IndexedDB.

## Device pairing and access

Private device access is an optional Tailscale Serve setup. Pairing uses a short-lived, single-use code and creates a revocable application session. A paired device can access shared learning data and request AI work through the host's connected account while authorised. The OAuth credentials remain on the host. Pairing does not itself make the app public; only use it on a trusted tailnet and with devices you control. Tailscale may process connection and account metadata according to its own service terms.

## Export, deletion, and disconnect

- **Export:** On the host, open Settings and choose **Export history**. Treat the downloaded JSON file as sensitive personal data.
- **Delete learning data:** On the host, use **Delete learning history** and confirm. This removes this account's local history and automatic backups, and the app's legacy records for that account in the current browser. It does not erase previously exported files or copies in other browser profiles.
- **Disconnect ChatGPT:** Use the sign-out/disconnect action on the Write screen. This removes local host credentials and attempts remote revocation when available. It does not delete learning history.
- **Disconnect a device:** Revoke it in Settings → Connected devices, or sign out on that device. Previously downloaded or displayed data may remain on the device.

## Protection limits and external requests

SQLite and backup files are protected with local filesystem permissions where supported, but this is not full-disk encryption. Anyone who can access the host account, browser profile, exported files, or backups may be able to read learning data. Protect devices with operating-system accounts, screen locks, disk encryption, and secure backups.

External network traffic is made for OpenAI authentication and AI services, and optionally through the user's Tailscale Serve/tailnet setup. No developer analytics endpoint is configured. Browser storage and local network access do not provide cross-device sync unless the user runs the host and pairs devices.

This document describes the current implementation, not a legal compliance certification. Review the source and your deployment before using sensitive information.
