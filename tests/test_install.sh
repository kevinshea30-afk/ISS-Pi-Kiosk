#!/bin/bash
# Automated test of install.sh in a scratch directory: apt, systemctl and curl are replaced by stubs that only log,
# and every destination path is redirected into a temp folder. Runs as a normal user: the script's root check is
# satisfied by a stub `id`.
set -euo pipefail
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/units" "$T/boot" "$T/yt"
for c in apt-get systemctl curl; do printf '#!/bin/sh\necho "%s $*" >> "%s/calls.log"\n' "$c" "$T" > "$T/bin/$c"; done
# curl stub must create the output file like the real one would
cat > "$T/bin/curl" <<STUB
#!/bin/sh
echo "curl \$*" >> "$T/calls.log"
while [ \$# -gt 0 ]; do [ "\$1" = -o ] && { printf '#!/bin/sh\n' > "\$2"; }; shift; done
STUB
# fake id so the "must be root" check passes
# shellcheck disable=SC2016
printf '#!/bin/sh\n[ "$1" = "-u" ] && echo 0 && exit 0\nexec /usr/bin/id "$@"\n' > "$T/bin/id"
chmod +x "$T"/bin/*
echo "console=serial0,115200 console=tty1 root=PARTUUID=abcd-02 rootfstype=ext4 rootwait" > "$T/boot/cmdline.txt"
USERNAME=$(/usr/bin/id -un)
export PATH="$T/bin:$PATH" DEST="$T/opt" UNIT_DIR="$T/units" CMDLINE="$T/boot/cmdline.txt" YTDLP_BIN="$T/yt/yt-dlp"

fail=0; check() { if eval "$1"; then echo "PASS: $1"; else echo "FAIL: $1"; fail=1; fi; }

./install.sh --user "$USERNAME" --boot-to-stream >/dev/null
check "[ -x $T/opt/play.sh ] && [ -f $T/opt/assets/waiting.png ] && [ -f $T/opt/config ]"
check "grep -q '^User=$USERNAME\$' $T/units/iss-stream.service"
check "! grep -q '@USER@\\|@HOME@' $T/units/iss-stream.service"
check "grep -q '^Environment=HOME=' $T/units/iss-stream.service"
check "[ -f $T/units/iss-stream.service.d/early-start.conf ] && [ -f $T/units/yt-dlp-update.timer ]"
check "grep -q 'quiet loglevel=3 logo.nologo' $T/boot/cmdline.txt && ! grep -q 'console=tty1' $T/boot/cmdline.txt"
check "grep -q 'console=serial0,115200' $T/boot/cmdline.txt && grep -q 'rootwait' $T/boot/cmdline.txt"
check "grep -q 'console=tty1' $T/boot/cmdline.txt.bak-pre-kiosk"
check "grep -q 'systemctl disable getty@tty1' $T/calls.log && grep -q 'systemctl enable iss-stream' $T/calls.log"
check "[ -f $T/yt/yt-dlp ]"
# re-running keeps user edits and does not re-edit cmdline or overwrite the backup
echo "https://example.invalid/edited" > "$T/opt/streams.txt"
cp "$T/boot/cmdline.txt" "$T/cmdline.before"
./install.sh --user "$USERNAME" --boot-to-stream --no-start >/dev/null
check "grep -q edited $T/opt/streams.txt"
check "cmp -s $T/boot/cmdline.txt $T/cmdline.before"
check "grep -q 'console=tty1' $T/boot/cmdline.txt.bak-pre-kiosk"
# uninstall restores the original command line and removes the files
./install.sh --uninstall >/dev/null
check "grep -q 'console=tty1' $T/boot/cmdline.txt && ! grep -q logo.nologo $T/boot/cmdline.txt"
check "[ ! -e $T/opt ] && [ ! -e $T/units/iss-stream.service ]"
# bad input is refused
check "! ./install.sh --user no_such_user_xyz >/dev/null 2>&1"
check "! ./install.sh --bogus >/dev/null 2>&1"
if [ "$fail" = 0 ]; then echo "ALL PASSED"; else echo "SOME FAILED"; exit 1; fi
