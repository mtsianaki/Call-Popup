# Farzin Call Popup for Issabel

![Call Popup for Issabel](assets/callpopup-banner.svg)

Windows call notifications for Issabel, with a central dashboard, per-device credentials, Windows service heartbeat, and a guided Windows installer.

**Version:** `2.4.0`

## Quick start

1. Copy `CallPopup-Issabel-v2.4.zip` to `/root` on Issabel and follow [the Issabel installation guide](docs/INSTALL-ISSABEL.fa.md).
2. Sync extensions and register each computer in the **Call Popup** menu.
3. Download `CallPopup-Setup-v2.4.0.exe` from GitHub Releases. Create a device key for that computer in Issabel.
4. Run Setup as a local administrator, enter the HTTPS API URL, assigned extension, and device key, then finish the wizard.

See the [Windows installation guide](docs/INSTALL-WINDOWS.fa.md) and [GitHub publishing guide](docs/PUBLISH-GITHUB.fa.md). The full Persian project guide is [README.fa.md](README.fa.md).

## Features

- Call popups for direct extensions and Issabel queue members.
- Busy Assistant event support.
- Automatic Windows service installation and a 60-second service heartbeat.
- A separate tray application for showing notifications in the signed-in user's desktop session.
- Unique device credentials protected with Windows DPAPI.
- A guided Inno Setup installer and a GitHub Actions workflow that publishes the installer when a version tag is pushed.
- Issabel installation with prerequisite checks and a dated backup.

## Requirements

- Issabel V5 / supported RHEL-family layout described in the installation guide.
- Windows 10 or later with .NET Framework 4.8.1.
- Local Administrator rights on each Windows computer to install the service. Domain Admin membership is not required.

## Repository map

| Path | Purpose |
| --- | --- |
| `server/` | Issabel module, API, database schema, and AMI event service |
| `client/CallPopup/` | Windows tray app, service, and build script |
| `deployment/` | WinRM deployment and the guided installer source |
| `integration/` | Guarded Busy Assistant patch |
| `docs/` | Installation and GitHub publishing instructions |
| `.github/workflows/` | Installer build and Release workflow |

## Security

Never commit the central deployment key, device keys, or AMI credentials. The Issabel installer creates a random AMI secret on the PBX. Use a separate device key for each computer.
