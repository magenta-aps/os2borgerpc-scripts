#!/usr/bin/env bash

# SPDX-FileCopyrightText: 2026 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Andreas Poulsen

set -x

ADD="$1"
SSID="$2"
PASSWORD="$3"

# Do not remove the network that the computer is using,
# if no other network is being added
if [ "$ADD" = "False" ] && nmcli -f "GENERAL.STATE" connection show "$SSID" | grep --quiet "STATE"; then
  echo "The specified network $SSID is being used. Not removing."
  exit 1
fi

# Cleanup earlier connection attempts
nmcli connection delete "$SSID"

if [ "$ADD" = "True" ]; then
  # Add the network
  nmcli connection add \
        con-name "$SSID" \
        type wifi \
        ssid "$SSID" \
        wifi-sec.key-mgmt "wpa-psk" \
        wifi-sec.psk "$PASSWORD"

  # Connect to network
  nmcli connection up "$SSID"
fi
