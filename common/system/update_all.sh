#!/usr/bin/env bash

# SPDX-FileCopyrightText: 2019 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Alexander Faithful, Marcus Funch, Andreas Poulsen
#
# SYNOPSIS
#    update_all.sh
#
# DESCRIPTION
#    This script updates all apt repositories and then applies all available
#    upgrades, picking default values for all debconf questions. It takes no
#    parameters.
#    Snap packages are already updated automatically by default in Ubuntu.
#
# IMPLEMENTATION
#    copyright       Copyright 2022, Magenta ApS
#    license         GNU General Public License

set -ex

# Update dpkg settings if necessary
# INFO: If changes are added to the images, consider adding them to update-all.sh, or vice versa.

# NOTE: Ensure the timeout it always updated.
# The file may not exist at this point, so suppress the error
sed --in-place "/Dpkg::Lock {.*Timeout ".*"/d" /etc/apt/apt.conf.d/local || true
echo 'Dpkg::Lock { Timeout "900"; };' >> /etc/apt/apt.conf.d/local

add_apt_config_if_missing() {
  CHECK=$1
  VALUE=$2

  if ! grep --quiet "$CHECK" /etc/apt/apt.conf.d/local; then
		cat <<- EOF >> /etc/apt/apt.conf.d/local
		$VALUE
		EOF
	fi
}

add_apt_config_if_missing "Dpkg::Options" 'Dpkg::Options {
    "--force-confdef";
    "--force-confold";
};'
add_apt_config_if_missing "ConfigurePending" 'Dpkg { ConfigurePending "true"; };'
add_apt_config_if_missing "Fix-Broken" 'APT { Get { Fix-Broken "true"; }; };'

# Stop Debconf from doing anything
export DEBIAN_FRONTEND=noninteractive

# In rare cases, apt-get update can fail because the package lists are incorrectly configured
# This problem can sometimes be fixed by running apt-get clean before apt-get update
# If the command fails, we continue anyway, in case the later error handling fixes the problem
apt-get -qq --yes clean || true

# Update apt packages
apt-get -qq update # Resync the local package index from its remote counterpart
# Configure any packages which have been unpacked but not configured, as otherwise --fix-broken might fail
# However, package configuration can also fail due to dependency issues that would be fixed by --fix-broken
# so if the command fails, try to run --fix-broken
dpkg --configure -a || apt-get -qq --yes install --fix-broken
# Attempt to fix broken or interrupted installations
# If this fails, try to configure any packages which have been unpacked but not configured
apt-get -qq --yes install --fix-broken || dpkg --configure -a
apt-get -qq --yes dist-upgrade # Upgrade all packages, and if needed remove packages preventing an upgrade
apt-get -qq --yes autoremove # Remove packages only installed as dependencies which are no longer dependencies
apt-get -qq --yes clean # Remove local repository of retrieved package files

# Update config for last full update
# The output from "date --iso-8601='minutes'" has the format 2024-12-03T15:45+01:00
UPDATE_TIME="$(date --iso-8601='minutes' | tr 'T' ' ' | cut --delimiter '+' --fields 1)"
set_os2borgerpc_config _last_full_update_time "$UPDATE_TIME"
os2borgerpc_push_config_keys _last_full_update_time
