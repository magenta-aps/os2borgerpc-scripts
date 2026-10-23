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
Aktiver simpele firewall regler med UFW Uncomplicated Firewall

UFW er et kommando til administration af netfilter firewallregler på en Linux computer.

Den simplest mulige brug af dette script er disse to muligheder, som køres uden yderlige parametre:

 - True: installerer ufw med standard konfigurationen deny (incoming), allow (outgoing), deny (routed).
   og tænder firewall med disse, eller med tidligere konfigurerede ekstra regler.

 - False: slukker firewall, men beholder eksisterende regler uforandret.

Scriptet kan både bruges til simple og komplekse firewall-konfigurationer, detaljerne kan findes i
UFW manualsider.

Scriptet afslutter med at kalde 'ufw status verbose' for at man kan se de aktuelle firewall regler, disse bliver
sendt til admin portalen i PC'ens konfiguration i feltet 'security_ufw'.

Parametre:

  ACTION = True | False

Konfigurationer i adminportalen:

 - security_ufw : 'Status: enabled', 'Status: disabled'

Mere info:

  - https://manpages.ubuntu.com/manpages/bionic/man8/ufw.8.html

EOF
)

# Needed packages
if ! which ufw; then
    apt-get update > /dev/null
    apt-get --qq --yes install ufw
    ufw default deny incoming
    ufw default deny routed
    ufw default allow outgoing
fi

set_and_send_config_security_ufw() {
    UFW_STATUS="$(ufw status verbose)"
    set_os2borgerpc_config security_ufw "${UFW_STATUS}"
    os2borgerpc_push_config_keys --read-only security_ufw
}

case "${ACTION}" in
    True)
        # force user input y=yes to avoid hanging script
        if echo "y" | ufw enable ; then
            set_and_send_config_security_ufw
        else
            echo "ERROR: ufw enable"
            set_and_send_config_security_ufw
            exit 1
        fi
	;;
    False)
	# force user input y=yes to avoid hanging script
        if echo "y" | ufw disable; then
            set_and_send_config_security_ufw
        else
            echo "ERROR: ufw disable"
            set_and_send_config_security_ufw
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
