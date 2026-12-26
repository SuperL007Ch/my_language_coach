# Install Language Coach on Linux

This guide is for the planned Linux x86_64 distribution. It does not require developer tools. No GitHub release has been published yet; download links will be available from the repository's Releases page after release approval.

The build and simulated package tests ran on Ubuntu 26.04.1 LTS, x86_64. Other Linux distributions and a clean desktop installation have not yet been independently verified.

## Choose a package

- **AppImage** is the primary one-file download. Some Linux systems need FUSE support to run AppImages.
- **Portable archive** is the alternative when AppImage mounting is unavailable. Extract the `.tar.gz` archive to a folder you can write to and launch `LanguageCoach` inside it.

Download the package and `SHA256SUMS` from the same release. If you have a checksum utility, verify the file against the manifest before opening it.

## First launch

1. Save the downloaded AppImage in a folder you control, such as Downloads or Applications.
2. If it does not open when double-clicked, open **Properties** for the file and enable **Allow executing file as program** (wording varies by Linux desktop). Then double-click it again.
3. For the portable archive, extract it using the file manager, open the extracted folder, and double-click **LanguageCoach**. If your desktop does not offer a launch action for executable files, use its file permissions dialog to allow execution.
4. Language Coach starts on this computer and opens `http://127.0.0.1:5173` in your default browser. It listens on loopback only. The package does not add a desktop shortcut or change your desktop settings.
5. On the host computer, choose **Continue with ChatGPT** and complete the official sign-in. Each installation uses its own local user authorization. The software is free; AI use depends on your eligible ChatGPT plan, allowances, settings, and applicable credits.
6. Choose **Practice** and start a session, or use **Write** to submit text for correction.

The host must be online when contacting ChatGPT. Local history and the interface remain on your computer. Do not send confidential work content unless you have permission to do so.

## Close and restart

To close the local application, open **Settings → About → Quit Language Coach** and confirm. The browser shows a confirmation page; you can close the tab. Closing the tab alone does not stop the local service. Launching the application again reuses an already-running Language Coach instance and opens its page.

If an unrelated program is using port 1455 or 5173, Language Coach reports a conflict and leaves that program running. Close the other app or choose another time to launch Language Coach.

## Upgrade and keep your learning history

Download the newer package, close the current app, and replace or move the application file (or extract the new archive to a new folder). Start the new copy. Existing OAuth credentials, SQLite learning history, and local backups stay in your user configuration directory at `~/.config/my-language-coach/`; they are not stored inside the download. Do not remove that folder when replacing the application.

Before a major upgrade, use **Settings → Export history** to keep a private JSON backup. To restore or merge it, use **Import backup** in Settings. Keep exports private.

## Uninstall and personal data

To uninstall, close Language Coach and delete the downloaded AppImage or extracted portable folder. This leaves personal credentials, databases, and backups in `~/.config/my-language-coach/`.

To delete learning history through the app, use **Settings → Delete learning history** and confirm. To disconnect ChatGPT, use the sign-out action on Write. For complete local removal after closing the application, use your file manager's **Show hidden files** option, open `.config` in your home folder, and remove `my-language-coach` only after verifying that you no longer need its credentials, databases, or backups. This removal cannot be undone. Export data first if you may want it later.

## AppImage FUSE problem

If your desktop says FUSE is missing or the AppImage cannot mount, do not install system packages just for this app. Use the portable `.tar.gz` package instead. It contains the same frontend, backend, and runtime, and does not use AppImage mounting.

## Optional private phone access

Local desktop use does not need Tailscale. For private access from your own phone, first install and configure Tailscale yourself, then follow [private device access](private-device-access.md). Never enable Tailscale Funnel or public port forwarding for this app.
