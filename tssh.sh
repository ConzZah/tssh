#!/usr/bin/env bash

### /// tssh // ConzZah // 2026-12-05 01:44 ///

### easily setup ssh on termux ###

init () {
port="8022" ## <-- ssh port to use
## check if we're running on termux
! env| grep -q 'TERMUX_APP_PID=.*' && \
printf '%s\n' "--> THIS SCRIPT IS DESIGNED TO RUN EXCLUSIVELY ON TERMUX." && exit 1

## get the full path to tssh.sh
fullpath="$(readlink -f "$0")"

## ensure all packages are up to date
## (will only happen once / if .tssh_firstrun doesn't exist yet.)
[ ! -f "$HOME/.tssh_firstrun" ] && {
printf '\n%s\n\n' "--> UPGRADING PACKAGES.."
yes| pkg up; touch "$HOME/.tssh_firstrun"
firstrun="1"
}

## check if sshd is installed
! command -v sshd >/dev/null && pkg in -y "openssh" "openssh-sftp-server"

## if $firstrun is set, prompt the user to change the ssh password
[ -n "$firstrun" ] && change_pw
}


get_local_ip () {
local_ip="$(ifconfig 2>/dev/null| grep 'wlan0' -A1| tail -n1| tr -s ' '| cut -d ' ' -f 3)"
[ -n "$local_ip" ] && printf '\n%s\n\n' "--> USE: 'ssh -p${port} user@${local_ip}' TO CONNECT."
[ -z "$local_ip" ] && printf '\n%s\n\n' "--> CAN'T GET IP ADDRESS, ARE YOU CONNECTED TO WIFI?" && pkill "sshd"
return 0
}


start_sshd () {
termux-wake-unlock
termux-wake-lock
## if sshd is already running, we can't start anything
pgrep "sshd" >/dev/null && \
printf '\n%s\n' "--> SSHD IS ALREADY RUNNING." && get_local_ip && return

## if sshd is not running, start it.
! pgrep "sshd" >/dev/null && \
printf '\n%s\n' "--> STARTING SSHD.." && sshd -p "$port" && get_local_ip && return
}


stop_sshd () {
## if sshd is not running, we can't stop anything
! pgrep "sshd" >/dev/null && \
printf '\n%s\n\n' "--> SSHD IS NOT RUNNING." && return

## if sshd is running, kill it and let the user know
pgrep "sshd" >/dev/null && pkill "sshd" && \
printf '\n%s\n\n' "--> SSHD SUCCESSFULLY STOPPED." && return
}


start_on_boot () {
## check for 'com.termux.boot' in installed apps
installed_apps="$(cmd package list packages)"

## if 'com.termux.boot' is not installed, notify the user that they should get it
! printf '%s\n' "$installed_apps"| grep -q 'com.termux.boot' && {
printf '\n%s\n%s\n%s\n' "--> ERROR: 'termux:boot' IS NOT INSTALLED, PLEASE DOWNLOAD IT FROM F-DROID." \
"--> OPENING FDROID PAGE IN 3 SECONDS" "--> THE SCRIPT WILL RESUME WHEN YOU INSTALL 'termux:boot'"
sleep 3
termux-open "https://f-droid.org/packages/com.termux.boot/"

## loop until termux:boot is installed
termux_boot_installed=""
until [ -n "$termux_boot_installed" ]; do
termux_boot_installed="$(cmd package list packages| grep 'com.termux.boot')"
sleep 1
done
}

## start termux:boot and sleep 2 seconds
## (as per the wiki, a first start is required for it to work correctly: 
## https://wiki.termux.com/wiki/Termux:Boot)
printf '\n%s\n' "--> LAUNCHING 'com.termux.boot'"
am start com.termux.boot/com.termux.boot.BootActivity >/dev/null 2>&1
sleep 2

## then switch back to termux
am start com.termux/com.termux.app.TermuxActivity >/dev/null 2>&1

## create "$HOME/.termux/boot/start-tssh"
mkdir -p "$HOME/.termux/boot/"
printf '%s\n%s\n%s\n' '#!/data/data/com.termux/files/usr/bin/sh' \
'termux-wake-lock' \
"sh $fullpath --start" > "$HOME/.termux/boot/start-tssh"

## tell the user we're finished
printf '\n%s\n\n%s\n\n' "--> 'tssh.sh' will now start 'sshd' on boot" \
"--> YOU MIGHT HAVE TO RUN IT TWICE IF IT DIDN'T LAUNCH THE FIRST TIME.."
return 0
}


stop_on_boot () {
## if 'start-tssh' exists, kill it
[ -f "$HOME/.termux/boot/start-tssh" ] && \
rm -f "$HOME/.termux/boot/start-tssh" && \
printf '\n%s\n' "--> 'tssh.sh' will no longer start 'sshd' on boot." && return

## if 'start-tssh' doesn't exist, we can't do anything lol
[ ! -f "$HOME/.termux/boot/start-tssh" ] && \
printf '\n%s\n' "--> 'tssh.sh' was not set on boot, or has already been removed." && return
}


change_pw () {
! command -v "passwd" >/dev/null && yes| pkg in "termux-auth" >/dev/null 2>&1
printf '\n%s\n\n' "--> CHOOSE NEW SSH PASSWORD"
passwd || exit 1
return 0
}


_help () {
printf '\n%s\n\n' \
"/// tssh.sh // ConzZah // 2026 ///

OPTIONS:

s, -s, --start         start sshd
S, -S, --stop          stop  sshd
h, -h, --help          show help
pw, --pw               change ssh password
sob, -start-on-boot    run tssh.sh on boot
Sob, -stop-on-boot     don't run tssh.sh on boot
"
}

[ -z "$1" ] && _help && exit

init

until [ "$#" = "0" ]; do
case $1 in
's'|'-s'|*'start') start_sshd; exit ;;
'S'|'-S'|*'stop') stop_sshd; exit ;;
'h'|'-h'|*'help') _help; exit ;;
*'pw') change_pw; exit ;;
*'sob'|*'start-on-boot') start_on_boot; exit ;;
*'Sob'|*'stop-on-boot') stop_on_boot; exit ;;

*) shift ;;
esac
done
