# Answer Key: Module Checkpoints

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [How to use this key](#how-to-use-this-key)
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

## How to use this key

This key goes with the learner-facing [module checkpoints](../../assessments/checkpoints/module-checkpoints.md). For each module it lists:

- **Expected evidence**: what a passing learner shows or says.
- **Expected output**: the exact lines the module gives, where it gives them. Sizes, IDs, counts and times vary between runs; the wording doesn't.
- **Common mistakes**: taken from the module's *Troubleshooting* table, with the fix to point the learner to.

Coach the learner towards the fix rather than doing it for them. When the learner's evidence differs from the module, check the module first: the module is the source of truth.

[↑ Back to TOC](#table-of-contents)

## Module 00: Foundations

Source: [Module 00](../../modules/00-foundations/README.md)

**Expected evidence**

- Course content is in `modules/`; lab assets are `quadlet/`, `labs/`, `containers/` and `scripts/`; instructor material is in `instructor/`.
- Ports: 12200 frontend, 12202 server trapper (container port 10051), 12209 webhook sink. 12203 was the old database port; the database is never published, and `scripts/toolbox.sh` reaches it from inside the pod.
- Debug order for later modules: container health → network → server processing → item state → trigger logic.

**Expected output**

```text
$ podman info --format '{{.Host.Security.Rootless}}'
true
$ podman info --format '{{.Store.GraphRoot}}'
/home/<you>/.local/share/containers/storage
$ loginctl show-user "$USER" --property=Linger
Linger=yes
$ podman run --rm docker.io/library/alpine:3 echo "podman works"
podman works
```

`systemctl --user status` shows `State: running` or `degraded`, never `offline`.

**Common mistakes**

| Symptom | Fix |
|---|---|
| `Rootless` prints `false` | Run as the normal user; Podman must never run as root in this course |
| `Failed to connect to bus` | `XDG_RUNTIME_DIR` is empty: log in through a normal console or SSH session, not by switching user |
| `Linger=no` | Run `loginctl enable-linger` as your own user; some hardened hosts need an administrator |
| `cannot find UID/GID mappings` | The administrator adds subordinate ID ranges in `/etc/subuid` and `/etc/subgid` |
| Image pull fails | Fix DNS, proxy or registry access |

[↑ Back to TOC](#table-of-contents)

## Module 01: Monitoring fundamentals

Source: [Module 01](../../modules/01-monitoring-fundamentals/README.md)

**Expected evidence**

- Metric: a value sampled over time (items). Event: something that happened at an instant (a trigger state change). Problem: an unresolved PROBLEM event, a condition that is wrong now.
- Symptom: what a user experiences ("the website returns 503"). Cause: why ("the database ran out of connections"). Business impact: why anyone cares.
- A five-row alert policy, each row with a severity (Information, Warning, Average, High, Disaster) and a decision. Exactly one or two rows are *page*.
- Error budget: 99.5% over 30 days (43 200 minutes) leaves about 216 minutes; 99.9% leaves 43.2 minutes. Alert on how fast the budget burns.

**Common mistakes**

| Symptom | Fix |
|---|---|
| Every row of the policy is a page | Apply "actionable, urgent and owned"; move the rest to a dashboard, report or ticket |
| Cause and symptom mixed up | Ask "what does the user experience?" for the symptom and "why?" for the cause |
| Thresholds without a time window | Add a window (for example a five-minute average) and hysteresis where it flaps |

[↑ Back to TOC](#table-of-contents)

## Module 02: Zabbix architecture

Source: [Module 02](../../modules/02-zabbix-architecture/README.md)

**Expected evidence**

- Components: server (10051), database, frontend, agent or agent 2 (10050), proxy, Java gateway, web service.
- Process names: pollers (asynchronous since 7.0) or trappers collect, preprocessing workers transform, history syncers write and recalculate triggers, escalator runs action steps, alert manager and alerters send. CEP manager and workers are new in 8.0.
- Active checks: the agent identifies itself by host name, which must equal the frontend *Host name*.
- Expected design answers: host behind NAT → active; debug VM → passive; laptop → active.

**Expected output**

`podman ps --pod` shows the `zbx-core` containers; `podman port --all` lists only 12200, 12202 and 12209.

**Common mistakes**

| Symptom | Fix |
|---|---|
| Active agent gets no items | Host name in the agent must equal the frontend *Host name* |
| Passive check times out | Check that the server can reach the agent on 10050 |
| Triggers don't fire | Confirm fresh item values first, then the expression |
| A process type at 100% busy | Read `zabbix[process,<type>,avg,busy]`; raise the matching `Start*` parameter or reduce the load |

[↑ Back to TOC](#table-of-contents)

## Module 03: Lab environment

Source: [Module 03](../../modules/03-lab-environment/README.md)

**Expected evidence**

- `scripts/install.sh` copied the units to `~/.config/containers/systemd/` and ran `systemctl --user daemon-reload`; `scripts/start.sh` printed the frontend URL.
- `systemctl --user status` for `zbx-core-pod.service` and each container service: `active (running)`.
- `podman ps --pod`: five containers in `zbx-core` (`zbx-mariadb`, `zbx-server`, `zbx-web`, `zbx-agent`, `zbx-webhook-sink`), targets without a pod, only 12200, 12202 and 12209 published, no 3306.
- `Admin` password changed through *User settings → Profile → Change password* (all of Admin's sessions are logged out).
- `Zabbix server` host with a green ZBX icon.
- `scripts/stop.sh` stops services and keeps everything; `scripts/uninstall.sh` keeps volumes, the DB secrets and the units; `--purge` also deletes volumes and secrets; `--remove-quadlets` removes the unit files; both flags together leave the host clean.

**Expected output**

Server log on the first start:

```text
** Creating 'zabbix' schema in MySQL
** Database schema successfully created!
Starting Zabbix Server. Zabbix 8.0.0
server #0 started [main process]
```

The image's script prints "MySQL" for every MySQL-compatible database, MariaDB included. The MariaDB log ends with `ready for connections`. *Reports → System information*: server running at `127.0.0.1:10051`, version 8.0.x, no database warnings.

**Common mistakes**

| Symptom | Fix |
|---|---|
| `install.sh` complains about prerequisites | Re-run the module 00 checks |
| Unit `not found` | Re-run `scripts/install.sh`; it copies units and runs `daemon-reload` |
| Port already in use | Stop the other program or the leftover container; don't change the port ad hoc |
| `zbx-server` keeps restarting | Usually the database isn't ready; wait for `zbx-mariadb` to be healthy |
| "cannot connect to database" or access denied | `podman secret ls`; re-run `scripts/install.sh`, or `scripts/uninstall.sh --purge` and reinstall if the volume predates the secrets |
| "Zabbix server is not running" in the frontend | Start the server; check that frontend and server share the pod |
| Blank page or 502 | Wait for the first-start database initialisation, then restart `zbx-web.service` |
| ZBX icon stays grey | Wait 2 minutes; `podman logs zbx-agent` |
| Time looks wrong | The frontend uses UTC; set a time zone in the user profile |
| Database unreachable from the host | Expected: use `scripts/toolbox.sh` |

[↑ Back to TOC](#table-of-contents)

## Module 04: Hosts, items and triggers

Source: [Module 04](../../modules/04-hosts-items-triggers/README.md)

**Expected evidence**

- Group `Course/Linux targets`; hosts `zbx-target-a`, `zbx-target-b`, `zbx-target-c`, each with a DNS agent interface on 10050; host macro `{$PROC.NUM.MAX}` = 20.
- Items: `agent.ping`, `system.cpu.load[all,avg1]`, `vm.memory.size[pavailable]`, `vfs.fs.size[/,pused]`, `proc.num[]`, `agent.version` (active).
- Triggers: "Agent on {HOST.NAME} is unreachable" (High, `nodata(...agent.ping,3m)=1`); "Too many processes on {HOST.NAME}" (Warning, recovery expression, depends on the unreachable trigger); "Disk / is almost full on {HOST.NAME}" (Average, `max(...vfs.fs.size[/,pused],10m)>90`). No CPU trigger, on purpose.

**Expected results of the failure drills**

| Drill | Expected |
|---|---|
| `systemctl --user stop zbx-target-a.service` | A High problem after about 3 minutes; recovery after the start |
| `podman exec -d zbx-target-c sh -c 'for i in $(seq 30); do sleep 3600 & done; wait'` | A Warning on `zbx-target-c` only |
| `pkill -n sleep` eighteen times | The count is in the band; the problem stays open |
| `podman exec zbx-target-c pkill sleep` | After 2 minutes at or below 10 the problem resolves |
| Stop `zbx-target-b` | Only the unreachable problem; dependent triggers show *Depends on* |

**Common mistakes**

| Symptom | Fix |
|---|---|
| ZBX icon red at once | Wrong DNS name or port; *Connect to* must be DNS and the name exact |
| Connection refused or timeout | Start the target; confirm it is on `zbx-net` |
| Cannot resolve hostname | `podman network inspect zbx-net`; `scripts/restart.sh` |
| Item *Not supported* | Fix the key spelling or permission; use *Test* |
| Active item has no data | Align the agent host name with the *Host name*; wait about 2 minutes |
| Trigger never fires | Fresh values? Right host and key in the expression? Window length? |
| Same CPU load on all hosts | Expected; containers share `/proc/loadavg` |
| Process count didn't rise | Re-run the `podman exec -d` command on target-c |
| Problem won't recover | Stop the remaining `sleep` processes, or restart `zbx-target-c.service` |

[↑ Back to TOC](#table-of-contents)

## Module 05: Templates and dashboards

Source: [Module 05](../../modules/05-templates-dashboards/README.md)

**Expected evidence**

- Template "Course Linux baseline" in template group `Course/Templates`, linked to all three targets: 6 items, 4 triggers (the module 04 three plus "Low memory on {HOST.NAME}", Warning), 3 macros (`{$PROC.NUM.MAX}`=20, `{$DISK.PUSED.MAX}`=90, `{$MEM.PAVAILABLE.MIN}`=10).
- `zbx-target-c` overrides `{$PROC.NUM.MAX}` = 15; *Inherited and host macros* shows the host value as effective. Resolution order: host → linked templates (nearest first) → global.
- Upgrades don't touch templates: re-import deliberately, keep the YAML in version control, never edit official templates in place.
- Dashboards `Operations` and `Service overview` (SLA report for service "Course lab", 99.5% SLO), a YAML template export and a dashboard export (new in 8.0).

**Common mistakes**

| Symptom | Fix |
|---|---|
| Duplicate items or triggers on a host | Delete the local copies; keep the template ones |
| Trigger expression rejected in the template | Use `/Course Linux baseline/key` |
| Macro value not taking effect | Check the *Effective* column; fix the override's spelling and `{$ }` form |
| Widget empty | Widen filters; confirm the items have data in the period |
| Item card or Scatter plot missing | Item card exists since 7.4, Scatter plot since 8.0; check the version |
| SLA widget empty | Create the service and SLA first, then wait a few minutes |

[↑ Back to TOC](#table-of-contents)

## Module 06: Alerting and actions

Source: [Module 06](../../modules/06-alerting-actions/README.md)

**Expected evidence**

- Media type "Course webhook" with URL `http://127.0.0.1:8090/zabbix` (server and sink share the pod).
- User `oncall` (group with Read on `Course/Linux targets`) with media `oncall`; `Admin` with media `admin`.
- Action "Notify on-call: high problems": severity ≥ High and the host group; step 1 to `oncall`; step 2 to `Admin` with *Event is not acknowledged*; step duration 1m; recovery and update operations *Notify all involved*.
- The learner knows the 8.0 replacement for `{TRIGGER.COMMENT}`: `{TRIGGER.DESCRIPTION}`.

**Expected output**

- The media type test with sample values: *Media type test successful*, response `OK 200`.
- Problem payload contains `"status":"PROBLEM"`, `"severity":"High"`, `"host":"zbx-target-a"`; about one minute later a payload to `admin` if unacknowledged.
- After an acknowledgement: an update payload to `oncall` only (the user who updated isn't notified).
- Recovery payload with `"value":"0"` and the same event ID.
- *Reports → Action log*: entries with status *Sent*. With severity ≥ Disaster nothing is sent; with the URL port 8099 the Action log shows the failure.

**Common mistakes**

| Symptom | Fix |
|---|---|
| Media test fails with a connection error | Start the sink; URL must be `127.0.0.1:8090` |
| Test works, real alerts don't arrive | Action enabled? Severity and host group conditions match? |
| Action log empty | User needs media of the right type and severities, and Read on the host group |
| "no media defined" | Add `Course webhook` media to the step's user |
| Message contains `{TRIGGER.COMMENT}` | Use the 8.0 replacement |
| TLS error against a real HTTPS service | 8.0 verifies certificates by default: fix the chain, don't disable verification in production |
| Duplicate notifications | Two actions match: narrow or merge them |
| No recovery message | Add *Notify all involved* to *Recovery operations* |
| Step 2 never reached | Expected if recovered or acknowledged first |
| Media type test fails at once | Replace every macro with a sample value in the test form |

[↑ Back to TOC](#table-of-contents)

## Module 07: Users and security

Source: [Module 07](../../modules/07-users-security/README.md)

**Expected evidence**

- `operator1` sees `zbx-target-b` because the group *Course operators* has Read on the host group; acknowledging comes from "Course operator role". Read-write plus Deny gives Deny.
- "Course operator role": allow list `host.get`, `item.get`, `history.get`, `problem.get`, `event.get`, `event.acknowledge`. "Course stakeholder role": type User, no actions, no API.
- Token "operator1 report script", expiry `2028-01-01 00:00:00`, sent as `Authorization: Bearer`. After *Regenerate*, the old value returns *Not authorized*.
- PSK rotation: a new secret `zbx-target-c-psk`, restart `zbx-target-c.service`, new value in the host's *Encryption* tab. The identity isn't secret; the value is at least 32 hex characters, 64 in the lab.
- Maintenance: *With data collection* suppresses problems; *No data collection* drops values. Trigger and event-name maintenance (new in 8.0) need *With data collection*. States go *Upcoming* → *Active*.

**Expected output**

```text
viewer1   host.get       → "error":{"code":-32500,"message":"Application error.","data":"No permissions to call \"host.get\"."}
operator1 host.get       → zbx-target-a, zbx-target-b, zbx-target-c only
operator1 hostgroup.get  → No permissions to call "hostgroup.get".
```

PSK checks: the secret file is listed as `-r-------- 1 zabbix root 64`; an unencrypted connection logs `cannot accept unencrypted connection` on the agent; plain `zabbix_get` fails with `Connection reset by peer`; `zabbix_get` with the PSK returns `8.0.0`.

**Common mistakes**

| Symptom | Fix |
|---|---|
| `No permissions to call "host.get"` | Enable API access on the role and list the method; an empty allow list denies everything |
| User sees no hosts | Add a host group permission; look for a Deny in another group |
| `Not authorized` with a token | Token disabled, expired or regenerated, or its user or group disabled |
| Locked out by MFA | As `Admin`, `user.resettotp`, or disable MFA on the group |
| `cannot accept unencrypted connection` | *Connections to host* must be PSK |
| `handshake failure` | Identity must match exactly; compare the key with `podman secret inspect --showsecret` |
| `zbx-target-c` won't start after the drop-in | Secret must exist; check the drop-in; `daemon-reload` |
| PSK file unreadable | The secret line needs `uid=1997` and `mode=0400` |
| `uninstall.sh` reports a leftover secret | Do Part 10, then uninstall again |
| Maintenance never becomes Active | The period must lie inside the outer window; times are in the user's time zone |

[↑ Back to TOC](#table-of-contents)

## Module 08: Discovery, LLD and API

Source: [Module 08](../../modules/08-discovery-lld-api/README.md)

**Expected evidence**

- Rule "Lab subnet agents" (10.89.120.0/24, 2m, agent check `system.hostname`) finds `zbx-target-a` and `zbx-target-b` but not `zbx-target-c` (PSK; discovery checks are unencrypted). The discovery action creates `zbx-target-a_2` and `zbx-target-b_2` because actions match by IP; these are deleted and the action disabled.
- Template "Course LLD demo", rule "Mounted filesystems": filter `{#FSTYPE}` matches `^(overlay|tmpfs)$` and `{#FSNAME}` doesn't match `^/(etc|run|proc|sys)(/|$)`. Three items: `/`, `/dev`, `/dev/shm`.
- Override "tmpfs: no alerting": `/` keeps 31d history, tmpfs 1d; only the `/` trigger is created.
- `onboard.sh`: dry run prints `OK` / `PLAN fix` / `PLAN create`; `--apply` prints `FIX` / `CREATE`; the second run prints only `OK`; an unknown group prints `SKIP`.

**Expected output**

```text
apiinfo.version         → {"jsonrpc":"2.0","result":"8.0.0","id":1}
body with "auth"        → "Invalid parameter \"/\": unexpected parameter \"auth\"."
hostinterface.update    → "code":-32601,"message":"Method not found.","data":"Incorrect method \"hostinterface.update\"."
configuration.export    → zabbix_export: ... version: '8.0'
```

The fix for the interface is `host.update` with the full `interfaces` array, keeping the `interfaceid` and setting `dns` to `zbx-target-a.dns.podman`.

**Common mistakes**

| Symptom | Fix |
|---|---|
| Discovery finds nothing | Wait a full interval; the agent must allow the server IP |
| An agent missing from discovery | PSK agent: use ICMP or TCP checks, or autoregistration |
| `<name>_2` hosts | Exclude known IPs in the conditions, or use IP interfaces |
| LLD rule *Not supported* | Key typo or agent can't run it; test with `zabbix_get` |
| Too many discovered items | Tighten the filter against the raw JSON |
| Override has no effect | Filter and operation condition must both match; *Execute now* |
| `No permissions to call "…"` | Add the method to the role's allow list |
| `Not authorized.` | Token expired, disabled or regenerated |
| `unexpected parameter "auth"` | Use `Authorization: Bearer` |
| `Incorrect method "hostinterface.…"` | Use `host.update` with the full `interfaces` array |

[↑ Back to TOC](#table-of-contents)

## Module 09: Proxies and distributed monitoring

Source: [Module 09](../../modules/09-proxies-distributed-monitoring/README.md)

**Expected evidence**

- A proxy collects and buffers; it never evaluates triggers, creates events, sends alerts or runs actions.
- Proxy group "Lab proxies": failover period `1m`, minimum `1`; both proxies active, *Online*, version 8.0.0, each with `local_address` set (required inside a group, empty outside).
- `zbx-target-b` with `monitored_by` 2 and an `assigned_proxyid`.
- Proxy health items (`zabbix[proxy,<name>,lastaccess]`, `zabbix[proxy group,<name>,state]` and so on) on the `Zabbix server` host. Upgrade order: server first, proxies as soon as possible; 7.0 to 7.4 proxies are *outdated* (data yes, configuration no).

**Expected output**

- Proxy log before registration: `proxy "zbx-proxy-a" not found`.
- `proxygroup.get` → `"state":"3"` (online).
- The same proxy item on `zbx-target-b` → *Not supported*: "Can be monitored only by server."
- Failover: `assigned_proxyid` changes after the failover period (75 s and 150 s in the reference runs; expect 1 to 3 minutes); the group stays *Online*.
- Server stopped for 2 minutes: the proxy log shows `Unable to connect` and later `Connection restored.`; history has no gap.

**Common mistakes**

| Symptom | Fix |
|---|---|
| `proxy "zbx-proxy-a" not found` | Proxy name must equal `ZBX_HOSTNAME`, mode *Active* |
| Proxy stays *Offline* | Is `zbx-core-pod.service` active? |
| `local_address ... cannot be empty` | A proxy in a group needs `local_address` and `local_port` |
| `local_address ... value must be empty` | Leave it out unless `proxy_groupid` is set |
| Host unavailable behind the group | Agent `Server=` must list every proxy; interface DNS `zbx-target-b` |
| `assigned_proxyid` stays `0` | At least the minimum number of proxies online; wait one configuration cycle |
| No failover | A second online proxy of the same version is needed |
| `zabbix[proxy,...]` *Not supported* | Put it on a server-monitored host |
| Proxy *Outdated* | Upgrade the proxy |
| Gap after a server outage | The outage exceeded `ProxyOfflineBuffer`; raise it |

[↑ Back to TOC](#table-of-contents)

## Module 10: Performance and troubleshooting

Source: [Module 10](../../modules/10-performance-troubleshooting/README.md)

**Expected evidence**

- Layers: container/service (`systemctl --user status`, `podman ps`) → network → server processes (busy %) → item state (queue, *Not supported*) → trigger logic.
- Busy % and queue from the *Zabbix server health* dashboard and from `scripts/toolbox.sh zapi item.get` on the `Zabbix server` host.
- A lower interval multiplies poller load and history rows (10 s polling = 8640 rows a day).
- Drop-in `~/.config/containers/systemd/course-zabbix/zbx-server.container.d/50-tuning.conf` with `[Container]` and `Environment=ZBX_STARTPOLLERS=8`, followed by `daemon-reload` and a restart.
- History: every value, per-item *History* period. Trends: hourly min/avg/max, per-item *Trends* period. Global overrides are in *Administration → Housekeeping*.
- A troubleshooting note in the module's template, with UTC times.

**Expected output**

| Step | Expected |
|---|---|
| Drill (20 items at 1 s against 192.0.2.10) | poller busy about 100%, `zabbix[queue]` 7, `zabbix[queue,10m]` 0 |
| Interval to 1m | poller about 20%, queue 0; `template <id>: 1m` |
| Drop-in applied | `podman exec zbx-server printenv ZBX_STARTPOLLERS` prints `8` (5 before) |
| Capacity arithmetic | about 60 pollers would have been needed at 1 s |
| `zabbix_server -R config_cache_reload` | `Runtime control command was forwarded successfully`; log `finished forced reloading of the configuration cache` |
| `-R housekeeper_execute` | log `forced execution of the housekeeper` |
| `-R log_level_decrease` | log `log level has been decreased to 3 (warning)` |
| `-R ha_status` | includes `Failover delay: 60 seconds` |
| Noisy neighbour | `podman stats` shows `zbx-target-c` on top |
| Unsupported item example | `No "ipmi poller" processes started.` |

**Common mistakes**

| Symptom | Fix |
|---|---|
| Health dashboard missing | Link *Zabbix server health* to `Zabbix server` |
| Busy % unchanged right after a change | Wait 2 to 3 minutes; values are one-minute averages |
| Drill doesn't load the pollers | Items enabled, interval `1s`; check `{$DRILL.TARGET}` |
| `zabbix_server: command not found` | Run it with `podman exec zbx-server` |
| Runtime control can't connect | Wait for `server #0 started` |
| Drop-in has no effect | Folder `zbx-server.container.d`, section `[Container]`, `daemon-reload` before the restart |
| Server won't start after tuning | Fix or delete the drop-in, `daemon-reload`, restart |
| `podman stats` shows no CPU | Run it again; the first sample can be empty |
| `stress-ng` still running | `systemctl --user restart zbx-target-c.service` |

[↑ Back to TOC](#table-of-contents)

## Module 11: Backup, upgrade and operations

Source: [Module 11](../../modules/11-backup-upgrade-operations/README.md)

**Expected evidence**

- Besides the database: Quadlet units (Git), secret values (password manager), custom images (`containers/`), scripts, YAML exports.
- The dump runs inside `zbx-mariadb` with `--single-transaction --quick --triggers --no-tablespaces`, password through `MYSQL_PWD`, written to `<file>.part` and renamed on success.
- RPO with a nightly dump: up to 24 hours. RTO: noticing, fetching, restoring and starting; the restore part is the measured time.
- Rollback loses everything after the backup because the 8.0 schema can't be used by 7.0; the script refuses to upgrade without a recorded backup.
- At least five pre-upgrade items, for example: MariaDB 10.11 or newer; `utf8mb4` with `utf8mb4_bin`; removed macros; API *Allow lists*; `hostinterface.*` removed; templates not upgraded automatically; renamed themes or a `Push notification` media type; deprecated `HistoryStorage*` settings.

**Expected output**

```text
-rw-r--r--. 1 root root <size> <date> /backup/zbx-core-<yyyy-MM-dd_HH-mm-ss>-utc.sql.gz
gzip-ok
-- Dump completed on <date>
```

Trigger counts from `information_schema.triggers` and from the dump are equal (91 in the lab). The comparison table shows `dbversion` `8000000` and identical counts for `zabbix` and `zabbix_restore`.

Upgrade rehearsal:

```text
apiinfo.version before   → {"jsonrpc":"2.0","result":"7.0.32","id":1}
upgrade without backup   → no backup recorded for this rehearsal; run: labs/upgrade/upgrade-lab.sh backup
server log               → current database version (mandatory/optional): 07000000/07000030
                           required mandatory version: 08000000
                           starting automatic database upgrade
                           database upgrade fully completed
apiinfo.version after    → {"jsonrpc":"2.0","result":"8.0.0","id":1}
after rollback           → images alpine-7.0.32, API 7.0.32, pre-upgrade-host present
```

The character set check before the upgrade returns `11.8.x-MariaDB…`, `utf8mb4`, `utf8mb4_bin`, `0`.

**Common mistakes**

| Symptom | Fix |
|---|---|
| `MARIADB_PASSWORD: unbound variable` or empty password | Keep the script in single quotes so it expands inside the container |
| `gzip -t` fails | Check free space; take a new dump |
| `Access denied` on `CREATE DATABASE` | Use root through `MARIADB_ROOT_PASSWORD` |
| `db_triggers` is 0 after the restore | Take a new dump with `--triggers` |
| `upgrade` says no backup is recorded | Run `labs/upgrade/upgrade-lab.sh backup` on 7.0 first |
| Upgraded server keeps restarting | Unsupported database version or character set: roll back and fix |
| Database version error in the frontend | `systemctl --user restart zbx-upg-web.service` |
| Port 12212 in use | Stop whatever uses it; the port is reserved for the rehearsal |

[↑ Back to TOC](#table-of-contents)

## Module 12: Capstone

Source: [Module 12](../../modules/12-capstone/README.md)

Score the capstone with the [capstone rubric](../rubrics/capstone.md). For the checkpoint itself:

**Expected evidence**

- A deliverables folder mapped to the eleven required outcomes, with UTC times in `yyyy-MM-dd HH:mm:ss` and no passwords, tokens or secret values.
- The learner can run the four failure demonstrations live: host failure with dependency, escalation, proxy failover, read-only access.
- YAML exports of the template(s), media type and hosts, and the restore comparison table.
- A production view: escalation delays, retention, RPO and RTO, and access reviews.

**Common mistakes**

| Symptom | Fix |
|---|---|
| Proxy-group host has no data | `scripts/start.sh --with proxy`; each proxy's *Address for active agents* set |
| Failover slower than expected | About 2 to 3 minutes in the lab; don't shorten below what the network sustains |
| No message in the sink | Media type enabled; user media and host group permission; *Reports → Action log* |
| Step 2 never fires | *Event is not acknowledged* condition and step duration |
| Script returns `Not authorized` | Token enabled and valid; role has API access with `problem.get` in its *Allow list* |
| Read-only user can acknowledge | Remove the problem actions from the read-only role |
| LLD creates nothing | Rule's *Info* column; fix the key or filter; *Execute now* |
| Health baseline got worse | Find items with short intervals and relax them |

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
