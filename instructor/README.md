# Instructor Guide

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

This course can be delivered as a self-paced program or as an instructor-led workshop series. The instructor material is designed to keep both modes aligned so learners are not asked to build a different lab or follow a different conceptual model.

## Table of Contents

- [Delivery Advice](#delivery-advice)
- [Suggested Instructor-Led Schedule](#suggested-instructor-led-schedule)
- [What To Watch For](#what-to-watch-for)
  - [Zabbix 8.0 gotchas](#zabbix-80-gotchas)
- [Teaching Standard](#teaching-standard)

## Delivery Advice

- Keep the first two sessions focused on concepts and lab stability.
- Do not rush into discovery, proxies, or automation before learners can explain items and triggers clearly.
- Prefer live troubleshooting over slide-heavy delivery in the administration modules.
- Treat the capstone as a design defense, not only a configuration exercise.
- Run `scripts/status.sh` at the start of every session to catch a half-started lab early. Nothing starts at boot, so learners must run `scripts/start.sh` first.
- Budget about 30 seconds for the first start (schema creation) and about 15 seconds for a full stop.

[↑ Back to TOC](#table-of-contents)

## Suggested Instructor-Led Schedule

1. Session 1: Modules 00-02
2. Session 2: Module 03 and lab bring-up
3. Session 3: Module 04
4. Session 4: Modules 05-06
5. Session 5: Module 07
6. Session 6: Module 08
7. Session 7: Modules 09-10
8. Session 8: Modules 11-12 and capstone review

Module 11 now includes a real 7.0 → 8.0 upgrade rehearsal. It pulls the 7.0.32 images (about 90 seconds for the first `labs/upgrade/upgrade-lab.sh start`) and the schema upgrade can be slow on large databases (under 20 seconds on the lab data), so give it extra time: either start session 8 with it or split it into its own half-day.

[↑ Back to TOC](#table-of-contents)

## What To Watch For

- Learners confusing frontend availability with end-to-end health
- Learners building item sprawl before defining operator needs
- Learners creating triggers with poor names or no dependencies
- Learners overusing admin access instead of role-based accounts
- Learners trying to publish or connect to the database from the host: it is never published, use `scripts/toolbox.sh`

### Zabbix 8.0 gotchas

- API access is off by default for new user roles. A new role with an empty API allow-list denies every call, so "permission denied" from a script usually means the role, not the token. Upgraded roles keep `*`.
- Removed macros (`{TRIGGER.COMMENT}`, `{HOSTNAME<1-9>}`, `{IPADDRESS<1-9>}`, `{STATUS}`, `{USER.ALIAS}`, `{ACK.*}`, `{PROFILE.*}`) leave action messages half empty. Old 7.0 message templates need review.
- Proxies must be upgraded right after the server. 7.x proxies still collect data but no longer receive configuration updates.
- The API takes `Authorization: Bearer <token>`. The old `auth` body property no longer works.
- Templates and media types verify TLS by default, so self-signed lab endpoints need `{$HTTP.TLS.VERIFY}` set deliberately.
- API changes in 8.0: `hostinterface.*` is gone (use `host.update`), there is no `mediatype.test`, and a media type created through the API starts disabled with no message templates, so set `status` to 0 and add `message_templates`. Proxy groups are filled with `proxy.update`, not `proxygroup.create`.
- Template upgrades are manual after a version upgrade; do not expect new templates to appear on their own.

[↑ Back to TOC](#table-of-contents)

## Teaching Standard

Every lab should end with three questions:

1. What did we change?
2. How do we know it worked?
3. What would break if this were production?

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
