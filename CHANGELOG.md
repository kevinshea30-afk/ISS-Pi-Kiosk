# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `install.sh` (install, `--boot-to-stream`, `--dry-run`, `--user`, `--uninstall`) with an automated test.
- Community files, issue and pull request templates, and a CI workflow (ShellCheck + installer test).

## [1.1.0] - 2026-12-02

### Added
- Boot straight to the stream: login prompt on the panel disabled, quiet boot, early-start drop-in that doesn't wait
  for the network (`play.sh` waits itself and shows a waiting screen). Tested: waiting screen at about 45 s,
  video at about 67 s after power-on.

## [1.0.0] - 2026-12-02

### Added
- First release: low-resolution NASA ISS live stream on the Hosyond 3.5" 480x320 SPI panel via `mpv` DRM/KMS output,
  systemd service, stream fallback list, status screens, weekly `yt-dlp` self-update.
