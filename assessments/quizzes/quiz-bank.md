# Quiz Bank

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [How to use this bank](#how-to-use-this-bank)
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
- [Question counts](#question-counts)

## How to use this bank

- Each module has 6 to 10 questions. **MC** marks multiple choice (one correct option), **SA** marks short answer (one to three sentences).
- The answer key for each module sits in a collapsed *Answer key* block below its questions. Every answer names the module section it comes from, written as *Module NN › Section › Subsection*.
- The questions follow the course as written for Zabbix 8.0 LTS on MariaDB 11.8 LTS in rootless Podman with Quadlet. If a module changes, update the matching questions in the same change.
- Use a module's questions after its lab, or mix several modules for a review session. For short answers, accept other wording when it contains the key point given in the key.

[↑ Back to TOC](#table-of-contents)

## Module 00: Foundations

Source: [Module 00](../../modules/00-foundations/README.md)

1. **MC.** Which host ports does the core lab publish?
   a) 12200, 12202, 12203, 12209  b) 12200, 12202, 12209  c) 12200, 3306, 12209  d) 10050 and 10051
2. **SA.** Port 12203 used to be in the port map. Why is it retired, and how do you look inside the database now?
3. **MC.** `podman info --format '{{.Host.Security.Rootless}}'` must print:
   a) `1`  b) `rootless`  c) `true`  d) your user name
4. **MC.** Which `systemctl --user status` state is acceptable for the course?
   a) only `running`  b) `running`, or `degraded` as long as it is not `offline`  c) `offline`  d) any state
5. **SA.** What does `loginctl enable-linger "$USER"` change for your user services, and how do you confirm it?
6. **SA.** What is the operational risk of changing a lab port ad hoc, and what do you do if you really must change one?
7. **SA.** `Rootless` prints `false`. What is the likely cause and the fix?

<details>
<summary>Answer key: Module 00</summary>

1. **b.** Web on 12200, server trapper 10051 on 12202, webhook sink on 12209. *Module 00 › Lesson › Ports overview*
2. The database is never published. To inspect it, use `scripts/toolbox.sh`, which runs a client container inside the pod. *Module 00 › Lesson › Ports overview*
3. **c.** *Module 00 › Lab, step 1*
4. **b.** *Module 00 › Lab, step 3*
5. User services start at boot and keep running after you log out. `loginctl show-user "$USER" --property=Linger` must show `Linger=yes`. *Module 00 › Lab, step 4*
6. Later modules assume the port map, so an ad hoc change breaks them. If a change is unavoidable, change `scripts/common.sh` and the Quadlet units together and write it in the runbook. *Module 00 › Lesson › Ports overview*
7. Podman ran as root or through an elevated command. Run it as your normal user and never run Podman as root. *Module 00 › Troubleshooting*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 01: Monitoring fundamentals

Source: [Module 01](../../modules/01-monitoring-fundamentals/README.md)

1. **SA.** Define a metric, an event and a problem, and say which Zabbix object produces each.
2. **MC.** "Database connection pool at 100%" is best classed as a:
   a) symptom  b) cause  c) business impact  d) noise
3. **SA.** State the one-line rule every notification must pass. What do you do with something that fails it?
4. **MC.** A 99.5% SLO over 30 days leaves an error budget of roughly:
   a) 43 minutes  b) 216 minutes  c) 432 minutes  d) 7 hours
5. **MC.** A 99.9% SLO over 30 days allows how many minutes of full outage?
   a) 4.3  b) 21.6  c) 43.2  d) 216
6. **MC.** Which Zabbix functions support alerting on where a metric is heading rather than where it is?
   a) `baselinewma` and `baselinedev`  b) `forecast` and `timeleft`  c) `last` and `min`  d) `nodata` and `count`
7. **SA.** Why is a trigger on a five-minute average better than one on `last()` for most resource metrics?
8. **MC.** Which of these is **not** a Zabbix trigger severity?
   a) Information  b) Average  c) Critical  d) Disaster

<details>
<summary>Answer key: Module 01</summary>

1. A metric is a value sampled over time, collected by **items**. An event is something that happened at an instant, for example a trigger changing from OK to PROBLEM. A problem is a condition that is wrong now: an unresolved PROBLEM event. **Triggers** evaluate metrics, and their state changes create events. *Module 01 › Lesson › Metrics, events and problems*
2. **b.** The worked example lists it as a cause: put it on a dashboard and raise a warning if it persists. *Module 01 › Lesson › Symptoms versus causes*
3. Every notification must be **actionable, urgent and owned**. If it fails one of these, make it a dashboard item, a daily report or a ticket. *Module 01 › Lesson › Alert fatigue and anti-patterns*
4. **b.** 0.5% of 43 200 minutes. *Module 01 › Lesson › SLIs, SLOs and what users feel*
5. **c.** *Module 01 › Review Questions, question 5*
6. **b.** `baselinewma` and `baselinedev` compare against normal for the time of week. *Module 01 › Lesson › Thresholds, baselines and trends*
7. A single sample can be a spike. A time window, with hysteresis where needed, stops flapping and avoids paging on a blip. *Module 01 › Lesson › Thresholds, baselines and trends; Alert fatigue and anti-patterns*
8. **c.** The severities are Information, Warning, Average, High and Disaster. *Module 01 › Lab*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 02: Zabbix architecture

Source: [Module 02](../../modules/02-zabbix-architecture/README.md)

1. **MC.** On which ports do the agent and the server listen?
   a) agent 10051, server 10050  b) agent 10050, server 10051  c) both 10050  d) agent 8080, server 10051
2. **SA.** An active agent gets no items. Which setting must match, and where?
3. **MC.** Which server process writes values to the database and recalculates the triggers that use them?
   a) trapper  b) history syncer  c) escalator  d) housekeeper
4. **MC.** Which server process type is new in 8.0?
   a) CEP manager and workers  b) asynchronous pollers  c) timer  d) alerters
5. **SA.** Give two reasons to prefer active checks for a laptop or a host behind NAT.
6. **MC.** Which 8.0 feature targets large volumes of history data?
   a) the MCP server  b) ClickHouse history storage  c) the Scatter plot widget  d) the mobile adapter
7. **SA.** `podman port --all` lists the published ports of the lab. Which ports should appear, and which port must not?
8. **SA.** A process type shows 100% busy. Which internal item tells you this, and what is the usual fix?

<details>
<summary>Answer key: Module 02</summary>

1. **b.** *Module 02 › Lesson › The components*
2. The host name the agent sends must match the frontend *Host name* exactly. *Module 02 › Lesson › Passive versus active checks*
3. **b.** Alerts are sent by alert manager and alerters. *Module 02 › Lesson › Server processes*
4. **a.** Asynchronous pollers arrived in 7.0. *Module 02 › Lesson › Server processes*
5. Any two: the agent opens the connection, so it works through NAT and strict inbound firewalls; it buffers values when the server is unreachable; it scales better because the server doesn't poll. *Module 02 › Lesson › Passive versus active checks*
6. **b.** *Module 02 › Lesson › New in 8.0, conceptually*
7. Only 12200, 12202 and 12209. The database port (3306) must not appear. *Module 02 › Lab*
8. `zabbix[process,<type>,avg,busy]`. Add more processes of that type (the matching `Start*` parameter) or reduce the load. *Module 02 › Lesson › Server processes; Troubleshooting*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 03: Lab environment

Source: [Module 03](../../modules/03-lab-environment/README.md)

1. **SA.** Where does `scripts/install.sh` put the Quadlet units, and what must run before systemd sees them?
2. **MC.** Which systemd user service does the unit `zbx-core.pod` generate?
   a) `zbx-core.service`  b) `zbx-core-pod.service`  c) `pod-zbx-core.service`  d) `zbx-core.pod.service`
3. **MC.** How many containers run in the `zbx-core` pod?
   a) 3  b) 4  c) 5  d) 8
4. **SA.** Put the debugging order for a failing lab in sequence: logs, item/trigger, unit, network, container.
5. **SA.** Where do the database passwords come from?
6. **MC.** Which command leaves the host as if the lab had never been there?
   a) `scripts/stop.sh`  b) `scripts/uninstall.sh`  c) `scripts/uninstall.sh --purge`  d) `scripts/uninstall.sh --purge --remove-quadlets`
7. **SA.** Why does the server create the schema only on the first start?
8. **SA.** A connection from the host to the database on 3306 fails. Is that a fault? Explain.
9. **MC.** What happens when you change the `Admin` password in *User settings → Profile*?
   a) nothing else changes  b) all of Admin's sessions are logged out  c) the API is disabled  d) the server restarts

<details>
<summary>Answer key: Module 03</summary>

1. Under `~/.config/containers/systemd/` (in the folder `course-zabbix/`), followed by `systemctl --user daemon-reload`. *Module 03 › Lesson › Quadlet and systemd user services*
2. **b.** *Module 03 › Lesson › Quadlet and systemd user services*
3. **c.** `zbx-mariadb`, `zbx-server`, `zbx-web`, `zbx-agent`, `zbx-webhook-sink`. The targets run outside the pod. *Module 03 › Expected Result*
4. Unit → container → logs → network → item/trigger. *Module 03 › Lesson › The debugging order*
5. From Podman secrets (`zbx-db-password`, `zbx-db-root-password`) created by `scripts/install.sh`. *Module 03 › Review Questions, question 5*
6. **d.** `--purge` removes volumes and secrets, and `--remove-quadlets` removes the unit files. *Module 03 › Lab › Part 4: Stop, start, restart and uninstall*
7. The server creates the schema only when it finds an empty database. After that the schema and data live in the named volume `zbx-mariadb-data` and survive restarts, so `** Database schema successfully created!` appears only on the first start. *Module 03 › Lab › Part 2: Verify the stack*
8. No. The database is never published, so this is expected. Use `scripts/toolbox.sh` instead. *Module 03 › Troubleshooting*
9. **b.** *Module 03 › Lab › Part 3: First login*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 04: Hosts, items and triggers

Source: [Module 04](../../modules/04-hosts-items-triggers/README.md)

1. **MC.** Which item shows the same value on all three target containers because it is host-wide?
   a) `proc.num[]`  b) `system.cpu.load[all,avg1]`  c) `agent.ping`  d) `vfs.fs.size[/,pused]`
2. **SA.** Why does the course use `nodata(/zbx-target-a/agent.ping,3m)=1` and not `last(...)=0` to detect an unreachable agent?
3. **SA.** The "Too many processes" trigger uses `min(/zbx-target-c/proc.num[],2m)>{$PROC.NUM.MAX}` with recovery `max(/zbx-target-c/proc.num[],2m)<={$PROC.NUM.MAX}-10`. With the macro at 20, the process count drops from 50 to 25. What state is the problem in, and why?
4. **MC.** In the proc.num fault lab, which command resolves the Warning on `zbx-target-c`?
   a) `podman restart zbx-agent`  b) `podman exec zbx-target-c pkill sleep`  c) `systemctl --user stop zbx-target-c.service`  d) `pkill -n sleep` once
5. **SA.** You stop `zbx-target-b`. Only one problem appears. Which one, and what makes the others stay quiet?
6. **MC.** The disk trigger expression is:
   a) `last(/h/vfs.fs.size[/,pused])>90`  b) `max(/h/vfs.fs.size[/,pused],10m)>90`  c) `min(/h/vfs.fs.size[/,pused],10m)>90`  d) `avg(/h/vfs.fs.size[/,pused],1h)>95`
7. **SA.** An active item gets no data although the host is green. Name the check and how long to wait after a fix.
8. **SA.** Why is there deliberately no CPU load trigger in this lab?

<details>
<summary>Answer key: Module 04</summary>

1. **b.** `proc.num[]` counts per container. *Module 04 › Lab › Part 2: Items; Troubleshooting*
2. `nodata()` fires when no value has arrived for the window. An unreachable agent sends no value at all, so `last()=0` would never become true. *Module 04 › Lesson › Triggers: from value to problem; Review Questions, question 4*
3. It is still open. 25 is not above 20, but the recovery expression needs ≤ 10, and it is only checked while the problem is open. This is hysteresis: no flapping inside the band. *Module 04 › Lesson › Hysteresis and dependencies; Lab › Part 4: Simulate failures*
4. **b.** `pkill -n sleep` (×18) only moves the count into the band, where the problem stays open. *Module 04 › Lab › Part 4: Simulate failures, failure 2*
5. "Agent on zbx-target-b is unreachable" (High). The other triggers depend on it, so they are suppressed, and the event shows a "Depends on" line. *Module 04 › Lab › Part 4: Simulate failures, failure 3*
6. **b.** *Module 04 › Lab › Part 3: Triggers*
7. The agent's host name must match the frontend *Host name* exactly. Active checks refresh about every 2 minutes. *Module 04 › Troubleshooting*
8. CPU load is host-wide in this container lab, the same on every target, so a per-target CPU alert would mislead. *Module 04 › Lab › Part 3: Triggers*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 05: Templates and dashboards

Source: [Module 05](../../modules/05-templates-dashboards/README.md)

1. **MC.** In what order does Zabbix resolve a user macro?
   a) global → template → host  b) host → linked templates (nearest first) → global  c) template → host → global  d) host → global → template
2. **SA.** `zbx-target-c` needs `{$PROC.NUM.MAX}` = 15 while the template says 20. Where do you set it, and where do you check which value applies?
3. **SA.** You upgrade Zabbix. Are your linked out-of-the-box templates upgraded too? What should you do?
4. **MC.** Why must template triggers use `/Course Linux baseline/...` in their expressions?
   a) for speed  b) a template trigger can only reference the template's own items  c) it is optional  d) to link the template to Zabbix server
5. **MC.** Which is new in 8.0 for dashboards?
   a) the Host card widget  b) the Item card widget  c) dashboard export/import and the Scatter plot widget  d) the Problems widget
6. **SA.** After the lab, what does the template "Course Linux baseline" contain (items, triggers, macros)?
7. **SA.** Why should you never edit an official template in place?
8. **SA.** What is the difference between the Operations dashboard and the Service overview dashboard?

<details>
<summary>Answer key: Module 05</summary>

1. **b.** *Module 05 › Lesson › Macros and overrides*
2. On the host's *Macros* tab. *Inherited and host macros* shows each value's source. *Module 05 › Lab › Part 2: Link and override*
3. No. Upgrades change the schema, not templates. Re-import templates deliberately, keep the YAML in version control, and don't edit official templates in place. *Module 05 › Lesson › Template lifecycle and upgrades*
4. **b.** An expression naming a host is rejected in a template. *Module 05 › Troubleshooting*
5. **c.** Host card came in 7.2 and Item card in 7.4. *Module 05 › Lesson › Dashboards and widgets*
6. 6 items, 4 triggers (including "Low memory on {HOST.NAME}", Warning) and 3 macros: `{$PROC.NUM.MAX}`=20, `{$DISK.PUSED.MAX}`=90, `{$MEM.PAVAILABLE.MIN}`=10. *Module 05 › Expected Result; Lab › Part 1: Build the template*
7. The next template import overwrites your edits. Keep changes in your own template or in host macro overrides. *Module 05 › Lesson › Template lifecycle and upgrades*
8. Operations shows what an operator works on: problems, host availability, top hosts and items, the host card. Service overview shows a manager the health of the "Course lab" service against the 99.5% SLO, with an SLA report. *Module 05 › Lab › Part 4: Operator dashboard; Part 5: Manager dashboard*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 06: Alerting and actions

Source: [Module 06](../../modules/06-alerting-actions/README.md)

1. **SA.** Name the chain from a trigger to a received message, object by object.
2. **MC.** Why does the webhook URL use `http://127.0.0.1:8090/zabbix`?
   a) 8090 is published on the host  b) server and sink share the `zbx-core` pod network  c) the sink runs on the host  d) webhooks can only call loopback
3. **MC.** Your message template uses `{TRIGGER.COMMENT}`. What do you use in 8.0?
   a) `{TRIGGER.NOTE}`  b) `{TRIGGER.DESCRIPTION}`  c) `{EVENT.COMMENT}`  d) nothing; it still works
4. **MC.** Which pair is a correct 8.0 replacement for a removed macro?
   a) `{HOSTNAME1}` → `{HOST.HOST1}`  b) `{IPADDRESS}` → `{HOST.DNS}`  c) `{USER.ALIAS}` → `{USER.NAME}`  d) `{TRIGGER.KEY}` → `{TRIGGER.EXPRESSION}`
5. **SA.** Does acknowledging a problem stop escalation? How does the lab make step 2 depend on acknowledgement?
6. **SA.** What is the difference between a media type and user media?
7. **SA.** In the lab, what does the sink receive after you acknowledge the problem, and who receives it?
8. **SA.** You change the action condition to severity ≥ Disaster and stop `zbx-target-a`. What happens, and why is that a useful test?
9. **SA.** The *Test* button fails on a media type whose parameters contain macros. Why, and what is the fix?

<details>
<summary>Answer key: Module 06</summary>

1. Trigger → action → operation → media type → user media. *Module 06 › Lesson › Triggers, actions and media*
2. **b.** *Module 06 › Lab › Part 1: Webhook media type; Review Questions, question 6*
3. **b.** *Module 06 › Lesson › Message content and macros*
4. **a.** The others are `{IPADDRESS}` → `{HOST.IP}`, `{USER.ALIAS}` → `{USER.USERNAME}` and `{TRIGGER.KEY}` → `{ITEM.KEY}`. *Module 06 › Lesson › Message content and macros*
5. No. Use the step condition *Event is not acknowledged* on step 2, which sends to Admin. *Module 06 › Lesson › Escalations and recovery; Lab › Part 3: Trigger action*
6. A media type defines how to send (here the "Course webhook" script and its parameters). User media binds a user to a media type with an address (`oncall`), a severity filter and active times. *Module 06 › Lesson › Triggers, actions and media; Lab › Part 2: Media for a user*
7. An update operation to oncall only. The user who made the update isn't notified, and update operations don't escalate. *Module 06 › Lesson › Escalations and recovery; Lab › Part 4: Fire and verify*
8. Nothing is sent. It proves the condition narrows scope as intended. *Module 06 › Lab › Part 5: Tune*
9. Unresolved macros make the test fail. Replace every macro with a sample value in the test form (keep `url`); the test then reports "Media type test successful" with `OK 200`. *Module 06 › Lab › Part 1: Webhook media type; Troubleshooting*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 07: Users and security

Source: [Module 07](../../modules/07-users-security/README.md)

1. **SA.** In the access model, what does the user group decide and what does the role decide?
2. **MC.** A user is in two groups: one gives Read-write on a host group, the other Deny. Result?
   a) Read-write  b) Read  c) Deny  d) depends on group order
3. **MC.** You create a new role in a fresh 8.0 installation. What is its API access by default?
   a) enabled, all methods  b) enabled, read-only methods  c) disabled  d) enabled with an empty Deny list
4. **SA.** A role has API access enabled in *Allow list* mode with an empty list. What can a user call?
5. **MC.** How does a script send an API token in 8.0?
   a) `"auth"` in the JSON body  b) `Authorization: Bearer <token>` header  c) a query string  d) a cookie
6. **SA.** Give three reasons to use an API token instead of a user's password in a script.
7. **SA.** For PSK encryption, which part is secret, how long should it be, and how does the lab deliver it to the agent?
8. **MC.** What does the trigger and event-name maintenance added in 8.0 require?
   a) No data collection  b) With data collection  c) a proxy  d) Super admin
9. **MC.** A maintenance period has been saved and starts later. Which state does 8.0 show?
   a) Approaching  b) Pending  c) Upcoming  d) Scheduled
10. **SA.** What does a Secret text macro protect, and what doesn't it?

<details>
<summary>Answer key: Module 07</summary>

1. The user group decides **on what**: host and template permissions, frontend access, MFA, and in 8.0 the proxy access list. The role decides **what the user may do**: user type, UI elements, actions and API methods. *Module 07 › Lesson › The access model: user, group, role*
2. **c.** Deny always wins. Otherwise the most permissive grant wins. *Module 07 › Lesson › The access model: user, group, role*
3. **c.** Only Super admin has it on a fresh install. *Module 07 › Lesson › User roles and API access in 8.0*
4. Nothing except `apiinfo.version` and `user.login`, which are never filtered. *Module 07 › Lesson › User roles and API access in 8.0*
5. **b.** *Module 07 › Lesson › API tokens*
6. Any three: the password isn't stored in the script, and it is the same secret that opens the frontend; no new session and *Login* audit entry on every run; changing a password doesn't break every script; the token carries only its user's role and group rights; it can have an expiry and be disabled, regenerated or deleted on its own; *Users → API tokens* shows when it was last used. *Module 07 › Lesson › API tokens*
7. The PSK value is secret; the identity is not. Use at least 32 hex characters, ideally 64. The lab stores it as Podman secret `zbx-target-c-psk`, mounted by a drop-in at `/run/secrets/zbx-target-c.psk` (mode 0400). *Module 07 › Lesson › Encrypting agent traffic with PSK; Lab › Part 6: PSK encryption for zbx-target-c*
8. **b.** *Module 07 › Lesson › Maintenance windows*
9. **c.** 8.0 renamed *Approaching* to *Upcoming*. *Module 07 › Lesson › Maintenance windows*
10. The API doesn't return its value, and the frontend masks it. It doesn't stop someone who can edit items from leaking it, and it must not be used in trigger expressions. *Module 07 › Lesson › Secret macros*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 08: Discovery, LLD and API

Source: [Module 08](../../modules/08-discovery-lld-api/README.md)

1. **SA.** What is the difference between network discovery, autoregistration and low-level discovery?
2. **SA.** The discovery action created `zbx-target-a_2`. Why the `_2` suffix?
3. **MC.** Why doesn't the network discovery rule find `zbx-target-c`?
   a) it has no DNS name  b) its agent requires PSK and the discovery check is unencrypted  c) it is outside 10.89.120.0/24  d) it is in maintenance
4. **MC.** You call `hostinterface.update` on 8.0. What happens?
   a) it works  b) `Method not found` / `Incorrect method "hostinterface.update"`  c) `No permissions`  d) it is silently ignored
5. **SA.** How do you change a host's interface in 8.0 without losing its identity?
6. **MC.** A script sends `"auth":"<session>"` in the request body. The 8.0 response is:
   a) success  b) `Invalid parameter "/": unexpected parameter "auth".`  c) `Not authorized`  d) `Session terminated`
7. **SA.** What does nested LLD in 8.0 allow that earlier versions didn't?
8. **SA.** What is the difference between an LLD filter and an LLD override?
9. **MC.** You call `host.update` with a `templates` list. What happens to templates not in the list?
   a) nothing  b) they are unlinked  c) they are linked twice  d) error
10. **SA.** How do you prove that the onboarding script is idempotent?

<details>
<summary>Answer key: Module 08</summary>

1. Network discovery scans address ranges from the server or a proxy. Autoregistration lets active agents announce themselves. LLD finds entities on a host (file systems, interfaces) and creates items and triggers from prototypes. *Module 08 › Lesson › Three kinds of discovery*
2. Discovery actions match by IP. The existing host uses a DNS interface, so the action creates a new host and appends `_2`. *Module 08 › Lesson › Network discovery and discovery actions; Lab › Part 2: A careful discovery action*
3. **b.** *Module 08 › Lab › Part 1: Network discovery rule; Review Questions, question 2*
4. **b.** The `hostinterface.*` methods were removed in 8.0. *Module 08 › Lesson › What changed in the 8.0 API; Lab › Part 7: Change an interface and link a template*
5. Send the full `interfaces` array in `host.update`, keeping the existing `interfaceid`. *Module 08 › Lab › Part 7: Change an interface and link a template*
6. **b.** Use `Authorization: Bearer`. *Module 08 › Lab › Part 5: Raw API calls with curl*
7. A nested discovery rule (discovery prototype) can use the parent's LLD macros in its JSONPath. *Module 08 › Lesson › Nested LLD, host prototypes and the Host Wizard*
8. A filter decides which discovered entities are kept at all. An override changes how matching prototypes are created, for example a shorter history or no trigger for tmpfs. Rules can *Continue* or *Stop*. *Module 08 › Lesson › Low-level discovery; Lab › Part 4: An LLD override*
9. **b.** The list replaces the linked templates. Use `host.massadd` to add, and `templates_clear` to unlink and remove items. *Module 08 › Lab › Part 7: Change an interface and link a template*
10. Run it a second time: every line reports `OK` and nothing is created or fixed. *Module 08 › Lab › Part 6: Idempotent bulk onboarding*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 09: Proxies and distributed monitoring

Source: [Module 09](../../modules/09-proxies-distributed-monitoring/README.md)

1. **SA.** Name three things a proxy never does.
2. **MC.** When is a passive proxy the right choice?
   a) always  b) when the proxy's network must not open outbound connections  c) for remote sites behind NAT  d) for proxy groups only
3. **SA.** What do a proxy group's *Failover period* and *Minimum number of proxies* control, and what are their defaults?
4. **MC.** A proxy belongs to a group. What about `local_address`?
   a) must be empty  b) is required  c) is optional  d) must be 127.0.0.1
5. **SA.** Why must a passively polled agent list every proxy of the group in `Server=`?
6. **MC.** In 8.0, where must `zabbix[proxy,zbx-proxy-a,lastaccess]` be configured?
   a) on any host  b) on a host monitored by the server  c) on the proxy's own host  d) on the template only
7. **SA.** A server outage lasts longer than `ProxyOfflineBuffer`. What happens to the values?
8. **SA.** After upgrading the server to 8.0, what can a 7.4 proxy still do, and what can't it?
9. **MC.** With a `1m` failover period, the lab reassigned `zbx-target-b` after roughly:
   a) 10 seconds  b) 1 to 3 minutes  c) 15 minutes  d) never

<details>
<summary>Answer key: Module 09</summary>

1. Any three: evaluate triggers, create events, send alerts, run actions. *Module 09 › Lesson › What a proxy does and does not do*
2. **b.** *Module 09 › Lesson › Active and passive proxies*
3. *Failover period* (default 1m, 10s to 15m) is how long a proxy may be silent before its hosts move. *Minimum number of proxies* (default 1): below this number of online proxies the group is offline. *Module 09 › Lesson › Proxy groups: load balancing and failover*
4. **b.** Outside a group it must be empty. *Module 09 › Lesson › Proxy groups: load balancing and failover; Troubleshooting*
5. Any proxy of the group can be assigned the host, so the agent must accept polls from all of them. *Module 09 › Lesson › Proxy groups: load balancing and failover; Review Questions, question 4*
6. **b.** Elsewhere it shows "Can be monitored only by server." *Module 09 › Lesson › Monitoring the proxies themselves*
7. Data older than the offline buffer is dropped, leaving a gap. Values within the buffer arrive late with their original timestamps. *Module 09 › Lesson › Buffering when the server is away*
8. It is outdated. It still sends data, but gets no configuration updates. Upgrade the server first, then the proxies as soon as possible. *Module 09 › Lesson › Versions and upgrades*
9. **b.** *Module 09 › Lab › Part 6: Failover*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 10: Performance and troubleshooting

Source: [Module 10](../../modules/10-performance-troubleshooting/README.md)

1. **SA.** List the five troubleshooting layers in order.
2. **MC.** `zabbix[process,poller,avg,busy]` stays above 75% for 10 minutes. This means:
   a) the database is slow  b) pollers are the bottleneck  c) the queue is empty  d) nothing
3. **SA.** What is the difference between `zabbix[queue]` and `zabbix[queue,10m]`?
4. **MC.** `zabbix[rcache,buffer,pused]` is above 75%. Which parameter do you raise?
   a) `HistoryCacheSize`  b) `ValueCacheSize`  c) `CacheSize`  d) `StartPollers`
5. **SA.** Why is a Quadlet drop-in better than editing the installed unit file for a tuning change?
6. **MC.** How many history rows a day does an item polled every 10 seconds write?
   a) 144  b) 1440  c) 8640  d) 86 400
7. **SA.** Why is *Discard unchanged with heartbeat* safer than *Discard unchanged* for an item used by `nodata()`?
8. **MC.** Which history backends can the 8.0 `HistoryProvider` point to?
   a) SQL only  b) SQL, Elasticsearch ≥ 8.0.0, ClickHouse  c) SQL and InfluxDB  d) ClickHouse only
9. **SA.** In the 1-second drill, what fixed the cause, and what was the capacity lesson?
10. **SA.** One proxy has a long queue in *Queue overview by proxy* while the server's own queue is empty. Where do you look?

<details>
<summary>Answer key: Module 10</summary>

1. Container/service → network → server processes → item state → trigger logic. *Module 10 › Lesson › A fixed troubleshooting order*
2. **b.** Raise that process type or reduce the load. *Module 10 › Lesson › Zabbix monitors itself: internal items*
3. `zabbix[queue]` counts items late by 6 seconds or more and should be near 0. `zabbix[queue,10m]` counts items 10+ minutes late, which is real missing data; the health template alerts on it. *Module 10 › Lesson › Zabbix monitors itself: internal items; The Zabbix server health template and dashboard*
4. **c.** *Module 10 › Lesson › Zabbix monitors itself: internal items*
5. `scripts/install.sh` overwrites the installed unit, and editing the repo's unit changes the course for everyone. A drop-in is a separate file that Quadlet merges into the unit, so the change is easy to see and remove. *Module 10 › Lesson › Tuning the server with a Quadlet drop-in*
6. **c.** *Module 10 › Lesson › Housekeeping, history and trends*
7. With plain *Discard unchanged*, a value that never changes stores nothing, so `nodata()` fires. A heartbeat shorter than the `nodata()` window stores it regularly. *Module 10 › Lesson › Preprocessing cost and throttling*
8. **b.** *Module 10 › Lesson › Where history can live in 8.0*
9. Changing the interval from 1s to 1m fixed the cause: pollers fell to about 20% and the queue to 0. Adding pollers through a drop-in (5 → 8) is capacity, not a fix. About 60 pollers would have been needed for the 1s load. *Module 10 › Lab › Part 2: The aggressive interval drill; Part 3: Fix the cause, then look at capacity*
10. That proxy or its network, not the server. *Module 10 › Lesson › The queue*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 11: Backup, upgrade and operations

Source: [Module 11](../../modules/11-backup-upgrade-operations/README.md)

1. **SA.** Name three things besides the database you need to rebuild this installation.
2. **MC.** Why does the dump use `--triggers`?
   a) to dump Zabbix trigger definitions  b) 8.0 housekeeping uses database triggers; without them a restored database stops cleaning up  c) required by gzip  d) to lock tables
3. **MC.** `--single-transaction` gives a consistent snapshot without locks because Zabbix uses:
   a) MyISAM  b) InnoDB  c) Aria  d) MEMORY
4. **SA.** Define RPO and RTO. Which one does a nightly dump set, and to what?
5. **MC.** Which database range does Zabbix 8.0 support for MariaDB, with which collation?
   a) 10.5 to 11.4, `utf8mb3_general_ci`  b) 10.11 to 13.0, `utf8mb4_bin`  c) any version, `utf8mb4_general_ci`  d) 11.8 only, `utf8mb4_bin`
6. **SA.** Give the upgrade order for server, frontend, proxies and agents.
7. **SA.** Why can't a 7.0 server start on a database an 8.0 server has opened? What is the only rollback?
8. **SA.** What happens during the upgrade to a role with an empty API *Allow list*, and what do you do afterwards?
9. **MC.** Which line in the server log confirms the schema upgrade finished?
   a) `server #0 started`  b) `database upgrade fully completed`  c) `mandatory patches were found`  d) `Dump completed`
10. **SA.** Are out-of-the-box templates upgraded by the 7.0 → 8.0 upgrade? What happens to an SQLite proxy database?

<details>
<summary>Answer key: Module 11</summary>

1. Any three: the Quadlet units (Git), the secrets' values (password manager), custom images (`containers/`), custom scripts, YAML exports of templates and media types. *Module 11 › Lesson › What to back up*
2. **b.** *Module 11 › Lesson › A consistent database dump*
3. **b.** *Module 11 › Lesson › A consistent database dump*
4. RPO is how much data you can lose. RTO is how long until monitoring works again, including noticing, fetching, restoring and starting. A nightly dump sets an RPO of up to 24 hours. *Module 11 › Lesson › RPO and RTO*
5. **b.** The lab runs MariaDB 11.8 within that range. *Module 11 › Lesson › Before upgrading to 8.0*
6. Server and frontend together (same major version), proxies right after the server one by one, agents when convenient. *Module 11 › Lesson › How a Zabbix upgrade works*
7. The 8.0 server applies mandatory schema patches (`dbversion` 8000000), which the old server can't use. The only rollback is restoring the pre-upgrade backup, which loses everything written after it. *Module 11 › Lesson › How a Zabbix upgrade works*
8. The upgrade adds `*`, so the role keeps full API access. Review each role in *Users → User roles*. New roles start with API access disabled. *Module 11 › Lesson › Before upgrading to 8.0*
9. **b.** *Module 11 › Lab › Part 4: Upgrade rehearsal from 7.0 to 8.0, step 7*
10. No. Re-import templates by hand. The 8.0 proxy deletes a too-old SQLite file and creates a new one; unsent buffered data is lost, so let proxies drain first. *Module 11 › Lesson › Before upgrading to 8.0; How a Zabbix upgrade works*

</details>

[↑ Back to TOC](#table-of-contents)

## Module 12: Capstone

Source: [Module 12](../../modules/12-capstone/README.md)

1. **MC.** Which host ports may capstone extensions publish?
   a) 12200 to 12220  b) 12212 to 12220  c) 12213 to 12220  d) any free port
2. **SA.** How many required outcomes are there, and how many must be met to pass?
3. **SA.** In the API, how do you put `zbx-target-b` behind the proxy group, and how do you check the assignment?
4. **SA.** A new role needs to call `problem.get`. What must you configure in 8.0?
5. **MC.** Where does the stand-up script get its credentials?
   a) `Admin` password in the script  b) an API token read at run time and passed as `ZBX_TOKEN`  c) a session ID in a file in Git  d) no credentials
6. **SA.** Which escalation condition makes step 2 fire only for unacknowledged problems?
7. **SA.** What must the backup and restore proof contain?
8. **SA.** List the four failure demonstrations required.

<details>
<summary>Answer key: Module 12</summary>

1. **c.** 12212 is taken by the upgrade rehearsal. *Module 12 › Required Outcomes, outcome 1; Optional Extensions*
2. Eleven. All are required. *Module 12 › Required Outcomes; Expected Result*
3. `host.update` with `{"monitored_by": 2, "proxy_groupid": "<id of Lab proxies>"}`. Check with `host.get` (`monitored_by`, `assigned_proxyid`): after about a minute `assigned_proxyid` names one of the two proxies. *Module 12 › Lab › Part 2: Hosts, proxy group and template*
4. New roles start with API access disabled, and an empty *Allow list* denies everything. Enable API access and list `problem.get` and every other method you call. *Module 12 › Lab › Part 4: Access model and automation; Troubleshooting*
5. **b.** `zapi` sends it as `Authorization: Bearer <token>`. The token belongs to a dedicated user and has an expiry. *Module 12 › Lab › Part 4: Access model and automation*
6. *Event is not acknowledged*. *Module 12 › Lab › Part 3: Triggers and the alert path*
7. The dump file name and its verification output, the restore comparison table, and the measured restore time. *Module 12 › Deliverables*
8. Host failure with dependency (and recovery in the sink), escalation (step 2 fires when unacknowledged, not after an acknowledgement), proxy failover, and read-only access. *Module 12 › Lab › Part 7: Failure demonstration*

</details>

[↑ Back to TOC](#table-of-contents)

## Question counts

| Module | Questions | Module | Questions |
|---|---|---|---|
| 00 | 7 | 07 | 10 |
| 01 | 8 | 08 | 10 |
| 02 | 8 | 09 | 9 |
| 03 | 9 | 10 | 10 |
| 04 | 8 | 11 | 10 |
| 05 | 8 | 12 | 8 |
| 06 | 9 | **Total** | **114** |

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
