# 🛡️ Linux Hardening Toolkit

Automated security hardening and audit for Debian servers, written in Bash.

`audit.sh` checks a server against a security baseline and gives it a score.
`harden.sh` applies that baseline automatically, safely and repeatably.

![ShellCheck](https://img.shields.io/badge/ShellCheck-passing-brightgreen)
![Debian](https://img.shields.io/badge/Debian-13-A81D33?logo=debian)
![License](https://img.shields.io/badge/license-MIT-blue)

## Results

| Before hardening | After hardening |
|:---:|:---:|
| ![Audit before](docs/images/01-audit-before.png) | ![Audit after](docs/images/04-audit-after.png) |
| **Score: 0/11** | **Score: 11/11** |

## What it hardens

| Area | Protection | Why it matters |
|---|---|---|
| Updates | Automatic security updates (`unattended-upgrades`) | Known vulnerabilities get patched without manual work |
| Users | Requires a sudo user with an SSH key | Avoids working as root; enables key-only login |
| SSH | Root login disabled, password login disabled, max 3 auth tries | Blocks the most common brute-force targets |
| Firewall | UFW: deny all incoming, SSH rate-limited | Only the strictly necessary port is exposed |
| Fail2ban | Bans IPs after repeated failed logins | Stops brute-force attacks at the network level |
| Kernel | `sysctl` network and kernel hardening | Mitigates SYN floods, IP spoofing, ICMP redirects and kernel info leaks |

## Quick start

> ⚠️ Test on a virtual machine first. You must already be able to log in with an SSH key.

```bash
git clone https://github.com/igor-valente/linux-hardening-toolkit.git
cd linux-hardening-toolkit

sudo ./scripts/audit.sh    # 1. check the current state (read-only)
sudo ./scripts/harden.sh   # 2. apply the hardening
sudo ./scripts/audit.sh    # 3. confirm the result
```

## Design decisions

**Anti-lockout protection.** Before changing anything, `harden.sh` checks that a sudo user has an SSH key in `authorized_keys`. If not, it refuses to run, since disabling password login would lock the administrator out of the server.

![Anti-lockout](docs/images/02-anti-lockout.png)

**Validate before applying.** SSH settings go into a separate drop-in file (`/etc/ssh/sshd_config.d/99-hardening.conf`) instead of editing the main config. The file is validated with `sshd -t` before reloading. If validation fails, the change is reverted and SSH is left untouched.

**Firewall order matters.** The SSH port is allowed *before* the firewall is enabled, so the active SSH session is never cut.

**Idempotent.** Running `harden.sh` multiple times produces the same result with no duplicated rules or errors.

**Read-only audit.** `audit.sh` never changes the system, so it is safe to run on any server, including production.

## Proof it works

Root login and password authentication are rejected after hardening:

![SSH denied](docs/images/05-ssh-denied.png)

Hardening run:

![Harden run](docs/images/03-harden-run.png)

## Project structure

```
linux-hardening-toolkit/
├── scripts/
│   ├── audit.sh     # read-only security audit with score
│   └── harden.sh    # applies the hardening baseline
└── docs/images/     # screenshots
```

## Tested on

- Debian 13 (minimal install, VirtualBox)
- All scripts pass [ShellCheck](https://www.shellcheck.net/) with no warnings

## Roadmap (v2)

- [ ] Configuration file (`config/hardening.conf`) for SSH port, admin user and allowed ports
- [ ] `--dry-run` mode to preview changes
- [ ] Automatic backups and `--rollback`
- [ ] `--json` report output from `audit.sh`
- [ ] More CIS-inspired checks (file permissions, UID 0 accounts)
- [ ] CI pipeline with GitHub Actions (ShellCheck + automated test run)

## License

MIT. See [LICENSE](LICENSE).

---

Built by [Igor Valente](https://github.com/igor-valente), Computer Engineering student at the Polytechnic University of Bragança.