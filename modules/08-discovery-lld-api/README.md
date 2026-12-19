# Module 08: Discovery, Low-Level Discovery, and the API

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [Three kinds of discovery](#three-kinds-of-discovery)
  - [Network discovery and discovery actions](#network-discovery-and-discovery-actions)
  - [Low-level discovery](#low-level-discovery)
  - [Nested LLD, host prototypes and the Host Wizard](#nested-lld-host-prototypes-and-the-host-wizard)
  - [The JSON-RPC API](#the-json-rpc-api)
  - [What changed in the 8.0 API](#what-changed-in-the-80-api)
  - [Safe automation](#safe-automation)
- [Lab](#lab)
  - [Part 1: Network discovery rule](#part-1-network-discovery-rule)
  - [Part 2: A careful discovery action](#part-2-a-careful-discovery-action)
  - [Part 3: LLD for file systems with a filter](#part-3-lld-for-file-systems-with-a-filter)
  - [Part 4: An LLD override](#part-4-an-lld-override)
  - [Part 5: Raw API calls with curl](#part-5-raw-api-calls-with-curl)
  - [Part 6: Idempotent bulk onboarding](#part-6-idempotent-bulk-onboarding)
  - [Part 7: Change an interface and link a template](#part-7-change-an-interface-and-link-a-template)
  - [Part 8: Export before you change](#part-8-export-before-you-change)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Tell network discovery, autoregistration and low-level discovery (LLD) apart, and pick the right one.
- Scan the lab subnet with a network discovery rule and act on the results without creating a mess.
- Build an LLD rule with filters and an override, and read what it creates.
- Explain nested LLD and host prototypes, and know where the Host Wizard fits.
- Call the API with `curl` and an `Authorization: Bearer` header, and know which 8.0 changes break old scripts.
- Write an onboarding script that is safe to run twice, and export configuration before changing it.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 07](../07-users-security/README.md) completed. `zbx-target-c` still uses PSK (module 07, Part 6). This module relies on that.
- The template `Course Linux baseline` (module 05) and the host group `Course/Linux targets` (module 04) exist.
- An API token for `Admin`. Create one in *Users → API tokens → Create API token*: *Name* `course-automation`, *User* `Admin`, expiry `2027-12-31 23:59:59`. Copy the token, then in your shell:

  ```bash
  read -rs -p 'Token: ' ZBX_TOKEN; echo; export ZBX_TOKEN
  scripts/toolbox.sh zapi apiinfo.version
  ```

  Every `zapi` call in this module uses the token. Expected: `{"jsonrpc":"2.0","result":"8.0.0","id":1}`.

[↑ Back to TOC](#table-of-contents)

## Lesson

### Three kinds of discovery

| Kind | Who starts it | Finds | Creates | Good for |
|---|---|---|---|---|
| Network discovery | Server or proxy scans an IP range | Devices and services | Hosts, through a discovery action | Networks you do not control; network gear |
| Autoregistration | The active agent contacts the server | Agents that start up | Hosts, through an autoregistration action | Cloud and container fleets you deploy |
| Low-level discovery | An item on an existing host | Things *inside* a host: file systems, interfaces, services | Items, triggers, graphs, hosts | Anything whose count changes per host |

If you deploy the agents yourself, autoregistration is cheaper and more precise than scanning. Network discovery is for what you cannot install an agent on, or for an audit of what is really on a subnet.

[↑ Back to TOC](#table-of-contents)

### Network discovery and discovery actions

A **discovery rule** (*Data collection → Discovery*) names an IP range, an interval and one or more **checks**: ICMP ping, TCP or HTTP ports, SNMP, or a Zabbix agent item. Each IP and check that answers becomes a *discovered service*. A device is a *discovered host*. Results appear in *Monitoring → Discovery*.

Rules do nothing to your configuration by themselves. A **discovery action** (*Alerts → Actions → Discovery actions*) turns results into changes: add a host, add it to groups, link templates, enable or disable it, send a message. 8.0 adds a *Proxy group* condition to discovery and autoregistration actions.

Points that catch people out:

- The Zabbix agent check is **unencrypted**. An agent that only accepts PSK (like `zbx-target-c`) does not answer, and discovery cannot see it.
- Discovery actions identify hosts **by IP address**. A host you created with a *DNS* interface does not match, so the action creates a second host named `<name>_2`.
- A rule that runs every few minutes over a /24 repeats its actions on every cycle where the conditions match. Start with conditions that are too narrow, not too wide.

```mermaid
flowchart LR
    R[Discovery rule<br/>10.89.120.0/24, agent check] -->|every interval| S{Device answers?}
    S -- yes --> E[Discovery event<br/>Service Up, received value]
    S -- no --> L[Service Lost / Down]
    E --> A{Discovery action<br/>conditions match?}
    A -- no --> N[Nothing changes]
    A -- yes --> O[Operations:<br/>add host, add to group,<br/>link template, disable host]
```

[↑ Back to TOC](#table-of-contents)

### Low-level discovery

An LLD rule is a special item. Its value is a JSON array, one object per discovered thing, with **LLD macros** such as `{#FSNAME}` and `{#FSTYPE}`. For each object Zabbix creates real items, triggers and graphs from **prototypes**.

| Built-in discovery key | Macros | 8.0 notes |
|---|---|---|
| `vfs.fs.discovery` | `{#FSNAME}`, `{#FSTYPE}`, `{#FSLABEL}`, `{#FSDRIVETYPE}` | `vfs.fs.get` returns the same list with sizes in one call; 8.0 adds a lighter `vfs.fs.get[short]`, which the OS templates now use |
| `net.if.discovery` | `{#IFNAME}` | 8.0 adds `net.if.get` with interface details |
| `system.cpu.discovery` | `{#CPU.NUMBER}`, `{#CPU.STATUS}` | |

The parts of a rule, which are also the tabs of its form:

- **Filters** decide which objects become prototypes at all. They are regular expressions on LLD macros, combined with *And*, *Or* or a custom formula.
- **LLD macros** map extra JSONPath values to macros.
- **Preprocessing** reshapes the JSON before discovery.
- **Overrides** change what a prototype does for some objects: do not create the trigger, use a different history period, add a tag, change severity. Overrides run in order. Each ends with *Continue overrides* or *Stop processing*.
- **Lost resources**: when an object disappears, *Disable lost resources* and *Delete lost resources* decide how long its items survive. History stays until they are deleted.

In 8.0 you can also edit tags on discovered triggers, and the rule can convert some non-JSON input to JSON for you.

[↑ Back to TOC](#table-of-contents)

### Nested LLD, host prototypes and the Host Wizard

- **Nested LLD** (discovery prototypes): an LLD rule can itself have *discovery prototypes*, so one rule discovers databases and a child rule discovers the tables inside each one. 8.0 lets the JSONPath of a nested rule use LLD macros from its parent.
- **Host prototypes** create whole hosts from LLD results, for example one host per VM from a hypervisor template. Since 7.4, a host created this way can run its own discovery and create further hosts. That is how virtualisation and cloud templates build their trees.
- **Host Wizard** (7.4+, *Data collection → Hosts → Host Wizard*): a guided form that walks a new user through picking a template, creating or selecting the host, installing the agent, adding the interface and filling in the template's macros. Use it for one-off hosts and teaching. Use the API for fleets.

```mermaid
flowchart TB
    T[Template on host vcenter-01] --> D1[LLD rule: hypervisors]
    D1 --> HP1[Host prototype: one host per hypervisor]
    HP1 --> H1[Discovered host esx-01]
    H1 --> D2[Its own LLD rule: VMs]
    D2 --> HP2[Host prototype: one host per VM]
    D1 --> DP[Discovery prototype: datastores per hypervisor]
```

[↑ Back to TOC](#table-of-contents)

### The JSON-RPC API

The frontend and the API run on the same PHP application. In this lab the endpoint is `http://127.0.0.1:8080/api_jsonrpc.php` inside the pod, and `http://127.0.0.1:12200/api_jsonrpc.php` from your host. Every call is a JSON-RPC 2.0 `POST` with `Content-Type: application/json-rpc`:

```json
{"jsonrpc": "2.0", "method": "host.get", "params": {"output": ["host"]}, "id": 1}
```

Authentication:

- `apiinfo.version` needs no authentication. Use it as a health check.
- `user.login` returns a session ID. Send it, or better an **API token**, in the header `Authorization: Bearer <value>`.
- Every method answers within the caller's role (allowed methods) and user groups (visible objects). A missing host in a `get` usually means missing permission, not a missing host.

Common `get` parameters: `output` (fields or `"extend"`), `filter` (exact match), `search` (substring), `select*` (join related objects such as `selectInterfaces`, `selectHostGroups`, `selectParentTemplates`) and `limit`.

```mermaid
sequenceDiagram
    participant S as Script in the toolbox
    participant W as zbx-web /api_jsonrpc.php
    participant DB as MariaDB
    S->>W: apiinfo.version (no auth)
    W-->>S: "8.0.0"
    S->>W: host.get + Authorization: Bearer token
    W->>DB: query, limited by role and groups
    DB-->>W: rows
    W-->>S: result array
```

[↑ Back to TOC](#table-of-contents)

### What changed in the 8.0 API

Check old scripts for these before upgrading:

| Change | Old way | 8.0 way |
|---|---|---|
| `hostinterface.*` methods removed | `hostinterface.create/update/delete` | Send the full `interfaces` array in `host.create` / `host.update` |
| `auth` property rejected (removed in 7.2, so it matters when you come from 7.0) | `"auth": "<session>"` in the request body | `Authorization: Bearer <session or token>` header. A body with `auth` fails with `unexpected parameter "auth"` |
| API access off by default for new roles | Every role could call the API | Enable *API access* per role; an empty allow list denies all |

Template linking is unchanged: `host.update` with `templates` replaces the list, and `host.massadd` with `templates` adds to it. `host.massadd` takes `hosts`; `template.massadd` does not.

[↑ Back to TOC](#table-of-contents)

### Safe automation

Scripts that change monitoring can do a lot of damage quickly. Four habits keep them safe:

1. **Read before write.** Look the object up by its unique name (`host.get` with `filter.host`) and only create it when it is missing. A second run then changes nothing. That is what *idempotent* means.
2. **Dry run by default.** The script prints what it would do. Only a flag such as `--apply` makes changes.
3. **Review.** Read the plan; check counts and names before applying.
4. **Export first.** `configuration.export` writes the current state as YAML, so you can diff it and import it back if needed.

Use a token for a dedicated user whose role allows only the methods the script needs (module 07).

[↑ Back to TOC](#table-of-contents)

## Lab

UI paths refer to the frontend at <http://127.0.0.1:12200>. Commands run from the repo root with `ZBX_TOKEN` exported (see Prerequisites).

### Part 1: Network discovery rule

1. *Data collection → Discovery*. There is a disabled rule *Local network* from the install. Leave it disabled.
2. Click *Create discovery rule*:
   - *Name* `Lab subnet agents`, *Discovery by* **Server**.
   - *IP range* `10.89.120.0/24`, *Update interval* `2m`.
   - *Checks → Add*: *Check type* **Zabbix agent**, *Port range* `10050`, *Key* `system.hostname`. Click *Add*.
   - *Device uniqueness criteria*: `Zabbix agent "system.hostname"`.
   - *Host name*: `Zabbix agent "system.hostname"`. *Visible name*: `Host name`.
   - Click *Add*.
3. Wait 2 to 3 minutes, then open *Monitoring → Discovery* and select the rule.

Expected: two discovered hosts, `10.89.120.2` with value `zbx-target-a` and `10.89.120.3` with value `zbx-target-b` (IPs depend on start order). `zbx-target-c` is missing: it only accepts PSK, and the discovery agent check is unencrypted.

The same through the API:

```bash
scripts/toolbox.sh zapi drule.create '{"name":"Lab subnet agents","iprange":"10.89.120.0/24","delay":"2m",
  "dchecks":[{"type":9,"key_":"system.hostname","ports":"10050","uniq":1,"host_source":3,"name_source":0}]}'
scripts/toolbox.sh zapi dservice.get '{"output":["ip","port","status","value"]}'
```

`type` `9` is a Zabbix agent check, and `host_source` `3` takes the host name from the check's value.

[↑ Back to TOC](#table-of-contents)

### Part 2: A careful discovery action

Roll out in this order: results first, then a narrow action that adds hosts **disabled** into a review group, then widen it.

1. *Data collection → Host groups → Create host group*: `Discovered/Lab`.
2. *Alerts → Actions → Discovery actions → Create action*:
   - *Name* `Onboard discovered lab agents`.
   - *Conditions*:
     - *Discovery rule* equals `Lab subnet agents`.
     - *Discovery status* equals `Up`.
     - *Received value* contains `zbx-target`.
   - *Operations* tab, add four operations: *Add host*, *Add to host groups* `Discovered/Lab`, *Link templates* `Course Linux baseline`, and *Disable host*.
   - Click *Add*.
3. After the next cycle (up to 2 minutes), open *Data collection → Hosts* and filter on group `Discovered/Lab`.

Expected: two **disabled** hosts, `zbx-target-a_2` and `zbx-target-b_2`, with *IP* interfaces. They are duplicates. Your module 04 hosts use *DNS* interfaces, and discovery matches hosts by IP, so it did not recognise them. Because the hosts are disabled, nothing was polled twice and no alert fired.

4. Clean up the duplicates and stop the action from recreating them:
   - Disable the action (*Discovery actions*, click *Enabled* in its row).
   - Delete `zbx-target-a_2` and `zbx-target-b_2`.

In production you would also add a condition that excludes known hosts (for example *Host IP* not in a list), or use IP interfaces for hosts you also discover. The disabled-first rollout made this mistake harmless.

[↑ Back to TOC](#table-of-contents)

### Part 3: LLD for file systems with a filter

First look at the raw discovery data. Containers have many pseudo mounts:

```bash
podman exec zbx-server zabbix_get -s zbx-target-a -k vfs.fs.discovery \
  | scripts/toolbox.sh jq -c '.[] | [."{#FSNAME}", ."{#FSTYPE}"]'
```

Expected: more than 30 lines, such as `["/","overlay"]`, `["/etc/hostname","tmpfs"]`, `["/dev/shm","tmpfs"]`, `["/run/secrets","tmpfs"]`, `["/proc","proc"]`, `["/sys","sysfs"]`, `["/dev/null","devtmpfs"]` and `["/sys/firmware","tmpfs"]`. The jq step runs in the toolbox, so nothing is installed on your host. Without a filter, each line becomes an item.

1. *Data collection → Templates → Create template*: *Template name* `Course LLD demo`, *Template groups* `Course/Templates`. On the *Macros* tab add `{$DISK.PUSED.MAX}` = `90`. Click *Add*.
2. Open the template, *Discovery* → *Create discovery rule*:
   - *Name* `Mounted filesystems`, *Type* Zabbix agent, *Key* `vfs.fs.discovery`, *Update interval* `1m`.
   - *Disable lost resources* **After** `1d`, *Delete lost resources* **After** `7d`.
   - *Filters* tab, *Type of calculation* **And**:
     - `{#FSTYPE}` **matches** `^(overlay|tmpfs)$`
     - `{#FSNAME}` **does not match** `^/(etc|run|proc|sys)(/|$)`
   - Click *Add*.
3. *Item prototypes → Create item prototype*: *Name* `Disk {#FSNAME} used %`, *Key* `vfs.fs.size[{#FSNAME},pused]`, *Type of information* **Numeric (float)**, *Units* `%`, *Update interval* `1m`. Click *Add*.
4. *Trigger prototypes → Create trigger prototype*:
   - *Name* `Disk {#FSNAME} is almost full on {HOST.NAME}`, *Severity* **Average**.
   - *Expression* `min(/Course LLD demo/vfs.fs.size[{#FSNAME},pused],10m)>{$DISK.PUSED.MAX}`.
   - Click *Add*.
5. Link the template to `zbx-target-a`. In the API, `host.massadd` adds templates without touching existing ones:

   ```bash
   scripts/toolbox.sh zapi template.get '{"filter":{"host":["Course LLD demo"]},"output":["templateid"]}'
   scripts/toolbox.sh zapi host.get '{"filter":{"host":["zbx-target-a"]},"output":["hostid"]}'
   scripts/toolbox.sh zapi host.massadd '{"hosts":[{"hostid":"<hostid>"}],"templates":[{"templateid":"<templateid>"}]}'
   ```

6. Wait for the next cycle or click *Execute now* on the rule (on the host's *Discovery* list). Then:

   ```bash
   scripts/toolbox.sh zapi item.get '{"host":"zbx-target-a","search":{"key_":"vfs.fs.size["},"output":["name","lastvalue"]}'
   ```

Expected: three items, `Disk / used %`, `Disk /dev used %` and `Disk /dev/shm used %`, and three triggers.

A filter that is too loose is easy to miss. With `^/(etc|run|proc)/` instead of the pattern above, tmpfs mounts under `/sys` such as `/sys/firmware` slip through. If you change a filter later, the objects it now excludes become *lost resources*. They are disabled after one day and deleted after seven, according to the settings in step 2.

[↑ Back to TOC](#table-of-contents)

### Part 4: An LLD override

`tmpfs` lives in memory. You want to graph it, but not alert on it or keep its history for long.

1. Open the rule `Mounted filesystems` on the template, tab *Overrides*, click *Add*:
   - *Name* `tmpfs: no alerting`, *If filter matches* **Continue overrides**.
   - *Filters*: `{#FSTYPE}` matches `^tmpfs$`.
   - *Operations → Add*: *Object* **Trigger prototype**, *Condition* contains `almost full`, tick *Discover* and set it to **No**. Click *Add*.
   - *Operations → Add*: *Object* **Item prototype**, *Condition* contains `used %`, tick *History* and set `1d`. Click *Add*.
   - Click *Add*, then *Update*.
2. *Execute now* on the rule, wait a minute, and check:

   ```bash
   scripts/toolbox.sh zapi item.get '{"host":"zbx-target-a","search":{"key_":"vfs.fs.size["},"output":["name","history"]}'
   scripts/toolbox.sh zapi trigger.get '{"host":"zbx-target-a","search":{"description":"almost full"},"output":["description"],"selectDiscoveryData":["status"]}'
   ```

Expected: `/` keeps history `31d`; `/dev` and `/dev/shm` have `1d`. Only the `/` trigger has discovery status `0`. The two tmpfs triggers show status `1`: no longer discovered, so they are removed by the lost-resource rules.

3. Compare with interface discovery. Run `podman exec zbx-server zabbix_get -s zbx-target-a -k net.if.discovery`. Expected: `[{"{#IFNAME}":"lo"},{"{#IFNAME}":"eth0"}]`. A filter `{#IFNAME}` does not match `^lo$` is the usual first step.

[↑ Back to TOC](#table-of-contents)

### Part 5: Raw API calls with curl

`zapi` hides the HTTP details. Do one round by hand, inside the toolbox:

```bash
scripts/toolbox.sh bash -c '
U=http://127.0.0.1:8080/api_jsonrpc.php
H="Content-Type: application/json-rpc"
curl -s -H "$H" -d "{\"jsonrpc\":\"2.0\",\"method\":\"apiinfo.version\",\"params\":{},\"id\":1}" $U; echo
curl -s -H "$H" -H "Authorization: Bearer $ZBX_TOKEN" \
  -d "{\"jsonrpc\":\"2.0\",\"method\":\"host.get\",\"params\":{\"output\":[\"host\"],\"selectInterfaces\":[\"type\",\"useip\",\"ip\",\"dns\",\"port\"]},\"id\":2}" $U | jq .
curl -s -H "$H" -d "{\"jsonrpc\":\"2.0\",\"method\":\"host.get\",\"params\":{},\"auth\":\"$ZBX_TOKEN\",\"id\":3}" $U; echo
'
```

Expected:

1. `{"jsonrpc":"2.0","result":"8.0.0","id":1}`: no authentication needed.
2. Hosts with their interfaces, for example `"host": "zbx-target-a"` with `"dns": "zbx-target-a"`, `"useip": "0"`, `"port": "10050"`.
3. `"Invalid parameter \"/\": unexpected parameter \"auth\"."`: the 7.0 style, removed in 7.2, no longer works.

With a password instead of a token, `user.login` returns a session ID. Use it in the same header and end the session with `user.logout`. A script that never logs out leaves sessions behind.

[↑ Back to TOC](#table-of-contents)

### Part 6: Idempotent bulk onboarding

The script reads a CSV, looks each host up, and only creates or fixes what is missing. Without `--apply` it only prints a plan.

1. In a working directory of your choice, save this as `onboard.sh`:

   ```bash
   #!/usr/bin/env bash
   # onboard.sh - idempotent bulk onboarding for the course lab.
   # Usage (inside the toolbox): onboard.sh [--apply] < hosts.csv
   # CSV columns: host,dns,group,template   (dns or template may be "-")
   set -euo pipefail
   apply=0; [[ "${1:-}" == "--apply" ]] && apply=1

   [[ -n "${ZBX_TOKEN:-}" ]] || { echo "Set ZBX_TOKEN to an API token first" >&2; exit 1; }
   api() { zapi "$1" "$2" | jq -e 'if .error then (.error|tostring|halt_error(1)) else .result end'; }

   while IFS=, read -r host dns group template; do
     [[ -z "$host" || "$host" == \#* ]] && continue
     gid=$(api hostgroup.get "$(jq -cn --arg n "$group" '{filter:{name:[$n]},output:["groupid"]}')" | jq -r '.[0].groupid // empty')
     [[ -n "$gid" ]] || { echo "SKIP  $host: host group '$group' not found"; continue; }
     tpl='[]'
     if [[ "$template" != "-" ]]; then
       tid=$(api template.get "$(jq -cn --arg n "$template" '{filter:{host:[$n]},output:["templateid"]}')" | jq -r '.[0].templateid // empty')
       [[ -n "$tid" ]] || { echo "SKIP  $host: template '$template' not found"; continue; }
       tpl=$(jq -cn --arg t "$tid" '[{templateid:$t}]')
     fi
     existing=$(api host.get "$(jq -cn --arg h "$host" '{filter:{host:[$h]},output:["hostid"],selectHostGroups:["groupid"],selectParentTemplates:["templateid"]}')")
     hostid=$(jq -r '.[0].hostid // empty' <<<"$existing")
     if [[ -z "$hostid" ]]; then
       ifaces='[]'
       [[ "$dns" != "-" ]] && ifaces=$(jq -cn --arg d "$dns" '[{type:1,main:1,useip:0,ip:"",dns:$d,port:"10050"}]')
       params=$(jq -cn --arg h "$host" --arg g "$gid" --argjson i "$ifaces" --argjson t "$tpl" \
         '{host:$h,groups:[{groupid:$g}],interfaces:$i,templates:$t}')
       if (( apply )); then
         echo "CREATE $host -> hostid $(api host.create "$params" | jq -r '.hostids[0]')"
       else
         echo "PLAN  create $host: $params"
       fi
       continue
     fi
     missing_g=$(jq -r --arg g "$gid" '[.[0].hostgroups[].groupid] | index($g) | if . == null then "yes" else "" end' <<<"$existing")
     missing_t=""
     [[ "$tpl" != "[]" ]] && missing_t=$(jq -r --argjson t "$tpl" '[.[0].parentTemplates[].templateid] | index($t[0].templateid) | if . == null then "yes" else "" end' <<<"$existing")
     if [[ -z "$missing_g$missing_t" ]]; then
       echo "OK    $host (hostid $hostid) already onboarded"
       continue
     fi
     add=$(jq -cn --arg h "$hostid" --arg g "$gid" --argjson t "$tpl" --arg mg "$missing_g" --arg mt "$missing_t" \
       '{hosts:[{hostid:$h}]} + (if $mg=="yes" then {groups:[{groupid:$g}]} else {} end) + (if $mt=="yes" then {templates:$t} else {} end)')
     if (( apply )); then
       api host.massadd "$add" >/dev/null && echo "FIX   $host: $add"
     else
       echo "PLAN  fix $host: $add"
     fi
   done
   ```

   Existing hosts get missing groups and templates through `host.massadd`, which adds without removing anything. The script never deletes and never replaces lists.

2. Save the input as `hosts.csv` next to it:

   ```text
   # host,dns,group,template
   zbx-target-a,zbx-target-a,Course/Linux targets,Course LLD demo
   zbx-target-b,zbx-target-b,Course/Linux targets,Course LLD demo
   lab-app-01,-,Course/Linux targets,-
   ```

   `lab-app-01` has no interface. It stands for a host that will only receive trapper or active data.

3. Dry run. The script runs inside the toolbox, which has `zapi`, `jq` and your `ZBX_TOKEN`:

   ```bash
   scripts/toolbox.sh bash -c "$(cat onboard.sh)" onboard < hosts.csv
   ```

   Expected:

   ```text
   OK    zbx-target-a (hostid 10818) already onboarded
   PLAN  fix zbx-target-b: {"hosts":[{"hostid":"10819"}],"templates":[{"templateid":"10823"}]}
   PLAN  create lab-app-01: {"host":"lab-app-01","groups":[{"groupid":"22"}],"interfaces":[],"templates":[]}
   ```

   Read the plan before you go on. Nothing has changed yet.

4. Apply, then run it again:

   ```bash
   scripts/toolbox.sh bash -c "$(cat onboard.sh)" onboard --apply < hosts.csv
   scripts/toolbox.sh bash -c "$(cat onboard.sh)" onboard --apply < hosts.csv
   ```

   The first run prints `FIX` for `zbx-target-b` and `CREATE lab-app-01 -> hostid …`. The second run prints `OK` for all three lines. That second run is the proof that the script is idempotent.

5. Add a line with a group that does not exist, such as `lab-app-02,-,Course/Nope,-`. The script prints `SKIP` instead of creating the group behind your back.

[↑ Back to TOC](#table-of-contents)

### Part 7: Change an interface and link a template

`hostinterface.update` no longer exists:

```bash
scripts/toolbox.sh zapi hostinterface.update '{"interfaceid":"1","port":"10050"}'
```

Expected: `"code":-32601,"message":"Method not found.","data":"Incorrect method \"hostinterface.update\"."`

In 8.0 you send the host's **whole** interface list in `host.update`. Keep the `interfaceid` so the interface is updated and not replaced. Items that use it stay attached.

1. Read the current interface:

   ```bash
   scripts/toolbox.sh zapi host.get '{"filter":{"host":["zbx-target-a"]},"output":["hostid"],"selectInterfaces":["interfaceid","type","main","useip","ip","dns","port"]}'
   ```

   Expected: one interface such as `{"interfaceid":"81","type":"1","main":"1","useip":"0","ip":"","dns":"zbx-target-a","port":"10050"}`.

2. Change the DNS name to the fully qualified Podman name. `zbx-target-a.dns.podman` resolves to the same container:

   ```bash
   scripts/toolbox.sh zapi host.update '{"hostid":"<hostid>","interfaces":[
     {"interfaceid":"<interfaceid>","type":1,"main":1,"useip":0,"ip":"","dns":"zbx-target-a.dns.podman","port":"10050"}]}'
   ```

3. Check again with the `host.get` from step 1, adding `"available"` to `selectInterfaces`: same `interfaceid`, new `dns`, and `"available":"1"`.

If you leave an existing interface out of the array, Zabbix tries to delete it. When items still use it, the call fails; in the reference run the error was a bare `SQL statement execution has failed "DELETE FROM interface ..."`. That is a safety net, not something to rely on.

For templates, use `host.massadd` to add (as the onboarding script does) and `host.massremove` to unlink. `host.update` with `templates` **replaces** the whole list, and with `templates_clear` it also removes the linked items. Use it only when you mean exactly that.

[↑ Back to TOC](#table-of-contents)

### Part 8: Export before you change

Before any bulk change, save the current state:

```bash
scripts/toolbox.sh zapi configuration.export '{"format":"yaml","options":{"hosts":["<hostid>"]}}' \
  | scripts/toolbox.sh jq -r .result > zbx-target-a-before.yaml
head -n 20 zbx-target-a-before.yaml
```

Expected: a YAML document starting with `zabbix_export:` and `version: '8.0'`, listing the host, its groups, linked templates and interfaces.

The `options` keys are `host_groups`, `template_groups`, `hosts`, `templates`, `maps`, `mediaTypes`, `images`, `dashboards` and `global_regexes`. Export again after the change and compare the two files with `diff`. The YAML can be imported back with `configuration.import` or in the frontend.

Clean up the duplicates and the demo template when you are done, or keep them for module 09. Module 09 only needs `zbx-target-b`.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- The rule `Lab subnet agents` finds `zbx-target-a` and `zbx-target-b`, and not the PSK-only `zbx-target-c`.
- A discovery action that created disabled hosts in `Discovered/Lab`, which you reviewed, deleted, and switched off.
- `Course LLD demo` on `zbx-target-a` creates three file-system items and one trigger (for `/`). tmpfs items keep only one day of history.
- You called the API with `curl` and a Bearer header, and saw `auth` in the body rejected.
- `onboard.sh` prints a plan, applies it, and reports `OK` for every line on the second run.
- An interface changed through `host.update` with the same `interfaceid`, and a YAML export of the host.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Discovery finds nothing | *Monitoring → Discovery*; rule enabled? | Wait one full interval; the agent must allow the server IP (`ZBX_PASSIVESERVERS` covers `10.89.120.0/24`). |
| An agent is missing from discovery | Does it require PSK? | Discovery agent checks are unencrypted. Use an ICMP or TCP check, or autoregistration. |
| Discovery action creates `<name>_2` hosts | Existing host's interface type | Discovery matches by IP. Exclude known IPs in the conditions, or use IP interfaces. |
| LLD rule state *Not supported* | Rule's *Info* icon | Key typo, or the agent cannot run it; test with `zabbix_get`. |
| Too many discovered items | Raw JSON from `zabbix_get` | Tighten the filter; check the regex against every `{#FSNAME}`. |
| Override has no effect | Override filter and operation condition | Both must match; *Execute now* on the rule and wait one cycle. |
| `No permissions to call "…"` | Token's user and role | Enable the method in the role's API allow list (module 07). |
| `Not authorized.` | `ZBX_TOKEN` set and valid? | Token expired, disabled or regenerated. |
| `unexpected parameter "auth"` | Request body | Move the session or token to `Authorization: Bearer`. |
| `Incorrect method "hostinterface.…"` | Old script | Use `host.update` with the full `interfaces` array. |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can say when to use network discovery and when to use autoregistration.
- You can read raw LLD JSON and write a filter that keeps only what matters.
- Your onboarding script plans, applies, and is a no-op on the second run.
- You can update an interface without `hostinterface.*` and explain why `interfaceid` must be kept.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why did the discovery action create `zbx-target-a_2` instead of updating `zbx-target-a`?
2. Why does `zbx-target-c` not appear in discovery results?
3. What is the difference between an LLD filter and an LLD override?
4. What happens to the items of a file system that stops matching the filter?
5. Which two API calls never need permission in a role's method list?
6. Name two 8.0 API changes that break scripts written for 6.0.
7. What makes a script idempotent, and how do you prove it?
8. Why is `host.massadd` safer than `host.update` for linking a template?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Network discovery](https://www.zabbix.com/documentation/8.0/en/manual/discovery/network_discovery)
- [Zabbix 8.0: Configuring a network discovery rule](https://www.zabbix.com/documentation/8.0/en/manual/discovery/network_discovery/rule)
- [Zabbix 8.0: Action conditions](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/action/conditions)
- [Zabbix 8.0: Low-level discovery](https://www.zabbix.com/documentation/8.0/en/manual/discovery/low_level_discovery)
- [Zabbix 8.0: Discovery of mounted file systems](https://www.zabbix.com/documentation/8.0/en/manual/discovery/low_level_discovery/examples/mounted_filesystems)
- [Zabbix 8.0: Discovery of network interfaces](https://www.zabbix.com/documentation/8.0/en/manual/discovery/low_level_discovery/examples/network_interfaces)
- [Zabbix 8.0: Host prototypes](https://www.zabbix.com/documentation/8.0/en/manual/discovery/low_level_discovery/host_prototypes)
- [Zabbix 8.0: Host Wizard](https://www.zabbix.com/documentation/8.0/en/manual/config/hosts/host_wizard)
- [Zabbix 8.0: API overview](https://www.zabbix.com/documentation/8.0/en/manual/api)
- [Zabbix 8.0: host.update](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/host/update)
- [Zabbix 8.0: host.massadd](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/host/massadd)
- [Zabbix 8.0: configuration.export](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/configuration/export)
- [Zabbix 8.0: What's new](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
