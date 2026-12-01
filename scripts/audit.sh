#!/usr/bin/env bash
# audit.sh - read-only security audit for Debian servers
# Checks the server and prints PASS/FAIL for each item. Never changes anything.

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

PASS=0
TOTAL=0

# Colors only when printing to a terminal
if [[ -t 1 ]]; then
  GREEN=$'\e[32m'; RED=$'\e[31m'; BOLD=$'\e[1m'; RESET=$'\e[0m'
else
  GREEN=""; RED=""; BOLD=""; RESET=""
fi


# check "description" command...
# Runs the command. Exit code 0 = PASS, anything else = FAIL.
check() {
  local description="$1"
  shift
  TOTAL=$((TOTAL + 1))

  if "$@" > /dev/null 2>&1; then
    echo "${GREEN}[PASS]${RESET} $description"
    PASS=$((PASS + 1))
  else
    echo "${RED}[FAIL]${RESET} $description"
  fi
}


# Read configs once and keep them in variables
SSHD_CONFIG="$(sshd -T 2>/dev/null || true)"
UFW_STATUS="$(ufw status verbose 2>/dev/null || true)"

auto_upgrades_enabled() {
  grep -q 'Unattended-Upgrade "1"' /etc/apt/apt.conf.d/20auto-upgrades
}

sudo_user_has_key() {
  local user home
  for user in $(getent group sudo | cut -d: -f4 | tr ',' ' '); do
    home="$(getent passwd "$user" | cut -d: -f6)"
    if [[ -s "$home/.ssh/authorized_keys" ]]; then
      return 0
    fi
  done
  return 1
}

ssh_option() {
  grep -qi "^$1 $2$" <<< "$SSHD_CONFIG"
}

ufw_active()        { grep -q "Status: active" <<< "$UFW_STATUS"; }
ufw_deny_incoming() { grep -q "deny (incoming)" <<< "$UFW_STATUS"; }


sysctl_hardened() {
  [[ "$(sysctl -n kernel.kptr_restrict)" == "2" ]] &&
  [[ "$(sysctl -n net.ipv4.conf.all.accept_redirects)" == "0" ]]
}


echo "${BOLD}== Linux Hardening Audit: $(hostname) ==${RESET}"
echo

echo "${BOLD}Updates${RESET}"
check "unattended-upgrades is installed"        dpkg -s unattended-upgrades
check "automatic security updates are enabled"  auto_upgrades_enabled
echo

echo "${BOLD}Users${RESET}"
check "a sudo user has an SSH key configured"   sudo_user_has_key
echo

echo "${BOLD}SSH${RESET}"
check "root login is disabled"                  ssh_option permitrootlogin no
check "password authentication is disabled"     ssh_option passwordauthentication no
check "max auth tries is limited to 3"          ssh_option maxauthtries 3
echo

echo "${BOLD}Firewall${RESET}"
check "UFW is active"                           ufw_active
check "incoming traffic is denied by default"   ufw_deny_incoming
echo

echo "${BOLD}Fail2ban${RESET}"
check "fail2ban service is running"             systemctl is-active fail2ban
check "sshd jail is enabled"                    fail2ban-client status sshd
echo

echo "${BOLD}Kernel${RESET}"
check "kernel/network hardening (sysctl) applied"  sysctl_hardened
echo

echo "${BOLD}Security score: $PASS/$TOTAL${RESET}"
