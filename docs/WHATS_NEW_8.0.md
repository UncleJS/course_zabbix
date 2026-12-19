# What's New in the 8.0 Edition

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

For returning learners and instructors. It covers what changed in this course between the 7.0 and 8.0 editions, and what changed in Zabbix itself.

## Table of Contents

- [Course Changes](#course-changes)
- [Support Dates](#support-dates)
- [Zabbix 7.0 to 8.0 Summary](#zabbix-70-to-80-summary)
  - [Added in 7.2](#added-in-72)
  - [Added in 7.4](#added-in-74)
  - [Added in 8.0](#added-in-80)
  - [Breaking changes](#breaking-changes)
- [Where Each Change Is Taught](#where-each-change-is-taught)
- [Official References](#official-references)

## Course Changes

| Area | 7.0 edition | 8.0 edition |
|---|---|---|
| Zabbix | 7.0 LTS | 8.0 LTS (`alpine-8.0.0` images) |
| Database | MySQL 8 | MariaDB 11.8 LTS |
| Infrastructure | Ad-hoc `podman run` scripts in `labs/core-pod/` | Quadlet units in `quadlet/`, lifecycle scripts in `scripts/` |
| Storage | Host mounts for some files | Named volumes only |
| Credentials | Inline in scripts | Podman secrets (`zbx-db-password`, `zbx-db-root-password`) |
| Autostart | Not applicable | None: the units have no `[Install]` section, start with `scripts/start.sh` |
| Ports | 12203 published MySQL; 12204–12207 agent ports | 12203 retired (DB never published); 12204–12207 reserved; 12212 is the upgrade rehearsal frontend; webhook sink listens on 8090 internally (host 12209) |
| Webhook sink | Port 8081 | Port 8090 (the web image uses 8080/8081/8443) |
| Module 08 folder | `08-discovery-llD-api` | `08-discovery-lld-api` |
| Module content | Outlines | Full labs with commands, keys, expressions and API calls |
| License | CC BY-NC-SA 4.0 (`LICENSE.md`) | AGPL-3.0-or-later (`LICENSE`) |
| Planning doc | `coursePlan.md` at the root | [docs/authoring/coursePlan.md](authoring/coursePlan.md) |

[↑ Back to TOC](#table-of-contents)

## Support Dates

| Release | Full support until | Limited support until |
|---|---|---|
| 8.0 LTS (GA 2026-11-05) | 2029-11-30 | 2031-11-30 |
| 7.0 LTS | 2027-06-30 | see the official life cycle page |

[↑ Back to TOC](#table-of-contents)

## Zabbix 7.0 to 8.0 Summary

The 7.2 and 7.4 releases are short-lived, but their features carry into 8.0 and the upgrade from 7.0 to 8.0 is direct.

### Added in 7.2

- Configuration of server, proxy and agents through environment variables
- Faster low-level discovery
- New widgets Host card and Top items (Top items replaces Data overview)
- Oracle DB support removed

### Added in 7.4

- Nested LLD and host prototypes on discovered hosts
- Host Wizard
- Item card widget
- OAuth2 for SMTP media
- TLS between frontend and server
- `icmppingretry[]` item key
- Users manage their own media by default
- `hk_sessions` housekeeping default of 31 days

### Added in 8.0

- Scatter plot widget and sparklines
- Dashboard export and import, and out-of-the-box dashboards
- Global regular expressions
- Complex event processing
- ClickHouse history backend
- OpenTelemetry APM (OTLP into a proxy, stored in ClickHouse)
- MCP server for AI agents
- Mobile Bridge adapter
- Dark-blue theme

### Breaking changes

- The `auth` property in API request bodies is gone (since 7.2). Send `Authorization: Bearer <token>`, using an API token or the `user.login` result. `apiinfo.version` needs no authentication.
- In 8.0, API access is off by default for new user roles. Upgraded roles keep `*`.
- Macros removed in 8.0: `{TRIGGER.COMMENT}`, `{HOSTNAME<1-9>}`, `{IPADDRESS<1-9>}`, `{STATUS}`, `{USER.ALIAS}`, `{ACK.*}`, `{PROFILE.*}`.
- Templates and media types verify TLS by default (`{$HTTP.TLS.VERIFY}`).
- Maintenance state "Approaching" is now "Upcoming", and on-demand trigger maintenance exists.
- Compatibility: agents 1.6–8.0 work with an 8.0 server. Proxies 7.0–7.4 are partially supported (data collection works, configuration updates do not), so upgrade proxies right after the server.
- Upgrades: the schema upgrades itself on first server start and can take a long time. Templates are **not** upgraded automatically. A SQLite proxy database is recreated and its buffered history is lost. The database must be utf8mb4 with `utf8mb4_bin`.
- API: `hostinterface.*` methods are removed (change interfaces with `host.update` and the full `interfaces` array). There is no `mediatype.test` method; test media types in the frontend. `proxygroup.create` cannot take `proxies`: create the group, then set `proxy_groupid` with `proxy.update`.
- Requirements: PHP 8.2+, MariaDB 10.11–13.0, MySQL 8.4–9.7, PostgreSQL 15–19.

[↑ Back to TOC](#table-of-contents)

## Where Each Change Is Taught

| Change | Module |
|---|---|
| Quadlet, scripts, MariaDB, secrets | [03](../modules/03-lab-environment/README.md) |
| Proxy groups, OTLP and ClickHouse in the architecture | [02](../modules/02-zabbix-architecture/README.md) |
| Item keys such as `icmppingretry[]`, trigger expressions | [04](../modules/04-hosts-items-triggers/README.md) |
| Widgets, dashboard export/import, out-of-the-box dashboards | [05](../modules/05-templates-dashboards/README.md) |
| Removed macros, TLS verify default, OAuth2 for SMTP, webhooks | [06](../modules/06-alerting-actions/README.md) |
| Roles and API default, MFA, API tokens, "Upcoming" maintenance | [07](../modules/07-users-security/README.md) |
| Nested LLD, Host Wizard, Bearer auth | [08](../modules/08-discovery-lld-api/README.md) |
| Proxy groups (`proxygroup.create`, then `proxy.update` to join), 7.x proxy compatibility | [09](../modules/09-proxies-distributed-monitoring/README.md) |
| Environment-variable config, diaginfo, `hk_sessions` | [10](../modules/10-performance-troubleshooting/README.md) |
| Upgrade path, manual template upgrade, SQLite proxy reset | [11](../modules/11-backup-upgrade-operations/README.md) |
| Java gateway, SNMP traps, OTel APM, MCP, complex event processing | [labs/advanced-topologies](../labs/advanced-topologies/README.md) |
| Everything combined | [12](../modules/12-capstone/README.md) |

[↑ Back to TOC](#table-of-contents)

## Official References

- [What's new in 7.2](https://www.zabbix.com/documentation/7.2/en/manual/introduction/whatsnew)
- [What's new in 7.4](https://www.zabbix.com/documentation/7.4/en/manual/introduction/whatsnew)
- [What's new in 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)
- [Upgrade notes (8.0)](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
