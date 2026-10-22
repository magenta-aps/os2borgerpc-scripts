#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2023 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Marcus Funch
#
# This script:
# 1. Installs Microsoft Edge
# 2. Adds assorted policies listed below
# 3. Adds a launch option that prevents it
#    from checking for updates and showing it's out of date to whoever

set -ex

if get_os2borgerpc_config os2_product | grep --quiet kiosk; then
  echo "Dette script er ikke designet til at blive anvendt på en kiosk-maskine."
  exit 1
fi

# Separates the programmatic value from the text description
get_value_from_option() {
  echo "$1" | cut --delimiter ":" --fields 1
}

INSTALL="$1"
POLICY_LOCKDOWN_LEVEL=$(get_value_from_option "${2:-2}")

export DEBIAN_FRONTEND=noninteractive
POLICY="/etc/opt/edge/policies/managed/os2borgerpc-defaults.json"
HOMEPAGE_POLICY="/etc/opt/edge/policies/managed/os2borgerpc-homepage.json"
SKELETON=".skjult"
BROWSER_HOME="/home/$SKELETON/.config/microsoft-edge"

setup_policies() {
  # DEVELOPER NOTES:
  #
  # > POLICIES:
  #
  # The policies we set and why
  #
  # Lockdown:
  # AutofillAddressEnabled: Disable Autofill of addresses
  # AutofillCreditCardEnabled: Disable Autofill of payment methods
  # BrowserAddProfileEnabled: Make it impossible to add a new Profile.                          # Note: Different name in Edge compared to Chrome/Chromium!
  # BrowserSignin: Disable sync/login with own account
  # DeveloperToolsAvailability: Disables access to developer tools, where someone could make changes to a website
  # EditFavoritesEnabled: Disable editing favourites, especially to prevent a nagging message about it
  # EnableMediaRouter: Disable Chrome Cast support
  # ExtensionInstallBlocklist: With the argument * it blocks installing any extension
  # ForceEphemeralProfiles: Clear Profiles on browser close automatically, for privacy reasons
  # PaymentMethodQueryEnabled: Prevent websites from checking if the user has saved payment methods
  #
  # Various:
  # AutoUpdateCheckPeriodMinutes: Don't check for updates and prompt various users about it.    # Note: Not in Chrome/Chromium
  # BrowserGuestModeEnabled: Allow people to start a guest session, if they want, so history isn't even temporarily recorded. Not crucial.
  # BrowsingDataLifetime: Continuously remove all browsing data after 1 hour (the minimum possible),
  #   except "cookies_and_other_site_data" and "password_signin",
  #   because the visitor might be at the computer and still signed in to something.
  # DefaultBrowserSettingEnabled: Don't check if it's default browser. Irrelevant for visitors, and maybe you want Firefox as default.
  # HideFirstRunExperience: Otherwise this will be shown after every login                      # Note: Not in Chrome/Chromium
  # MetricsReportingEnabled: Disable some of Googles metrics, for privacy reasons
  # PasswordManagerEnabled: Don't try to save passwords on a public machine used by many people

  # Additional info on the many policies that can be set:
  # https://learn.microsoft.com/en-us/deployedge/microsoft-edge-policies
  #
  # Blocked URLs
  # edge://accessibility: It seems to have what's essentially a builtin keylogger?!
  # edge://extensions: Extension settings can be changed here, and extensions enabled/disabled
  # edge://flags: Experimental features can be enabled/disabled here.

  # Create the new policies

  mkdir --parents "$(dirname "$POLICY")"

  if [ "$POLICY_LOCKDOWN_LEVEL" = "1" ]; then
    cat > "$POLICY" << END
{
    "MetricsReportingEnabled": false,
    "AutoUpdateCheckPeriodMinutes": 0
}
END
  else
    cat > "$POLICY" << END
{
    "AutofillAddressEnabled": false,
    "AutofillCreditCardEnabled": false,
    "AutoUpdateCheckPeriodMinutes": 0,
    "BrowserAddProfileEnabled": false,
    "BrowserGuestModeEnabled": true,
    "BrowserSignin": 0,
    "BrowsingDataLifetime": [
      {
        "data_types": [
          "autofill",
          "browsing_history",
          "cached_images_and_files",
          "download_history",
          "hosted_app_data",
          "site_settings"
        ],
        "time_to_live_in_hours": 1
      }
    ],
    "DefaultBrowserSettingEnabled": false,
    "DeveloperToolsAvailability": 2,
    "EditFavoritesEnabled": false,
    "EnableMediaRouter": false,
    "ExtensionInstallBlocklist": [
      "*"
    ],
    "ForceEphemeralProfiles": true,
    "HideFirstRunExperience": true,
    "ImportFavorites": false,
    "MetricsReportingEnabled": false,
    "PasswordManagerEnabled": false,
    "PaymentMethodQueryEnabled": false,
    "URLBlocklist": [
      "edge://accessibility",
      "edge://extensions",
      "edge://flags"
    ]
}
END
  fi
  # This entire policy file is overwritten if you later run the script to change the homepage
  # We set it here too so all machines have a startpage set, to prevent someone from manually setting the homepage to
  # some malicious site
  cat << EOF > $HOMEPAGE_POLICY
{
    "HomepageLocation": "https://borger.dk",
    "RestoreOnStartup": 4,
    "ShowHomeButton": true,
    "HomepageIsNewTabPage": false,
    "RestoreOnStartupURLs": [
        "https://borger.dk"
    ]
}
EOF
}

PACKAGE="microsoft-edge-stable"

if [ "$INSTALL" = "True" ]; then

  # Fetch the keyring, put it in the right place with the right permissions and make the source point to that key
  wget --output-document - https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor --yes -o /etc/apt/trusted.gpg.d/microsoft-edge.gpg # Should have root:root 644 permissions
  echo 'deb [arch=amd64 signed-by=/etc/apt/trusted.gpg.d/microsoft-edge.gpg] https://packages.microsoft.com/repos/edge stable main' > /etc/apt/sources.list.d/microsoft-edge.list

  apt-get -qq update
  # If the package manager is in an inconsistent state fix that first
  apt-get -qq --yes install --fix-broken
  apt-get -qq --yes install $PACKAGE

  setup_policies

  # 2026-08: Prevent popup on first run about a service agreement related to AVC:
  #          https://www.google.com/chrome/terms/
  #          Unfortunately it appears like there's no enterprise policy for this,
  #          yet, which would be better
  mkdir --parents "$BROWSER_HOME"
  touch "$BROWSER_HOME/EULA Accepted"

  # TODO: Haven't added the same "don't check for updates" because ideally the policy AutoUpdateCheckPeriodMinutes
  # should handle that: https://learn.microsoft.com/en-us/deployedge/microsoft-edge-update-policies#autoupdatecheckperiodminutes
else
  # Remove the browser. Leave the desktop files?
  apt-get -qq --yes remove $PACKAGE
  rm --force --recursive $POLICY $HOMEPAGE_POLICY "$BROWSER_HOME"
fi
