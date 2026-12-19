# Capstone Rubric

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [How to score](#how-to-score)
  - [Levels and points](#levels-and-points)
  - [Pass mark](#pass-mark)
  - [Automatic findings](#automatic-findings)
- [Weights and evaluation areas](#weights-and-evaluation-areas)
- [Outcome criteria](#outcome-criteria)
  - [1. Clean environment](#1-clean-environment)
  - [2. Monitored hosts and proxy group](#2-monitored-hosts-and-proxy-group)
  - [3. Reusable template with macros](#3-reusable-template-with-macros)
  - [4. Triggers, severities, dependency and recovery](#4-triggers-severities-dependency-and-recovery)
  - [5. Webhook action with escalation and recovery](#5-webhook-action-with-escalation-and-recovery)
  - [6. Operator and read-only roles](#6-operator-and-read-only-roles)
  - [7. Automation with an API token](#7-automation-with-an-api-token)
  - [8. Low-level discovery](#8-low-level-discovery)
  - [9. Backup and restore proof](#9-backup-and-restore-proof)
  - [10. Upgrade and rollback note](#10-upgrade-and-rollback-note)
  - [11. Design note](#11-design-note)
- [Score sheet](#score-sheet)
- [Review questions for the debrief](#review-questions-for-the-debrief)

## How to score

This rubric scores the capstone in [Module 12](../../modules/12-capstone/README.md). It has one row per **Required Outcome** (1 to 11), and each outcome belongs to one or more **Evaluation Focus** areas of the module. Score each outcome against the evidence the learner hands in (see the module's *Deliverables*), and ask for a live demonstration where the evidence is unclear.

[↑ Back to TOC](#table-of-contents)

### Levels and points

| Level | Meaning | Points |
|---|---|---|
| **Exceeds** | Meets every criterion, and the evidence shows extra judgement: a justified choice, a tested edge case, or something a colleague could reuse as is | 100% of the outcome's weight |
| **Meets** | Every criterion in the *Meets* column is shown with evidence | 80% of the weight |
| **Partial** | Some criteria are shown, or the evidence is incomplete or doesn't match the claim | 40% of the weight |
| **Missing** | Not done, or no evidence | 0 |

Round each outcome's points to one decimal and add them up. The total is out of 100.

[↑ Back to TOC](#table-of-contents)

### Pass mark

The module requires every outcome to pass. So the capstone passes only when **both** hold:

1. Every one of the eleven outcomes is at **Meets** or **Exceeds**.
2. The total is **at least 80 out of 100** (this follows from rule 1 and is the pass mark to record).

A total of 92 or more, with at least four outcomes at Exceeds, may be recorded as *pass with distinction*.

A learner who doesn't pass gets the list of outcomes below Meets and resubmits only those.

[↑ Back to TOC](#table-of-contents)

### Automatic findings

These cap an outcome regardless of other evidence:

| Finding | Effect |
|---|---|
| A password, API token, PSK value or other secret in any deliverable or in Git | Outcome 7 at most **Partial** until the secret is removed and the token or password is replaced |
| The database port published, a bind mount, a container started outside Quadlet, or a port outside 12213 to 12220 | Outcome 1 at most **Partial** |
| An extension added without updating `scripts/common.sh` and [docs/PORT_MAP.md](../../docs/PORT_MAP.md) | Outcome 1 at most **Partial** |
| Times in evidence not in UTC `yyyy-MM-dd HH:mm:ss` | No cap; ask for a corrected copy before scoring |

[↑ Back to TOC](#table-of-contents)

## Weights and evaluation areas

| # | Outcome | Weight | Evaluation Focus area |
|---|---|---|---|
| 1 | Clean environment | 7 | Environment |
| 2 | At least three hosts, one through the proxy group | 9 | Environment, Monitoring design |
| 3 | Reusable template with macros and a host override | 9 | Monitoring design |
| 4 | Triggers across three severities, a dependency, recovery or hysteresis | 10 | Monitoring design, Alerting |
| 5 | Webhook action with two escalation steps and recovery | 10 | Alerting |
| 6 | Operator and read-only roles, deliberate API access | 9 | Security and access |
| 7 | Automation script with an API token | 9 | Security and access |
| 8 | Low-level discovery rule with prototypes | 8 | Monitoring design |
| 9 | Backup and restore proof | 10 | Operations |
| 10 | Upgrade and rollback note | 8 | Operations |
| 11 | Design note | 11 | Communication |
| | **Total** | **100** | |

Weight per area (an outcome in two areas counts in both): Environment 16, Monitoring design 36, Alerting 20, Security and access 18, Operations 18, Communication 11.

[↑ Back to TOC](#table-of-contents)

## Outcome criteria

The *Meets* column restates the module's requirement. *Exceeds* lists what a strong submission adds, taken from the module's *Evaluation Focus* and *Expected Result*. *Partial* lists the usual shortfalls.

[↑ Back to TOC](#table-of-contents)

### 1. Clean environment

| Exceeds | Meets | Partial |
|---|---|---|
| Starts from scratch with `scripts/install.sh` and `scripts/start.sh --with proxy` in front of the reviewer. Server health is still close to the Part 1 baseline (no growing queue, no saturated process type). Any extension follows the course pattern in `labs/capstone/quadlet/` with `Label=io.course-zabbix=true` | The lab runs from the repo's scripts and Quadlet units only. Anything added is a Quadlet unit in the repo, uses host ports 12213 to 12220 only (12212 belongs to the upgrade rehearsal) and never publishes the database port. `scripts/status.sh` shows every container up | Something was started by hand, a port outside the range, or no evidence that the stack starts from the scripts |

[↑ Back to TOC](#table-of-contents)

### 2. Monitored hosts and proxy group

| Exceeds | Meets | Partial |
|---|---|---|
| The proxy failover demonstration (Part 7.3) shows `assigned_proxyid` moving to the other proxy and data continuing, with times. Proxy health items sit on the `Zabbix server` host | At least three hosts with fresh data in *Monitoring → Latest data*. `zbx-target-b` has *Monitored by* = *Proxy group* `Lab proxies`; `host.get` shows `monitored_by` 2 and an `assigned_proxyid` | Fewer than three hosts, stale data, or the branch host on a single proxy instead of the group |

[↑ Back to TOC](#table-of-contents)

### 3. Reusable template with macros

| Exceeds | Meets | Partial |
|---|---|---|
| Every threshold is a macro with a prefix (for example `{$RB.PROC.NUM.MAX}`). The override is justified in the design note. The template is exported as YAML and could be imported elsewhere | One template of the learner's own, linked to at least two hosts, thresholds in user macros, at least one macro overridden on a host (visible in *Inherited and host macros*) | Thresholds hard-coded in expressions, template linked to one host, or no override |

[↑ Back to TOC](#table-of-contents)

### 4. Triggers, severities, dependency and recovery

| Exceeds | Meets | Partial |
|---|---|---|
| Severities are justified by impact. The dependency demonstration (Part 7.1) shows only the parent problem alerting and the recovery in the sink. The hysteresis band is explained with numbers | At least three triggers across at least three severities, readable without the expression, at least one trigger dependency, and at least one recovery expression or hysteresis | Fewer severities, names that need the expression to understand, or the dependency or recovery logic missing |

[↑ Back to TOC](#table-of-contents)

### 5. Webhook action with escalation and recovery

| Exceeds | Meets | Partial |
|---|---|---|
| The escalation demonstration (Part 7.2) shows step 2 firing for an unacknowledged problem and not firing for an acknowledged one. Lab and production delays are both given and justified | A trigger action using the `Course webhook` media type to `http://127.0.0.1:8090/zabbix`, at least two escalation steps (the second with *Event is not acknowledged*) and a recovery operation. Payloads visible at `http://127.0.0.1:12209/` | Only one step, no acknowledgement condition, no recovery operation, or no evidence in the sink or *Reports → Action log* |

[↑ Back to TOC](#table-of-contents)

### 6. Operator and read-only roles

| Exceeds | Meets | Partial |
|---|---|---|
| API access per role follows least privilege with the exact methods listed, and the learner explains what would go wrong with `*`. User groups give the on-call group read-write and managers read-only on the learner's host groups | Two roles beyond the defaults: an operator role (type *User*, can acknowledge and close problems) and a read-only role (dashboards and problems, no actions). API access is a deliberate decision for each: off, or an *Allow list*, written down. The read-only demonstration (Part 7.4) shows that acknowledging isn't possible | A default role reused, the read-only user still able to act, or API access left without a written decision |

[↑ Back to TOC](#table-of-contents)

### 7. Automation with an API token

| Exceeds | Meets | Partial |
|---|---|---|
| The script filters by the learner's host groups, sorts by severity and prints UTC times. It fails with a clear error when the token is disabled or expired, and the learner says who would notice | A script that uses an API token, not a password. The token belongs to a dedicated user (for example `rb-automation`), has an expiry date, and the script runs in the toolbox (`scripts/toolbox.sh`, sent as `Authorization: Bearer`). The script is handed in without the token, plus a sample output | Uses `Admin` or a password, a token without expiry, or runs outside the toolbox |

[↑ Back to TOC](#table-of-contents)

### 8. Low-level discovery

| Exceeds | Meets | Partial |
|---|---|---|
| The filter is checked against the raw LLD JSON. The *Delete lost resources* setting is defended. An override or nested rule is used where it helps | At least one LLD rule that creates items and at least one trigger from prototypes using LLD macros such as `{#FSNAME}`, with a filter. Discovered items and the trigger visible on a linked host | Rule creates items but no trigger, no filter, or nothing discovered |

[↑ Back to TOC](#table-of-contents)

### 9. Backup and restore proof

| Exceeds | Meets | Partial |
|---|---|---|
| The measured restore time feeds an RPO and RTO in the runbook. The learner explains what would make a production restore take hours and how that changes the RTO | A verified dump (file name, `gzip-ok` and the `-- Dump completed on …` line), a restore into `zabbix_restore` with the comparison table showing matching `dbversion` and counts, and the measured restore time | Dump not verified, restore not done, or counts that don't match without explanation |

[↑ Back to TOC](#table-of-contents)

### 10. Upgrade and rollback note

| Exceeds | Meets | Partial |
|---|---|---|
| Lists which of the learner's own objects the 8.0 checklists affect (macros in messages, roles with API access, templates to re-import) and uses the timings measured in the module 11 rehearsal | A note for the next 8.0 patch release and the next LTS: steps, checklist items that apply, expected downtime, rollback trigger and procedure (restore the recorded pre-upgrade dump) | Generic steps with no rollback, or no reference to the 8.0 checklists |

[↑ Back to TOC](#table-of-contents)

### 11. Design note

| Exceeds | Meets | Partial |
|---|---|---|
| Explains trade-offs honestly, including rejected alternatives and what changes in production. A reviewer can reproduce the result from the note, the runbook and the exports alone | One to two pages covering the scenario, host groups, template and macros, triggers with severities and why, alert path and escalation timings, access model and API decisions, and what was left out and why. The runbook (module 11) and a troubleshooting note (module 10 format) are included | Missing sections, longer than two pages without reason, or decisions stated without reasons |

[↑ Back to TOC](#table-of-contents)

## Score sheet

Copy this table for each learner. Points = weight × 1.0 (Exceeds), 0.8 (Meets), 0.4 (Partial) or 0 (Missing).

| # | Outcome | Weight | Level | Points | Evidence reference |
|---|---|---|---|---|---|
| 1 | Clean environment | 7 | | | |
| 2 | Hosts and proxy group | 9 | | | |
| 3 | Template with macros | 9 | | | |
| 4 | Triggers | 10 | | | |
| 5 | Webhook action | 10 | | | |
| 6 | Roles | 9 | | | |
| 7 | API token automation | 9 | | | |
| 8 | Low-level discovery | 8 | | | |
| 9 | Backup and restore | 10 | | | |
| 10 | Upgrade and rollback note | 8 | | | |
| 11 | Design note | 11 | | | |
| | **Total** | **100** | | | |

Result: **Pass** (all outcomes Meets or Exceeds, total ≥ 80) / **Resubmit** (list the outcomes). Reviewer and date (`yyyy-MM-dd`):

[↑ Back to TOC](#table-of-contents)

## Review questions for the debrief

Use the module's review questions in the debrief. Strong answers:

1. **Trigger to remove first:** names a specific trigger that isn't actionable, urgent and owned, and says where its signal goes instead (dashboard or report).
2. **Proxy group, not one proxy:** a single proxy failure doesn't blind the branch. The cost is a second proxy to run, agents that must allow every proxy in `Server=`, and same-version upgrades for failover.
3. **Operator role through the API:** lists the exact methods; with `*` the role could call every method its permissions allow, including writes the script never needs.
4. **Expired token:** the script fails with `Not authorized`. A named owner, a reminder before the expiry date, or a check on *Last accessed at*.
5. **Restore in production:** years of history and large tables make the restore take hours. The RTO must include that, or the design needs replication or snapshots.
6. **8.0 checklist items:** removed macros in their messages, roles with API access and *Allow lists*, templates to re-import, `utf8mb4_bin`, `hostinterface.*` in scripts.
7. **Next week:** a concrete next signal tied to a real concern, with a severity and an owner.

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
