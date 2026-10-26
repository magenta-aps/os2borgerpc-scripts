#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2026 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Marc Cromme, Andreas Poulsen

set -e

apt-get -qq update
apt-get -qq --yes install --only-upgrade ca-certificates python3-certifi
apt-get -qq --yes autoremove

if which pipx; then
  SHARED="$(pipx environment --value PIPX_SHARED_LIBS)"

  # update pipx own pip to version 26.2.2
  "$SHARED/bin/python" -m pip --version
  "$SHARED/bin/python" -m pip install "pip @ https://files.pythonhosted.org/packages/3f/06/3e4420302363fbb71be3c7f35ce042f54bfca330e3e66b3a2e3c4cca579f/pip-26.2.2-py3-none-any.whl#sha256=fd7f4dfa8190e014013b9f08f3e973f4e4c26ffd179a204895533a7254813a70"
  "$SHARED/bin/python" -m pip --version

  # thereafter update all pipx apps having 'certifi' package
  for app in $(pipx list --short | awk '{print $1}'); do
    if pipx runpip "$app" show certifi 2>/dev/null | grep --quiet Version; then
      pipx runpip "$app" install --upgrade certifi
      echo "UPGRADED '$app' subpackage 'certifi' to $(pipx runpip "$app" show certifi 2>/dev/null | grep Version)"
    fi
  done
fi
if which pip; then
  apt-get -qq --yes install --only-upgrade python3-pip
fi
