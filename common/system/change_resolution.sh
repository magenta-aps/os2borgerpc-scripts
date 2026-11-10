#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2023 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Andreas Poulsen, Marcus Funch

set -x

ACTIVATE=$1
WIDTH=$2
HEIGHT=$3

RESOLUTION_FILE="/etc/X11/xorg.conf.d/resolution.conf"

run_xrandr() {
  if get_os2borgerpc_config os2_product | grep --quiet kiosk; then
    USR="chrome"
  else
    USR="user"
  fi

  export DISPLAY=:0
  export XAUTHORITY=/home/$USR/.Xauthority
  if [ -f /usr/bin/xrandr ]; then
    echo "Trying to run xrandr"
    echo "If it succeeds, the valid resolutions are shown on the left in the list below:"
    if ! xrandr; then
      echo "xrandr failed to run. Maybe no monitors are connected?"
    fi
  else
    echo "xrandr wasn't found. Skipping that part."
  fi
}

if [ "$2" != "" ] && [ "$ACTIVATE" = "True" ]; then
  # Make sure the folder exists
  mkdir --parents "$(dirname $RESOLUTION_FILE)"

  # Write the .conf-file
  cat <<EOF > $RESOLUTION_FILE
Section "Screen"
  Identifier "Screen0"
  Subsection "Display"
    Modes "${WIDTH}x${HEIGHT}"
  EndSubSection
EndSection
EOF
elif [ "$ACTIVATE" = "False" ]; then
  rm --force $RESOLUTION_FILE
fi
# The script shouldn't error if xrandr fails, e.g. because no monitors are connected.
run_xrandr || exit 0
