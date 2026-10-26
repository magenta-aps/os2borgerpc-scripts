#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2026 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Marc Cromme

# Script arguments
ACTION=$1


export DEBIAN_FRONTEND=noninteractive

DESCRIPTION=$(cat <<EOF
Aktivér standard firewall regler

Scriptet har disse to muligheder, som køres uden yderlige parametre:

 - True: installerer ufw med standard konfigurationen deny (incoming), allow (outgoing), deny (routed).
   og tænder firewall med disse, eller med tidligere konfigurerede ekstra regler.

 - False: slukker firewall, men beholder eksisterende regler uforandret.

Scriptet sender de aktuelle firewall regler til admin portalen i PC'ens konfiguration i feltet
'security_firewall'.

Parametre:

  Aktivér = True | False

Konfigurationer i adminportalen:

 - security_firewall : 'Status: active', 'Status: inactive'

Mere info:

  - https://manpages.ubuntu.com/manpages/bionic/man8/ufw.8.html

EOF
)

# Needed packages
if ! which ufw; then
    apt-get --qq update
    apt-get --qq --yes install ufw
    ufw default deny incoming
    ufw default deny routed
    ufw default allow outgoing
fi

set_and_send_config_security_firewall() {
    # Force to uniform english output with C locale
    #
    # 'Status: inactive'
    # 'Status: active'

    UFW_STATUS="$(LC_ALL=C ufw status)"
    set_os2borgerpc_config security_firewall "${UFW_STATUS}"
    os2borgerpc_push_config_keys --read-only security_firewall
}

case "${ACTION}" in
    True)
        # force user input y=yes to avoid hanging script
        if echo "y" | ufw enable ; then
            set_and_send_config_security_firewall
        else
            echo "ERROR: ufw enable"
            set_and_send_config_security_firewall
            exit 1
        fi
	;;
    False)
	# force user input y=yes to avoid hanging script
        if echo "y" | ufw disable; then
            set_and_send_config_security_firewall
        else
            echo "ERROR: ufw disable"
            set_and_send_config_security_firewall
            exit 1
        fi
	;;
    *)
        echo "ERROR: unknown action: '${ACTION}'"
        echo ""
	echo "${DESCRIPTION}"
        exit 1
	;;
esac
