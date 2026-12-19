# Module Checkpoints

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [How to use the checkpoints](#how-to-use-the-checkpoints)
- [Module 00: Foundations](#module-00-foundations)
- [Module 01: Monitoring fundamentals](#module-01-monitoring-fundamentals)
- [Module 02: Zabbix architecture](#module-02-zabbix-architecture)
- [Module 03: Lab environment](#module-03-lab-environment)
- [Module 04: Hosts, items and triggers](#module-04-hosts-items-and-triggers)
- [Module 05: Templates and dashboards](#module-05-templates-and-dashboards)
- [Module 06: Alerting and actions](#module-06-alerting-and-actions)
- [Module 07: Users and security](#module-07-users-and-security)
- [Module 08: Discovery, LLD and API](#module-08-discovery-lld-and-api)
- [Module 09: Proxies and distributed monitoring](#module-09-proxies-and-distributed-monitoring)
- [Module 10: Performance and troubleshooting](#module-10-performance-and-troubleshooting)
- [Module 11: Backup, upgrade and operations](#module-11-backup-upgrade-and-operations)
- [Module 12: Capstone](#module-12-capstone)

## How to use the checkpoints

Each module ends with a *Checkpoint* section. This file turns every checkpoint line into something a learner **shows**: a screen, a command's output or an API response. A learner passes a module when every row has evidence.

- **Show** means the learner shows it live or hands in a screenshot or pasted output with a UTC time in `yyyy-MM-dd HH:mm:ss`.
- **Explain** means the learner says it in their own words. The expected content is in the [answer key](../../instructor/answer-keys/module-checkpoints.md).
- Commands are run from the repository root. They use only `podman`, `systemctl --user` and the repo's `scripts/`.
- No passwords, tokens or PSK values appear in any evidence.

[↑ Back to TOC](#table-of-contents)

## Module 00: Foundations

Source: [Module 00 › Checkpoint](../../modules/00-foundations/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Can tell course content, lab assets and instructor material apart | Explain: what lives in `modules/`, in `labs/`, `quadlet/` and `scripts/`, and in `instructor/` |
| Knows what host ports 12200, 12202 and 12209 are for, and why 12203 is gone | Explain, pointing at [docs/PORT_MAP.md](../../docs/PORT_MAP.md) |
| Rootless Podman confirmed | Show: `podman info --format '{{.Host.Security.Rootless}}'` prints `true`; `GraphRoot` is under `~/.local/share/containers/storage` |
| systemd user session and linger confirmed | Show: `systemctl --user status` reports `State: running` (or `degraded`); `loginctl show-user "$USER" --property=Linger` prints `Linger=yes` |
| Ready to create the lab without changing its design | Show: the alpine test container printed `podman works` and `podman ps -a` shows nothing left; `runbook.md` has a first dated entry |

[↑ Back to TOC](#table-of-contents)

## Module 01: Monitoring fundamentals

Source: [Module 01 › Checkpoint](../../modules/01-monitoring-fundamentals/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Can define metric, event and problem | Explain, with one example of each |
| Can tell a symptom from a cause | Explain, with an example from their own environment or the web shop example |
| Has a written alert policy | Show: the five-row policy from the lab, with a severity per row and only one or two *page* decisions |
| Can explain an error budget | Explain: the 30-day budget for a 99.5% SLO (about 216 minutes) and why you alert on burn rate, not every blip |

[↑ Back to TOC](#table-of-contents)

## Module 02: Zabbix architecture

Source: [Module 02 › Checkpoint](../../modules/02-zabbix-architecture/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Names the component for each step of the data flow | Explain: item → server process (poller or trapper) → preprocessing → history syncer → trigger → event → escalator → alerter |
| Explains why active checks need a matching host name | Explain: the agent identifies itself by host name, which must equal the frontend *Host name* |
| Maps each lab container to its role | Show: `podman ps --pod` output annotated with the role of each container; `podman port --all` lists only 12200, 12202 and 12209 |

[↑ Back to TOC](#table-of-contents)

## Module 03: Lab environment

Source: [Module 03 › Checkpoint](../../modules/03-lab-environment/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Stack verified at unit level | Show: `systemctl --user status zbx-core-pod.service` and each container service are `active (running)` |
| Stack verified at container level | Show: `podman pod ps` and `podman ps --pod`: five containers in `zbx-core`, targets without a pod, no 3306 published |
| Stack verified at log level | Show: `podman logs zbx-server` contains `Starting Zabbix Server. Zabbix 8.0.0` and `server #0 started [main process]`; the MariaDB log ends with `ready for connections` |
| Stack verified at frontend level | Show: *Reports → System information* with the server running at `127.0.0.1:10051`, version 8.0.x, no database warning |
| Admin password changed | Show: login as `Admin` with the new password; `zabbix` no longer works |
| `Zabbix server` host is green | Show: green ZBX icon in *Data collection → Hosts* |
| Knows `stop.sh` versus `uninstall.sh --purge` | Explain: which one keeps the data, secrets and units |
| Knows why the database is unreachable from the host | Explain: the database port is never published; `scripts/toolbox.sh` reaches it inside the pod |

[↑ Back to TOC](#table-of-contents)

## Module 04: Hosts, items and triggers

Source: [Module 04 › Checkpoint](../../modules/04-hosts-items-triggers/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Every target is reachable | Show: `zbx-target-a`, `zbx-target-b` and `zbx-target-c` in group `Course/Linux targets` with a green ZBX icon |
| Items collect data, including an active item | Show: *Monitoring → Latest data* with values on each host, including `agent.version` (active) |
| A trigger fired and recovered | Show: the High problem "Agent on zbx-target-a is unreachable" after `systemctl --user stop zbx-target-a.service`, then its recovery; explain the event details |
| Hysteresis works | Show: the Warning on `zbx-target-c` stays open in the band and resolves after `podman exec zbx-target-c pkill sleep` |
| Dependency works | Show: stopping `zbx-target-b` raises only the unreachable problem, with a *Depends on* line on the dependent trigger |
| Trigger names are readable | Show: the trigger list; each name says what is wrong and where, without the expression |

[↑ Back to TOC](#table-of-contents)

## Module 05: Templates and dashboards

Source: [Module 05 › Checkpoint](../../modules/05-templates-dashboards/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| All targets inherit from one template | Show: "Course Linux baseline" (template group `Course/Templates`) linked to all three targets: 6 items, 4 triggers, 3 macros |
| One host overrides a macro, with the source visible | Show: `{$PROC.NUM.MAX}` = 15 on `zbx-target-c` in *Macros → Inherited and host macros* |
| Knows why upgrading Zabbix doesn't update templates | Explain: upgrades change the schema; templates are re-imported deliberately and kept in version control |
| Operator and manager dashboards exist | Show: dashboards *Operations* and *Service overview* (with the SLA report for service "Course lab"), and the exported template YAML |

[↑ Back to TOC](#table-of-contents)

## Module 06: Alerting and actions

Source: [Module 06 › Checkpoint](../../modules/06-alerting-actions/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| A problem produces a webhook with the chosen fields | Show: `podman logs --tail 20 zbx-webhook-sink` or http://127.0.0.1:12209/ with `"status":"PROBLEM"`, `"severity":"High"`, `"host":"zbx-target-a"` |
| The recovery is linked to the same event | Show: the recovery payload with `"value":"0"` and the same `event_id` as the problem payload |
| An escalation step and an update operation were seen | Show: the step 2 payload to `admin` about one minute later when unacknowledged; after an acknowledgement, an update payload to `oncall` only; *Reports → Action log* entries with status *Sent* |
| Scope is narrow and defensible | Show: action "Notify on-call: high problems" with severity ≥ High and the host group condition; explain the Disaster test from Part 5 |

[↑ Back to TOC](#table-of-contents)

## Module 07: Users and security

Source: [Module 07 › Checkpoint](../../modules/07-users-security/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Explains why `operator1` sees `zbx-target-b` and can acknowledge | Explain: the user group grants Read on the host group (on what); the role grants the actions (what may be done) |
| Permissions proven through the API | Show: `host.get` as `operator1` returns only the three targets; `hostgroup.get` as `operator1` and `host.get` as `viewer1` return `No permissions to call ...` |
| A token for a dedicated user with minimal methods | Show: token "operator1 report script" in *Users → API tokens* with an expiry and *Last accessed at* set; the role's *Allow list* |
| Can rotate the PSK of `zbx-target-c` | Explain or show the three steps (new secret `zbx-target-c-psk`, `systemctl --user restart zbx-target-c.service`, new value in the host's *Encryption* tab), then `zabbix_get` with the PSK returning `8.0.0` again |
| Knows the two maintenance types and when to use trigger maintenance | Explain: with versus without data collection; Show: maintenance "Course patch window" going from *Upcoming* to *Active* |

[↑ Back to TOC](#table-of-contents)

## Module 08: Discovery, LLD and API

Source: [Module 08 › Checkpoint](../../modules/08-discovery-lld-api/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Explains network discovery versus autoregistration | Explain, using the "Lab subnet agents" rule (found target-a and target-b, not target-c) |
| Reads raw LLD JSON and writes a filter | Show: the `vfs.fs.discovery` JSON, the "Mounted filesystems" filters, and three discovered items (`/`, `/dev`, `/dev/shm`) |
| Onboarding script is a no-op on the second run | Show: the second run of `onboard.sh --apply` printing only `OK` lines |
| Updates an interface without `hostinterface.*` | Show: the `Method not found` response for `hostinterface.update`, then `host.update` with the same `interfaceid` and `dns` set to `zbx-target-a.dns.podman` |

[↑ Back to TOC](#table-of-contents)

## Module 09: Proxies and distributed monitoring

Source: [Module 09 › Checkpoint](../../modules/09-proxies-distributed-monitoring/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Explains why triggers still need the server | Explain: a proxy only collects and buffers; triggers, events, alerts and actions run on the server |
| Sets up a proxy group, including `local_address` | Show: *Administration → Proxy groups* with "Lab proxies" (`1m`, minimum `1`) and both proxies *Online*; `proxygroup.get` returns `"state":"3"` |
| Saw a failover and knows its rough duration | Show: `host.get` before and after stopping the assigned proxy, with `assigned_proxyid` changing after 1 to 3 minutes |
| Knows where proxy health items live in 8.0 and what to upgrade first | Show: `zabbix[proxy,...]` items on the `Zabbix server` host; explain server first, then proxies |

[↑ Back to TOC](#table-of-contents)

## Module 10: Performance and troubleshooting

Source: [Module 10 › Checkpoint](../../modules/10-performance-troubleshooting/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Names the five layers and their tools | Explain: container/service, network, server processes, item state, trigger logic, with one tool each |
| Finds busy % and queue in the frontend and the API | Show: the *Zabbix server health* dashboard and an API `history.get` or `item.get` for `zabbix[process,poller,avg,busy]` and `zabbix[queue]` |
| Explains why a lower interval can hurt | Show: the drill values (poller 100%, queue rising) and the values after the fix (about 20%, queue 0) |
| Tunes with a drop-in and proves it | Show: `50-tuning.conf` and `podman exec zbx-server printenv ZBX_STARTPOLLERS` printing `8` |
| Knows history versus trends and where retention is set | Explain: per-item *History* and *Trends*, and *Administration → Housekeeping*; hand in the troubleshooting note |

[↑ Back to TOC](#table-of-contents)

## Module 11: Backup, upgrade and operations

Source: [Module 11 › Checkpoint](../../modules/11-backup-upgrade-operations/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Lists what to back up besides the database | Explain: units, secrets' values, custom images, scripts, YAML exports, and how each is kept |
| Took, verified and restored a dump, with times | Show: the dump verification (`gzip-ok`, `-- Dump completed on …`), the trigger count check, the comparison table for `zabbix` and `zabbix_restore`, and the measured times |
| States RPO and RTO | Explain: the lab's measured values and what would make them smaller |
| Explains why a rollback loses data and how the script protects the rollback point | Show: `upgrade-lab.sh upgrade` refusing without a backup; the schema upgrade lines in the log; the rollback to `7.0.32` with `pre-upgrade-host` present |
| Names five 8.0 pre-upgrade checklist items | Explain: at least five, for example database version, `utf8mb4_bin`, removed macros, API *Allow lists*, `hostinterface.*` removal, template re-import |

[↑ Back to TOC](#table-of-contents)

## Module 12: Capstone

Source: [Module 12 › Checkpoint](../../modules/12-capstone/README.md)

| Checkpoint | Evidence the learner shows |
|---|---|
| Every required outcome has evidence and can be shown live | Show: the deliverables folder, mapped to outcomes 1 to 11; scored with the [capstone rubric](../../instructor/rubrics/capstone.md) |
| Explains each design decision and the rejected alternative | Explain, using the design note |
| Can rebuild from exports and restore from the dump | Show: the YAML exports and the restore comparison table |
| Describes what would change in production | Explain: escalation delays, retention, RPO/RTO, proxy sizing, access reviews |

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
