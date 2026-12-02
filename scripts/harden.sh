#!/usr/bin/env bash
# harden.sh - applies baseline security hardening to a Debian server

set -euo pipefail

log() { echo "[*] $*"; }
ok()  { echo "[OK] $*"; }
die() { echo "[ERROR] $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Run as root: sudo $0"

export DEBIAN_FRONTEND=noninteractive

# Anti-lockout: never disable password login unless a sudo user has an SSH key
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

sudo_user_has_key || die "No sudo user with an SSH key found. Add a key first (ssh-copy-id) or you will be locked out."
ok "Anti-lockout check passed"


step_updates() {
  log "Configuring automatic security updates..."
  apt-get update -qq > /dev/null
  apt-get install -y -qq unattended-upgrades apt-listchanges > /dev/null

  cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
  ok "Automatic updates enabled"
}


step_ssh() {
  log "Hardening SSH..."
  local conf="/etc/ssh/sshd_config.d/99-hardening.conf"

  cat > "$conf" <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
PermitEmptyPasswords no
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
EOF

  if ! sshd -t; then
    rm -f "$conf"
    die "Invalid SSH config. Change reverted, SSH left untouched."
  fi

  systemctl reload ssh
  ok "SSH hardened (root login and passwords disabled)"
}


step_firewall() {
  log "Configuring firewall (UFW)..."
  apt-get install -y -qq ufw > /dev/null

  ufw default deny incoming
  ufw default allow outgoing
  ufw limit 22/tcp comment 'SSH'   # open SSH BEFORE enabling
  ufw --force enable

  ok "Firewall active (deny incoming, SSH rate-limited)"
}


step_fail2ban() {
  log "Configuring Fail2ban..."
  apt-get install -y -qq fail2ban python3-systemd > /dev/null

  cat > /etc/fail2ban/jail.local <<'EOF'
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 5
backend  = systemd

[sshd]
enabled = true
port    = ssh
EOF

  systemctl enable --now fail2ban
  systemctl restart fail2ban
  ok "Fail2ban protecting SSH"
}


step_sysctl() {
  log "Applying kernel and network hardening (sysctl)..."

  cat > /etc/sysctl.d/99-hardening.conf <<'EOF'
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
EOF

  sysctl --system > /dev/null
  ok "Kernel parameters applied"
}


main() {
  step_updates
  step_ssh
  step_firewall
  step_fail2ban
  step_sysctl
  echo
  ok "Hardening complete. Run: sudo ./audit.sh"
}

main "$@"
