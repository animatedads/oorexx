#!/bin/sh
# Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project. All rights reserved.
# Made available under the terms of the Common Public License v1.0
# (CPLv1.0.txt; https://www.oorexx.org/license.html).
# Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22.
#
# Run a command with its own accessibility bus (AT-SPI), inside a D-Bus session that dbus-run-session made:
#   xvfb-run -a dbus-run-session -- sh atspi_session.sh OUT ERR COMMAND ...
# COMMAND's output goes to the files OUT and ERR; the buses' own messages do not.  The suite runs the tests that drive other programs' windows (tests/qtatspi, a NAME.bus file) this way, so
# they never touch the desktop's own buses.
out=$1; err=$2; shift 2
for l in /usr/libexec/at-spi-bus-launcher /usr/lib/at-spi2-core/at-spi-bus-launcher /usr/lib/at-spi2/at-spi-bus-launcher /usr/lib/x86_64-linux-gnu/at-spi-bus-launcher; do
  [ -x "$l" ] && launcher=$l && break
done
[ -n "$launcher" ] || { echo "atspi_session: at-spi-bus-launcher not found (install at-spi2-core)" >&2; exit 77; }
"$launcher" --launch-immediately > /dev/null 2>&1 &
pid=$!
i=0
while [ $i -lt 50 ]; do                                 # up to 5 s for org.a11y.Bus to answer
  dbus-send --session --print-reply --dest=org.a11y.Bus /org/a11y/bus org.a11y.Bus.GetAddress > /dev/null 2>&1 && break
  sleep 0.1; i=$((i+1))
done
"$@" > "$out" 2> "$err"
rc=$?
kill $pid 2>/dev/null
exit $rc
