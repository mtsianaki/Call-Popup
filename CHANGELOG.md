# Changelog

## 2.4.0

- Added a guided Windows Setup installer that creates and starts the Windows service.
- Added per-computer setup fields for the Issabel HTTPS API, extension and device key.
- Protects the device key with machine-scope Windows DPAPI and validates API, certificate, key and source IP before creating the service.
- Added a read-only Issabel device validation endpoint used by Setup before it stops an existing service.
- Preserves valid settings from an existing centrally managed installation when the installer key field is left empty.
- Stops the previous service and tray process before upgrading, then migrates the service to the stable installation folder.
- Added a GitHub Actions workflow that builds and attaches the installer to a versioned Release.
- Added complete Persian Issabel, Windows and GitHub publishing guides.
- Updated the Windows client version to 2.4.0.
