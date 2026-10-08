#!/usr/bin/env bash

# SPDX-FileCopyrightText: 2026 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Andreas Poulsen

if ! get_os2borgerpc_config os2_product | grep --quiet openworkplace; then
  echo "This script should only be run on openworkplace. Exiting."
  exit 1
fi

ACTIVATE="$1"

if [ "$ACTIVATE" = "True" ]; then
  # Add the regular user if it does not already exist
  if id user > /dev/null 2>&1; then
    echo "The regular user already exists. Exiting without doing anything."
    exit 0
  fi
  useradd user --create-home --password 12345 --shell /bin/bash --user-group --groups nopasswdlogin --comment Medarbejder
else
  # Remove the regular user if it exists
  if ! id user > /dev/null 2>&1; then
    echo "The regular user has already been deleted. Exiting without doing anything."
    exit 0
  fi
  # Kill all user processes (which also logs them out) before deleting the user
  pkill -KILL -u user
  # deluser can technically delete the home folder itself, but this sometimes fails
  # so we do it explicitly. We also remove the initial-user-setup-done file so that
  # initial-user-setup will run if they add the user again later.
  rm --force --recursive /home/user/ /etc/os2borgerpc/initial-user-setup-done/user
  deluser user
fi
