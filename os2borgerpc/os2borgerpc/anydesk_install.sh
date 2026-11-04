#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2023 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Marcus Funch, Marc Cromme
#
# See installation details in http://deb.anydesk.com/howto.html

INSTALL="$1"

export DEBIAN_FRONTEND=noninteractive

# services:
# anydesk.service
# 
# processes:
# root /usr/bin/anydesk --service
# user /usr/bin/anydesk --tray

DEBIAN_PACKAGE="anydesk"
ANYDESK_APT_KEY_FILE="DEB-GPG-KEY"
ANYDESK_APT_KEY_URL="https://keys.anydesk.com/repos/$ANYDESK_APT_KEY_FILE"
ANYDESK_APT_KEYRING="/etc/apt/keyrings/keys.anydesk.com.asc"
ANYDESK_APT_SOURCES="/etc/apt/sources.list.d/anydesk.sources"


# Clean-up after old apt-key trusted keyring install
# remove trusted AnyDesk's keys from deprecated location
# AnyDesk apt source lists can be in old places too
rm --force /etc/apt/trusted.gpg /etc/apt/sources.list.d/anydesk-stable.list
# AnyDesk debian packages caches previous installations in /etc
rm --force --recursive /etc/anydesk/

# Update packages, if the package manager is in an inconsistent state, fix that first
apt-get -qq update
apt-get -qq --yes install --fix-broken


if [ "$INSTALL" = "True" ]; then
    install -d -m 0755 /etc/apt/keyrings
    wget --quiet "$ANYDESK_APT_KEY_URL" && mv "$ANYDESK_APT_KEY_FILE" "$ANYDESK_APT_KEYRING"
    chmod 0644 "$ANYDESK_APT_KEYRING"

    cat << 'EOF' > "$ANYDESK_APT_SOURCES"
Types: deb
URIs: https://deb.anydesk.com
Suites: all
Components: main
Signed-By: /etc/apt/keyrings/keys.anydesk.com.asc
EOF
    
    apt-get -qq update
    apt-get -qq --yes install "$DEBIAN_PACKAGE"
else
    rm --force "$ANYDESK_APT_KEYRING" "$ANYDESK_APT_SOURCES"
    apt-get -qq update
    apt-get -qq --yes remove "$DEBIAN_PACKAGE"
fi
