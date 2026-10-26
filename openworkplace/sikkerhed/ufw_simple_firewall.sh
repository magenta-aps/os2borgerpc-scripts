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
Sikkerhed - Aktivér standard firewallregler

Scriptet tager én parameter:

 - Sæt hak: Installerer firewall med standardkonfigurationen, som blokerer indgående, tillader udgående og blokerer "forwarding".
   og aktiverer firewall med disse, eller med tidligere, konfigurerede ekstra-regler.

 - Lad stå tom: Deaktiverer firewallen, men beholder eksisterende regler uforandret, hvis firewallen aktiveres igen.

Scriptet sender de aktuelle firewallregler til adminportalen som kan ses under PCens konfiguration i feltet
'security_firewall'.


Konfigurationer på adminportalen:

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
