#!/usr/bin/env sh

# SPDX-FileCopyrightText: 2017 Magenta ApS <info@magenta.dk>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# SPDX-FileContributor: Danni Als, Carsten Agger, Marcus Funch, Heini Leander Ovason, Andreas Poulsen, Marc Cromme
#
# This script:
# 1. Installs google-chrome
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
DEFAULT_SEARCH_ENGINE="$2"
POLICY_LOCKDOWN_LEVEL=$(get_value_from_option "${3:-2}")

export DEBIAN_FRONTEND=noninteractive
SKELETON=".skjult"

### START SHARED BLOCK BETWEEN CHROMIUM BROWSERS: CHROMIUM, CHROME ###
setup_policies() {
  #
  # DEVELOPER NOTES:
  #
  # > POLICIES:
  #
  # The policies we set and why
  #
  # Lockdown:
  # AutofillAddressEnabled: Disable Autofill of addresses
  # AutofillCreditCardEnabled: Disable Autofill of payment methods
  # BrowserAddPersonEnabled: Make it impossible to add a new Profile. Doesn't lock down editing a Profile, but it gets some of the way.
  # BrowserSignin: Disable sync/login with own google account
  # DeveloperToolsAvailability: Disables access to developer tools, where someone could make changes to a website
  # EnableMediaRouter: Disable Chrome Cast support
  # ExtensionInstallBlocklist: With the argument * it blocks installing any extension
  # ForceEphemeralProfiles: Clear Profiles on browser close automatically, for privacy reasons
  # PaymentMethodQueryEnabled: Prevent websites from checking if the user has saved payment methods
  #
  # Various:
  # BrowserGuestModeEnabled: Allow people to start a guest session, if they want, so history isn't even temporarily recorded. Not crucial.
  # BrowsingDataLifetime: Continuously remove all browsing data after 1 hour (the minimum possible),
  # except "cookies_and_other_site_data" and "password_signin",
  # because the visitor might be at the computer and still signed in to something.
  # DefaultBrowserSettingEnabled: Don't check if it's default browser. Irrelevant for visitors, and maybe you want Firefox as default.
  # MetricsReportingEnabled: Disable some of Googles metrics, for privacy reasons
  # PasswordManagerEnabled: Don't try to save passwords on a public machine used by many people
  # PrivacySandboxPromptEnabled: Don't prompt about enabling (some) ad tracking
  # PrivacySandboxSiteEnabledAdsEnabled: Disable (some) ad tracking

  # Additional info on the many policies that can be set:
  # https://support.google.com/chrome/a/answer/187202?hl=en
  #
  # Blocked URLs
  #
  # chrome://accessibility: It seems to have what's essentially a builtin keylogger?!
  # chrome://extensions: Extension settings can be changed here, and extensions enabled/disabled
  # chrome://flags: Experimental features can be enabled/disabled here.

  # Cleanup our previous policies if they're around (except the homepage)
  rm --force /etc/opt/chrome/policies/managed/os2borgerpc-default-hp.json /etc/opt/chrome/policies/managed/os2borgerpc-login.json

  # Create the new policies
  POLICY="/etc/opt/chrome/policies/managed/os2borgerpc-defaults.json"

  mkdir --parents "$(dirname "$POLICY")"

  # Ensure that the default pdf reader setting is correct to prevent the computer
  # from using Chrome as a pdf reader
  GLOBAL_MIME_FILE="/etc/xdg/mimeapps.list"
  if [ -f "$GLOBAL_MIME_FILE" ]; then
    sed --in-place "s@/usr/share/applications/@@" $GLOBAL_MIME_FILE
  fi

  if [ "$POLICY_LOCKDOWN_LEVEL" = "1" ]; then
    cat > "$POLICY" << END
{
    "MetricsReportingEnabled": false,
    "PrivacySandboxPromptEnabled": false,
    "PrivacySandboxSiteEnabledAdsEnabled": false
}
END
  else
    cat > "$POLICY" << END
{
    "AutofillAddressEnabled": false,
    "AutofillCreditCardEnabled": false,
    "BrowserAddPersonEnabled": false,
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
    "EnableMediaRouter": false,
    "ExtensionInstallBlocklist": [
      "*"
    ],
    "ForceEphemeralProfiles": true,
    "MetricsReportingEnabled": false,
    "PasswordManagerEnabled": false,
    "PaymentMethodQueryEnabled": false,
    "PrivacySandboxPromptEnabled": false,
    "PrivacySandboxSiteEnabledAdsEnabled": false,
    "URLBlocklist": [
      "chrome://accessibility",
      "chrome://extensions",
      "chrome://flags"
    ]
}
END
  fi

  # This entire policy file is overwritten if you later run the script to change the homepage
  # We set it here too so all machines have a startpage set, to prevent someone from manually setting the homepage to
  # some malicious site
  HOMEPAGE_POLICY="/etc/opt/chrome/policies/managed/os2borgerpc-homepage.json"
  if [ ! -f $HOMEPAGE_POLICY ]; then
cat > "$HOMEPAGE_POLICY" <<- END
{
    "HomepageLocation": "https://borger.dk",
    "RestoreOnStartup": 4,
    "ShowHomeButton": true,
    "HomepageIsNewTabPage": false,
    "RestoreOnStartupURLs": [
        "https://borger.dk"
    ]
}
END
  fi

SEARCH_POLICY="/etc/opt/chrome/policies/managed/os2borgerpc-search-provider.json"

# DefaultSearchProviderEnabled: Default search is performed when a user enters non-URL text in the address bar. The default search provider can not be changed by a user.
# DefaultSearchProviderIconURL: Specifies the default search provider's favorite icon URL.
# DefaultSearchProviderName: Specifies the default search provider's name.
# DefaultSearchProviderSearchURL: Specifies the URL of the search provider used during a default search.
# DefaultSearchProviderSuggestURL: Specifies the URL of the search provider to provide search suggestions.
if [ "$DEFAULT_SEARCH_ENGINE" = "google" ]; then
  # Set the default search provider to Google, so Chrome stops asking every time
  # the browser is opened.
  # Chrome will default to using Google if we leave DefaultSearchProviderSearchURL
  # blank
  cat << EOF > $SEARCH_POLICY
{
    "DefaultSearchProviderEnabled": true,
    "DefaultSearchProviderSearchURL": ""
}
EOF
elif [ "$DEFAULT_SEARCH_ENGINE" = "ecosia" ]; then
  cat << EOF > $SEARCH_POLICY
{
    "DefaultSearchProviderEnabled": true,
    "DefaultSearchProviderName": "Ecosia",
    "DefaultSearchProviderKeyword": "ecosia",
    "DefaultSearchProviderSearchURL": "https://www.ecosia.org/search?q={searchTerms}&addon=chromegpo",
    "DefaultSearchProviderNewTabURL": "https://www.ecosia.org/newtab/?addon=chromegpo",
    "DefaultSearchProviderSuggestURL": "https://ac.ecosia.org/autocomplete?q={searchTerms}&type=list"
}
EOF
elif [ "$DEFAULT_SEARCH_ENGINE" = "qwant" ]; then
  cat << EOF > $SEARCH_POLICY
{
    "DefaultSearchProviderEnabled": true,
    "DefaultSearchProviderName": "Qwant",
    "DefaultSearchProviderKeyword": "qwant",
    "DefaultSearchProviderSearchURL": "https://www.qwant.com/?q={searchTerms}",
    "DefaultSearchProviderNewTabURL": "https://www.qwant.com",
    "DefaultSearchProviderSuggestURL": "https://api.qwant.com/api/suggest/?q={searchTerms}&type=web"
}
EOF
elif [ "$DEFAULT_SEARCH_ENGINE" = "startpage" ]; then
  cat << EOF > $SEARCH_POLICY
{
    "DefaultSearchProviderEnabled": true,
    "DefaultSearchProviderName": "StartPage",
    "DefaultSearchProviderKeyword": "startpage",
    "DefaultSearchProviderSearchURL": "https://www.startpage.com/sp/search?query={searchTerms}&cat=web&pl=chrome",
    "DefaultSearchProviderNewTabURL": "https://www.startpage.com",
    "DefaultSearchProviderSuggestURL": "https://www.startpage.com/osuggestions?q=%s"
  }
EOF
elif [ "$DEFAULT_SEARCH_ENGINE" = "duckduckgo" ]; then
  cat << EOF > $SEARCH_POLICY
{
    "DefaultSearchProviderEnabled": true,
    "DefaultSearchProviderName": "DuckDuckGo",
    "DefaultSearchProviderKeyword": "duckduckgo",
    "DefaultSearchProviderSearchURL": "https://duckduckgo.com/?q={searchTerms}",
    "DefaultSearchProviderNewTabURL": "https://www.duckduckgo.com",
    "DefaultSearchProviderSuggestURL": "https://duckduckgo.com/ac/?q={searchTerms}&type=list"
}
EOF
fi

}
### END SHARED BLOCK BETWEEN CHROMIUM BROWSERS: CHROMIUM, CHROME ###

# Takes a parameter to add to Chrome and a list of .desktop files to add it to
add_to_desktop_files() {
  PARAMETER="$1"
  shift # Now remove the parameter so we can loop over what remains: The files
  for FILE in "$@"; do
    # Only continue if the particular file exists
    if [ -f "$FILE" ]; then
      # Don't add the parameter multiple times (idempotency)
      if ! grep --quiet -- "$PARAMETER" "$FILE"; then
        # Note: Using a different delimiter here than in the maximized script,
        # as "," is part of the string
        sed --in-place "s@\(Exec=/usr/bin/google-chrome-stable\)\(.*\)@\1 $PARAMETER\2@" "$FILE"
      fi
    fi
  done
}

# Determine the name of the user desktop directory. This is done via xdg-user-dir,
# which checks the /home/user/.config/user-dirs.dirs file. To ensure this file exists,
# we run xdg-user-dirs-update, which generates it based on the environment variable
# LANG. This variable is empty in lightdm so we first export it
# based on the value stored in /etc/default/locale
export "$(grep LANG= /etc/default/locale | tr -d '"')"
runuser -u user xdg-user-dirs-update
DESKTOP=$(basename "$(runuser -u user xdg-user-dir DESKTOP)")

DESKTOP_FILE_PATH_1=/usr/share/applications/google-chrome.desktop
# In case a Chrome shortcut has been added to the desktop
DESKTOP_FILE_PATH_2=/home/$SKELETON/$DESKTOP/google-chrome.desktop
# In case chrome_autostart.sh has been executed
DESKTOP_FILE_PATH_3=/home/$SKELETON/.config/autostart/chrome.desktop
FILES="$DESKTOP_FILE_PATH_1 $DESKTOP_FILE_PATH_2 $DESKTOP_FILE_PATH_3"

DEBIAN_PACKAGE="google-chrome-stable"
DEBIAN_PACKAGE_FILE="google-chrome-stable_current_amd64.deb"
DEBIAN_PACKAGE_URL="https://dl.google.com/linux/direct/$DEBIAN_PACKAGE_FILE"

clean_up_old_trusted_google_stuff() {
    # Clean-up after old apt-key trusted keyring install
    # remove Chrome Google keys from various old places they have spread

    # remove trusted google keys from standard location
    rm --force /etc/apt/trusted.gpg.d/google-chrome.gpg

    # remove trusted google keys from deprecated location
    DEPRECATED_TRUSTED_GPG=/etc/apt/trusted.gpg
    if [ -f "$DEPRECATED_TRUSTED_GPG" ]; then
        DEPRECATED_TRUSTED_FINGERPRINTS=$(gpg --no-default-keyring --keyring "$DEPRECATED_TRUSTED_GPG" --with-colons --list-keys | awk -F: '/^pub:/ {getline; print $10}' )
        GOOGLE_KEY="EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"

        if [ "$DEPRECATED_TRUSTED_FINGERPRINTS" = "$GOOGLE_KEY" ]; then
            # there is only one key in the deprecated trust file, and it's Googles own
            rm --force "$DEPRECATED_TRUSTED_GPG" "${DEPRECATED_TRUSTED_GPG}~"
        elif echo "$DEPRECATED_TRUSTED_FINGERPRINTS" | grep --quite "$GOOGLE_KEY"; then
            # there are other keys in the trust file, remove only Google's if it exists
            gpg --no-default-keyring --keyring "$DEPRECATED_TRUSTED_GPG" --batch --yes --delete-keys "$GOOGLE_KEY"
        fi
    fi

    # Chrome Google apt sources can be in old places too
    rm --force /etc/apt/sources.list.d/google-chrome.list

    # Chrome Google debian packages caches previous installations here, removing the file
    # does create a fresh /etc/apt/sources.list.d/google-chrome.list during deb package install
    rm --force /etc/default/google-chrome
}

clean_up_old_trusted_google_stuff

# Update packages, if the package manager is in an inconsistent state, fix that first
apt-get -qq update
apt-get -qq --yes install --fix-broken

if [ "$INSTALL" = "True" ]; then

  # downloading and installing debian package directly from google distribution
  wget "$DEBIAN_PACKAGE_URL"
  # must force ' --reinstall', otherwise an existing deb package is not re-configured
  # this is needed to place /etc/apt/sources.list.d/google-chrome.sources
  apt-get -qq --yes install --reinstall "./$DEBIAN_PACKAGE_FILE" # notice: './' forces file system package install
  rm --force "$DEBIAN_PACKAGE_FILE"
  apt-get -qq update # Google Chrome package installs also signed sources for usual upgrades

  setup_policies

  # 2026-08: Prevent popup on first run about a service agreement related to AVC:
  # https://www.google.com/chrome/terms/
  # Unfortunately it appears like there's no enterprise policy for this yet, which would be better.
  # Users created after this script did run last time, will get an popup.
  for HOME_USER in /home/* ; do
      USER=$(echo "$HOME_USER" | cut -d '/' -f 3)
      if [ "$SKELETON" = "$USER" ]; then
          mkdir --parents "/home/$USER/.config/google-chrome"
          touch "/home/$USER/.config/google-chrome/EULA Accepted"
      elif getent passwd "$USER"; then # change only existing users home directory
          mkdir --parents "/home/$USER/.config/google-chrome"
          touch "/home/$USER/.config/google-chrome/EULA Accepted"
          chown --recursive "${USER}:${USER}" "/home/$USER/.config"
      fi
  done

  # Chrome: Disable its own check for updates
  # It would be more elegant to control this via a policy, but unfortunately that does not seem to be possible currently
  # Add this launch argument to all desktop files in case the customer's
  # already have e.g. a desktop shortcut for it, which would otherwise launch
  # Chrome without disabling its check for updates
  # shellcheck disable=SC2086 # We want to split the files back into separate arguments
  add_to_desktop_files "--simulate-outdated-no-au='Tue, 31 Dec 2099 23:59:59 GMT'" $FILES
  dconf update # Extra insurance that the change takes effect

  apt-cache policy google-chrome-stable # write google apt state in log
else
  # Not removing the policies because Chromium may use them, and rerunning Chrome install overwrites them
  apt-get -qq --yes remove "$DEBIAN_PACKAGE"

  # Clean up local config for Google Chrome
  for HOME_USER in /home/* ; do
      USER=$(echo "$HOME_USER" | cut -d '/' -f 3)
      if [ "$SKELETON" = "$USER" ]; then
          rm --force --recursive "/home/$USER/.config/google-chrome"
      elif getent passwd "$USER"; then # clean only existing users home directory
          rm --force --recursive "/home/$USER/.config/google-chrome"
      fi
  done

  # make sure that Google Chrome debian installed package has removed APT sources and keys as well
  rm --force /etc/apt/sources.list.d/google-chrome.sources  /usr/share/keyrings/google-chrome.gpg /etc/default/google-chrome

  # update sources list without removed Google apt repositories
  apt-get -qq update
  apt-cache policy google-chrome-stable # write google apt state in log
fi
