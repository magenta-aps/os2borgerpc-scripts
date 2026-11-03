#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2023 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Marcus Funch, Marc Cromme
#
# http://deb.anydesk.com/howto.html

INSTALL="$1"

export DEBIAN_FRONTEND=noninteractive

# See installation details in https://deb.anydesk.com/howto.html
#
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


clean_up_old_trusted_anydesk_stuff() {
    # Clean-up after old apt-key trusted keyring install
    # remove AnyDesk from various old places it has spread

    # remove trusted google keys from deprecated location
    DEPRECATED_TRUSTED_GPG=/etc/apt/trusted.gpg
    if [ -f "$DEPRECATED_TRUSTED_GPG" ]; then
        DEPRECATED_TRUSTED_FINGERPRINTS=$(gpg --no-default-keyring --keyring "$DEPRECATED_TRUSTED_GPG" --with-colons --list-keys | awk -F: '/^pub:/ {getline; print $10}' )
        ANYDESK_KEY="06B5EA2FAE208E7CDA9761DCA2FB21D5A8772835"

        if [ "$DEPRECATED_TRUSTED_FINGERPRINTS" = "$ANYDESK_KEY" ]; then
            # there is only one key in the deprecated trust file, and it's Googles own
            rm --force "$DEPRECATED_TRUSTED_GPG" "${DEPRECATED_TRUSTED_GPG}~"
        elif echo "$DEPRECATED_TRUSTED_FINGERPRINTS" | grep --quite "$ANYDESK_KEY"; then
            # there are other keys in the trust file, remove only Google's if it exists
            gpg --no-default-keyring --keyring "$DEPRECATED_TRUSTED_GPG" --batch --yes --delete-keys "$ANYDESK_KEY"
        fi
    fi

    # AnyDesk apt sources can be in old places too
    rm --force /etc/apt/sources.list.d/anydesk-stable.list

    # AnyDesk debian packages caches previous installations here, removing the files
    rm --force --recursive /etc/anydesk/
}

install_anydesk_keyring_sources_package() {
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
    apt-cache policy "$DEBIAN_PACKAGE" # show installation sources in log
}

remove_anydesk_keyring_sources_package() {
    rm --force "$ANYDESK_APT_KEYRING" "$ANYDESK_APT_SOURCES"
    apt-get -qq update
    apt-get -qq --yes remove "$DEBIAN_PACKAGE"
    apt-cache policy "$DEBIAN_PACKAGE" # show installation sources in log
}

# Update packages, if the package manager is in an inconsistent state, fix that first
apt-get -qq update
apt-get -qq --yes install --fix-broken

clean_up_old_trusted_anydesk_stuff

if [ "$INSTALL" = "True" ]; then
    install_anydesk_keyring_sources_package
else
    remove_anydesk_keyring_sources_package
fi
