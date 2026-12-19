# Module 12: Capstone

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Capstone Brief](#capstone-brief)
  - [Scenario](#scenario)
  - [Target architecture](#target-architecture)
- [Required Outcomes](#required-outcomes)
- [Lab](#lab)
  - [Part 1: Plan before you click](#part-1-plan-before-you-click)
  - [Part 2: Hosts, proxy group and template](#part-2-hosts-proxy-group-and-template)
  - [Part 3: Triggers and the alert path](#part-3-triggers-and-the-alert-path)
  - [Part 4: Access model and automation](#part-4-access-model-and-automation)
  - [Part 5: Discovery](#part-5-discovery)
  - [Part 6: Operations proof](#part-6-operations-proof)
  - [Part 7: Failure demonstration](#part-7-failure-demonstration)
- [Optional Extensions](#optional-extensions)
- [Deliverables](#deliverables)
- [Evaluation Focus](#evaluation-focus)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Combine everything from modules 03 to 11 into one monitoring setup that another administrator could take over.
- Make design decisions on purpose and write down why: what to monitor, how to alert, who gets which access.
- Prove that the setup works, including failure, recovery, backup, restore and upgrade planning.
- Present the result so that a reviewer can reproduce it from your notes.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- Modules 00 to 11 completed, or the equivalent experience.
- The core lab installed and started with the proxies: `scripts/install.sh`, then `scripts/start.sh --with proxy`. `scripts/status.sh` shows every container up.
- Your notes from earlier modules: the troubleshooting note (module 10) and the runbook (module 11) are part of the deliverables.
- Plan on one to two days of work.

[↑ Back to TOC](#table-of-contents)

## Capstone Brief

### Scenario

You join a small company, "Riverbend Supplies", as its first monitoring engineer. They run a handful of Linux services and one branch site. Today there is no monitoring; outages are reported by customers. Management asks for:

- the services monitored, with alerts that people act on instead of ignore;
- the branch site monitored through a proxy group, so a single proxy failure doesn't blind you;
- on-call engineers who can acknowledge and work problems, and managers who can only look;
- a small automation that pulls the open problems for the morning stand-up;
- proof that monitoring itself can be backed up, restored and upgraded.

Map the scenario to the lab:

| Scenario | Lab |
|---|---|
| Head office services | `zbx-target-a`, `zbx-target-c`, monitored by the server |
| Branch site service | `zbx-target-b`, monitored by proxy group `Lab proxies` (`zbx-proxy-a`, `zbx-proxy-b`) |
| The monitoring server | Host `Zabbix server` (pod `zbx-core`) |
| Paging system | The webhook sink `zbx-webhook-sink`, payloads at `http://127.0.0.1:12209/` |
| Automation host | The toolbox: `scripts/toolbox.sh` |

[↑ Back to TOC](#table-of-contents)

### Target architecture

```mermaid
flowchart LR
    subgraph pod["pod zbx-core"]
        web["zbx-web :8080<br/>host 127.0.0.1:12200"]
        server["zbx-server"]
        db[("zbx-mariadb<br/>not published")]
        sink["zbx-webhook-sink :8090<br/>host 127.0.0.1:12209"]
    end
    subgraph group["Proxy group: Lab proxies"]
        pa["zbx-proxy-a"]
        pb["zbx-proxy-b"]
    end
    a["zbx-target-a<br/>head office"]
    c["zbx-target-c<br/>head office"]
    b["zbx-target-b<br/>branch"]
    tb["toolbox<br/>API token script"]
    server --> a
    server --> c
    pa -. "one of the two" .-> b
    pb -.-> b
    pa --> server
    pb --> server
    server --> db
    web --> db
    server -- "webhook action" --> sink
    tb -- "Bearer token" --> web
```

[↑ Back to TOC](#table-of-contents)

## Required Outcomes

Every outcome below is required to pass. The reviewer checks each one against your evidence (see [Deliverables](#deliverables)).

1. **Clean environment.** The lab runs from the repo's scripts and Quadlet units only. Anything you add runs as a Quadlet unit in the repo, uses host ports 12213 to 12220 only, and never publishes the database port.
2. **At least three monitored hosts**, all with fresh data, and at least **one monitored through the proxy group** `Lab proxies` (*Monitored by* = *Proxy group*).
3. **One reusable template** of your own, linked to at least two hosts, with its thresholds in **user macros** and at least one macro overridden on a host.
4. **At least three triggers across at least three severities**, readable without the expression, with **at least one trigger dependency** and at least one recovery expression or hysteresis.
5. **A webhook action** to the sink with **at least two escalation steps** (the second only if the problem is not acknowledged) and a **recovery operation**.
6. **Two roles beyond the defaults**: an **operator** role (can acknowledge and close problems) and a **read-only** role. API access is a deliberate decision for each: off, or limited with an *Allow list*, and written down why.
7. **An automation script that uses an API token**, not a password. The token belongs to a dedicated user, has an expiry date, and the script runs in the toolbox.
8. **At least one low-level discovery rule** that creates items and at least one trigger from prototypes.
9. **Backup and restore proof**: a verified dump and a restore into a scratch database with matching counts.
10. **An upgrade and rollback note** for the next upgrade of this setup, based on the module 11 rehearsal.
11. **A design note** of one to two pages that explains the decisions and trade-offs (see [Deliverables](#deliverables)).

[↑ Back to TOC](#table-of-contents)

## Lab

The parts below are a suggested order with hints, not a recipe. You decide names, thresholds and intervals, and justify them in the design note. Use names with a `Capstone` or `Riverbend` prefix so your objects are easy to find.

### Part 1: Plan before you click

1. Check the environment:

   ```bash
   scripts/status.sh
   scripts/toolbox.sh zapi apiinfo.version
   ```

2. Write a one-page plan first: host groups, the template and its macros, the triggers with severities, who is on call, which roles exist. It becomes the start of your design note.
3. Record a health baseline (module 10, Part 1) so you can show later that your setup didn't overload the server.

[↑ Back to TOC](#table-of-contents)

### Part 2: Hosts, proxy group and template

1. Create host groups for the scenario, for example `Riverbend/Head office` and `Riverbend/Branch`.
2. Set up the proxy group if module 09 didn't leave it in place: proxies `zbx-proxy-a` and `zbx-proxy-b` in group `Lab proxies` (see [labs/proxy/README.md](../../labs/proxy/README.md)).
3. Add the three target hosts. Put `zbx-target-b` behind the proxy group. Through the API that is:

   ```json
   {"monitored_by": 2, "proxy_groupid": "<id of Lab proxies>"}
   ```

   Check with `host.get` (`"output":["host","monitored_by","assigned_proxyid"]`): after about a minute `assigned_proxyid` names one of the two proxies.
4. Build your template (start from `Course Linux baseline` if you have it). Put every threshold in a macro, for example `{$RB.PROC.NUM.MAX}`, and override one on a host where the default doesn't fit.
5. Link the template to at least two hosts. Check *Monitoring → Latest data* for fresh values on every host.

[↑ Back to TOC](#table-of-contents)

### Part 3: Triggers and the alert path

1. Write at least three triggers in the template, across three severities, for example: agent unreachable (High), a resource threshold (Average), a slower trend (Warning). Make one depend on the unreachable trigger. Give one a recovery expression.
2. Configure the alert path (module 06): media type `Course webhook` to `http://127.0.0.1:8090/zabbix`, an on-call user with that media, and a trigger action in *Alerts → Actions → Trigger actions*:
   - step 1: notify the on-call user immediately;
   - step 2: after a delay, notify a second user or group, with the condition *Event is not acknowledged*;
   - a recovery operation that notifies the same recipients.
3. Keep the escalation delay short in the lab (for example 2 minutes) so you can demonstrate it, and say in the design note what you would use in production.

[↑ Back to TOC](#table-of-contents)

### Part 4: Access model and automation

1. Create user groups with host group permissions: on-call engineers read-write on your host groups, managers read-only.
2. Create the roles:
   - **Operator role** (type *User*): access to *Monitoring* and the problem actions it needs (acknowledge, change severity, close problems, add comments). API access as you decide.
   - **Read-only role** (type *User*): dashboards and problems only, no actions.
   In Zabbix 8.0 new roles start with **API access disabled**, and an empty *Allow list* denies every method. If a role needs the API, enable it and list the exact methods.
3. Create a dedicated user for automation (for example `rb-automation`) in the operator or a separate role, with *Manage API tokens* if it should manage its own tokens. Create an API token for it in *Users → API tokens* with an expiry date. Store the token in your password manager, not in a file in Git.
4. Write the stand-up script. A starting point that you extend (filter by your host groups, sort by severity, format the output):

   ```bash
   read -rsp 'API token: ' ZBX_TOKEN; export ZBX_TOKEN; echo
   scripts/toolbox.sh bash -s <<'EOF'
   set -euo pipefail
   zapi problem.get '{"output":["eventid","name","severity","clock"],"recent":false,"sortfield":["eventid"],"sortorder":"DESC"}' \
     | jq -r '.result[] | "\(.clock | tonumber | strftime("%Y-%m-%d %H:%M:%S")) UTC  sev=\(.severity)  \(.name)"'
   EOF
   unset ZBX_TOKEN
   ```

   `scripts/toolbox.sh` passes `ZBX_TOKEN` into the container, and `zapi` sends it as `Authorization: Bearer <token>`. Show that the script fails with a clear error once the token is disabled or expired.

[↑ Back to TOC](#table-of-contents)

### Part 5: Discovery

Add one low-level discovery rule to your template (module 08), for example file systems (`vfs.fs.discovery`) or network interfaces, with:

- a filter that keeps only what matters (for example skip pseudo file systems);
- at least one item prototype and one trigger prototype using LLD macros such as `{#FSNAME}`;
- a *Delete lost resources* setting you can defend.

Show the discovered items and the trigger in *Data collection → Hosts → Items* on a linked host.

[↑ Back to TOC](#table-of-contents)

### Part 6: Operations proof

1. Take and verify a dump of the core lab (module 11, Part 1). Export your template as YAML (module 11, Part 2).
2. Restore the dump into `zabbix_restore` and run the comparison query (module 11, Part 3). Keep the output; drop the scratch database afterwards.
3. Write the upgrade and rollback note for this setup: the next 8.0 patch release, and the next LTS. Use the module 11 checklists and the timings you measured in the rehearsal; list which of your objects the checklists affect (macros in messages, roles with API access, templates to re-import).
4. Update your runbook from module 11 with the capstone objects.

[↑ Back to TOC](#table-of-contents)

### Part 7: Failure demonstration

Show at least these, with screenshots or log output and UTC times in `yyyy-MM-dd HH:mm:ss`:

1. **Host failure with dependency**: stop a target (`systemctl --user stop zbx-target-a.service`). Only the parent problem alerts; the dependent trigger stays quiet. Start it again and show the recovery message in the sink.
2. **Escalation**: leave a problem unacknowledged until step 2 fires, then acknowledge another one before step 2 and show that it doesn't fire.
3. **Proxy failover**: stop the proxy assigned to `zbx-target-b` (`systemctl --user stop zbx-proxy-a.service` or `zbx-proxy-b.service`). After the failover period (about 2 to 3 minutes in the lab) the host is assigned to the other proxy and data continues. Start the proxy again.
4. **Read-only access**: log in as the manager user and show that acknowledging is not possible.

[↑ Back to TOC](#table-of-contents)

## Optional Extensions

Pick any if you have time. Each extension that adds a container does it the course way: a Quadlet unit in a folder you create, `labs/capstone/quadlet/`, named `zbx-cap-<name>.container`, with `Label=io.course-zabbix=true` and `Network=zbx-net.network`, the folder added to `LAB_QUADLET_SRCS` in `scripts/common.sh` so `scripts/install.sh` installs it and `scripts/uninstall.sh` removes it. Published ports use `PublishPort=127.0.0.1:<port>:<container port>` with a port from **12213 to 12220**; 12212 is taken by the upgrade rehearsal. Record each port you use in [docs/PORT_MAP.md](../../docs/PORT_MAP.md).

| Extension | Idea |
|---|---|
| Web scenario | A small web service in a container on 12213, monitored with a web scenario and a certificate or response-time trigger |
| SNMP | `scripts/start.sh --with snmptraps`, trap items and a trigger on a trap |
| JMX | `scripts/start.sh --with java` and a Java application to monitor |
| Service tree | *Services* with an SLA for the "Riverbend shop", built from your triggers' tags |
| Maintenance | A maintenance period for a planned change, with data collection kept, and proof that no alert was sent |
| Health alerting | Alert on the *Zabbix server health* triggers to a separate on-call group |
| Report | A weekly problem summary from your automation script, written to the `zbx-backup` volume |

[↑ Back to TOC](#table-of-contents)

## Deliverables

Hand in one folder (or one repository) containing:

| Deliverable | Content |
|---|---|
| Design note | One to two pages: scenario, host groups, template and macros, trigger list with severities and why, alert path and escalation timings, access model and API decisions, what you left out and why |
| Configuration export | YAML exports of your template(s), media type and hosts (module 11, Part 2) |
| Evidence | Screenshots or command output for each required outcome and each failure demonstration, with UTC times in `yyyy-MM-dd HH:mm:ss` |
| Automation script | The script, without the token, plus a sample output |
| Backup and restore proof | Dump file name and verification output, the restore comparison table, the measured restore time |
| Upgrade and rollback note | Steps, checklist items that apply, expected downtime, rollback trigger and procedure |
| Runbook | From module 11, updated for the capstone |
| Troubleshooting note | At least one, in the module 10 format, from a real problem you hit during the capstone |
| Any extension units | Quadlet files and the updated `scripts/common.sh` and `docs/PORT_MAP.md`, if you added containers |

No passwords, tokens or secret values in any deliverable.

[↑ Back to TOC](#table-of-contents)

## Evaluation Focus

The instructor scores the capstone with the [capstone rubric](../../instructor/rubrics/capstone.md). It looks at these areas; the outcome numbers refer to [Required Outcomes](#required-outcomes):

| Area | Outcomes | What a strong submission shows |
|---|---|---|
| Environment | 1, 2 | Starts cleanly from the scripts; nothing outside the Quadlet setup; proxy group working |
| Monitoring design | 2, 3, 4, 8 | Items tied to real concerns; template reuse with macros; triggers people can act on; discovery with a sensible filter |
| Alerting | 4, 5 | End-to-end alert, escalation and recovery demonstrated; severities and delays justified |
| Security and access | 6, 7 | Least privilege on purpose; API access a decision, not a default; token with expiry, never in files |
| Operations | 9, 10 | Backup verified and restored; upgrade plan uses the 8.0 checklists; runbook a colleague could follow |
| Communication | 11 | Design note explains trade-offs honestly; a reviewer can reproduce the result from the deliverables |

[↑ Back to TOC](#table-of-contents)

## Expected Result

- All eleven required outcomes are met and each has evidence.
- The failure demonstrations show alerting, dependency, escalation, recovery, proxy failover and read-only access working as designed.
- The server's health is still close to the baseline from Part 1: no growing queue, no saturated process type.
- A reviewer who reads the design note and the runbook understands what was built and why, and could run it.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Proxy-group host has no data | `host.get` with `assigned_proxyid`; *Administration → Proxies* shows both proxies online? | Start the proxies (`scripts/start.sh --with proxy`); check that each proxy's *Address for active agents* is set |
| Failover takes longer than expected | Proxy group *Failover period*, and the time the server needs to mark the proxy offline | Expect about 2 to 3 minutes in the lab; don't shorten it below what your network can sustain |
| No message in the sink | Media type enabled? User has the media and permission on the host group? *Reports → Action log* | Fix the media type or the user's permissions (module 06) |
| Escalation step 2 never fires | Step condition and delay; the problem was acknowledged? | Check the *Event is not acknowledged* condition and the step duration |
| API script returns `Not authorized` | Token enabled and not expired? Role has API access, and the method in its Allow list? | Enable API access for the role and list `problem.get` (and any other method you call) |
| Read-only user can still acknowledge | Role's *Actions* section | Remove the problem actions from the read-only role |
| LLD creates nothing | *Data collection → Hosts → Discovery*: the rule's *Info* column and last check | Fix the key or the filter; run *Execute now* on the rule |
| Health baseline got worse | Health dashboard, *Administration → Queue → Queue details* | Find the items you added with short intervals (module 10) and relax them |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- Every required outcome has evidence, and you can show it live.
- You can explain each design decision and the alternative you rejected.
- You can rebuild the configuration from your exports and restore the database from your dump.
- You can describe what would change for a production deployment of the same design.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Which of your triggers would you remove first if on-call complained about noise, and why?
2. Why is `zbx-target-b` monitored through a proxy group rather than one proxy, and what does that cost?
3. What can your operator role do through the API, and what would go wrong if its Allow list were `*`?
4. What happens to your stand-up script when the token expires, and who notices?
5. Your restore drill took a few seconds. What would make it take hours in production, and how does that change your RTO?
6. Which items on the 8.0 upgrade checklist affect your setup, and why?
7. What would you monitor next, with one more week?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Templates and template groups](https://www.zabbix.com/documentation/8.0/en/manual/config/templates)
- [Zabbix 8.0: User macros](https://www.zabbix.com/documentation/8.0/en/manual/config/macros/user_macros)
- [Zabbix 8.0: Trigger dependencies](https://www.zabbix.com/documentation/8.0/en/manual/config/triggers/best_practices/dependencies)
- [Zabbix 8.0: Escalations](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/action/escalations)
- [Zabbix 8.0: Webhook media type](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/media/webhook)
- [Zabbix 8.0: User roles](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/users/user_roles)
- [Zabbix 8.0: API tokens](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/users/api_tokens)
- [Zabbix 8.0: API](https://www.zabbix.com/documentation/8.0/en/manual/api)
- [Zabbix 8.0: Low-level discovery](https://www.zabbix.com/documentation/8.0/en/manual/discovery/low_level_discovery)
- [Zabbix 8.0: Proxy](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy) and [Proxy groups](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/administration/proxy_groups)
- [Zabbix 8.0: Maintenance](https://www.zabbix.com/documentation/8.0/en/manual/maintenance)
- [Capstone rubric](../../instructor/rubrics/capstone.md)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
