# Contributing to ISS Pi Kiosk

Thanks for wanting to help! This is a small hobby project, so contributions of any size are welcome: bug reports,
documentation fixes, tests, and code.

By taking part you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).
Security problems: please follow [SECURITY.md](SECURITY.md) instead of opening an issue.

## Reporting a bug or asking for a feature

Open an [issue](https://github.com/kevinshea30-afk/ISS-Pi-Kiosk/issues/new/choose) and fill in the template. The more detail, the better
(versions, hardware, logs). **Remove personal data first**: Wi-Fi names and passwords, serial numbers, MAC addresses,
IP addresses, home location.

## Working on the code

1. Fork the repository and create a branch from `main`.
2. Make your change, keeping it focused.
3. Run the checks:

```bash
sudo apt install shellcheck
shellcheck install.sh tests/test_install.sh opt/iss-stream/*.sh
tests/test_install.sh        # installer test: stubs apt/systemctl and uses a temp directory (CI does this)
```

* Don't commit Wi-Fi details, IP addresses, host names, user names or keys.
* Changes to `install.sh` need a matching case in `tests/test_install.sh`.
* If you can, test on a real Pi and say which model and OS version you used in the pull request.

4. Open a pull request and fill in the template. Small, well-explained pull requests are the easiest to review.

CI runs the same checks on every pull request; it needs to be green before merging.

## License

Contributions are released under the project's [MIT License](LICENSE).
