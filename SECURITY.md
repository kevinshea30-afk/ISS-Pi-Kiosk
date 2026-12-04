# Security Policy

## Reporting a vulnerability

**Please do not open a public issue for security problems.**

Report them privately with GitHub's private vulnerability reporting:

1. Go to the [**Security** tab](https://github.com/kevinshea30-afk/ISS-Pi-Kiosk/security) of this repository.
2. Click **Report a vulnerability**, or use this direct link: <https://github.com/kevinshea30-afk/ISS-Pi-Kiosk/security/advisories/new>.
3. Describe what you found, how to reproduce it, and what you think the impact is. Please leave out real personal
   data (Wi-Fi passwords, serial numbers, addresses).

This is a small personal project maintained in spare time. You can expect an acknowledgement within about a week and a
fix or a clear answer as soon as reasonably possible. Reporters are credited in the release notes unless they prefer not to be.

## Scope

* `install.sh` (runs as root): anything that could make it modify files outside its documented paths, or run downloaded content unexpectedly.
* The systemd units and the player scripts under `opt/iss-stream/`.

## Supported versions

Only the latest release (and the `main` branch) receives fixes.
