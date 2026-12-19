# Module 07: Users, Permissions, and Security

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [The access model: user, group, role](#the-access-model-user-group-role)
  - [User roles and API access in 8.0](#user-roles-and-api-access-in-80)
  - [Authentication: password policy and MFA](#authentication-password-policy-and-mfa)
  - [API tokens](#api-tokens)
  - [Encrypting agent traffic with PSK](#encrypting-agent-traffic-with-psk)
  - [Maintenance windows](#maintenance-windows)
  - [Secret macros](#secret-macros)
  - [Audit log](#audit-log)
- [Lab](#lab)
  - [Part 1: Roles](#part-1-roles)
  - [Part 2: User groups and users](#part-2-user-groups-and-users)
  - [Part 3: Prove the permissions](#part-3-prove-the-permissions)
  - [Part 4: An API token for a script](#part-4-an-api-token-for-a-script)
  - [Part 5: Password policy and MFA](#part-5-password-policy-and-mfa)
  - [Part 6: PSK encryption for zbx-target-c](#part-6-psk-encryption-for-zbx-target-c)
  - [Part 7: Maintenance windows](#part-7-maintenance-windows)
  - [Part 8: A secret macro](#part-8-a-secret-macro)
  - [Part 9: Read the audit log](#part-9-read-the-audit-log)
  - [Part 10: Remove PSK before uninstalling](#part-10-remove-psk-before-uninstalling)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Explain how users, user groups and user roles combine into what a person can see and do.
- Build an operator account and a read-only stakeholder account with least privilege.
- Enable API access for a role on purpose. In 8.0 it is off for every new role.
- Set a password policy and turn on TOTP multi-factor authentication for one group.
- Issue an API token for a script and explain why it beats a stored password.
- Encrypt server-to-agent traffic with a pre-shared key delivered as a Podman secret.
- Plan maintenance windows, including the 8.0 trigger and event-name maintenance.
- Keep credentials in secret macros and find every change in the audit log.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 06](../06-alerting-actions/README.md) completed. You have the host group `Course/Linux targets` with `zbx-target-a/b/c` (module 04), the template `Course Linux baseline` (module 05) and the user `oncall` (module 06).
- The lab is running: `systemctl --user is-active zbx-core-pod.service` prints `active`.
- You know the `Admin` password you set in [module 03](../03-lab-environment/README.md). Commands below call it `$ADMIN_PW`. Set it once per shell, with a leading space so it stays out of your shell history:

  ```bash
   read -rs -p 'Admin password: ' ADMIN_PW; echo; export ADMIN_PW
  ```

[↑ Back to TOC](#table-of-contents)

## Lesson

### The access model: user, group, role

Zabbix splits access into three parts. Keep them apart in your head and permission problems become easy to debug.

```mermaid
flowchart LR
    U[User] -->|member of| G[User group]
    U -->|has exactly one| R[User role]
    G -->|Host permissions:<br/>Read-write / Read / Deny| HG[Host groups]
    G -->|Template permissions| TG[Template groups]
    G -->|"Proxy access list (8.0)"| PX[Proxies and proxy groups]
    G -->|Frontend access, MFA,<br/>enabled, debug| AUTH[Login rules]
    R -->|User type, UI elements,<br/>actions, API methods| FEAT[What screens and actions exist]
```

- **User group**: *which objects* you can see. Permissions are set per host group and template group: *Read-write*, *Read* or *Deny*. A user in several groups gets the most permissive right, except that *Deny* always wins. The group also sets *Frontend access* (System default, Internal, LDAP, Disabled), whether *Multi-factor authentication* applies, and whether the group is enabled. New in 8.0, the *Proxy access list* tab allows or denies which proxies and proxy groups members can pick.
- **User role**: *which features* exist for you: the user type, the menu sections (UI elements), the actions (acknowledge, close problems, run scripts, manage API tokens…) and the API methods. Each user has exactly one role.
- **User**: a login. It joins groups and gets one role.

A rule of thumb: groups answer "on what?", roles answer "may do what?".

[↑ Back to TOC](#table-of-contents)

### User roles and API access in 8.0

A fresh 8.0 install has four roles: *Guest role*, *User role*, *Admin role* and *Super admin role*. The *Super admin role* cannot be edited. Each role has a **User type**:

| User type | Can reach | Typical person |
|---|---|---|
| User | *Dashboards*, *Monitoring*, *Services*, *Inventory*, *Reports* | Operator, stakeholder |
| Admin | The above, plus *Data collection* and *Alerts* | Monitoring engineer |
| Super admin | Everything, including *Users* and *Administration* | Platform owner |

The type sets the ceiling. Inside it you switch off UI elements and actions you do not want. The 8.0 action list includes *Add problem comments*, *Change severity*, *Acknowledge problems*, *Suppress problems*, *Close problems*, *Execute scripts*, *Manage API tokens*, *Manage scheduled reports*, *Manage SLA*, *Invoke "Execute now" on read-only hosts*, *Change problem ranking*, *Create and edit own media*, and the new *Select "Server" for monitoring and discovery*. Some actions need a higher type. For example *Create and edit dashboards* is open to all types, but *Create and edit maintenance* needs Admin or above. 8.0 also adds *Enforce redirect after login* to send a role to a fixed page after login.

**API access changed in 8.0.** On a fresh install, every role except *Super admin role* has *API access* switched off. Any role you create also starts with API access off. To give a role API access:

1. Tick *Enabled* under *API access*.
2. Under *API methods*, choose *Allow list* or *Deny list* and add methods. An **empty allow list denies every method**. To allow all methods, add `*`. Wildcards such as `host.*` or `*.get` work too.

`apiinfo.version` and `user.login` are never filtered, so a user with API access disabled can still log in through the API. They just cannot call anything else. When you upgrade from an older version, roles that had an empty allow list are given `*` so existing scripts keep working. Review them after the upgrade.

[↑ Back to TOC](#table-of-contents)

### Authentication: password policy and MFA

*Users → Authentication* holds the global login rules.

- **Password policy** (tab *Authentication*): *Minimum password length* (default 8, maximum 70), *Password must contain* (upper and lower case, a digit, a special character) and *Avoid easy-to-guess passwords*. It is checked when a password is set or changed. Existing passwords are not re-checked, so after you tighten the policy, have people change their passwords. Zabbix only uses the first 72 characters of a password.
- **Multi-factor authentication** (tab *MFA settings*): tick *Enable multi-factor authentication* and add a method. *TOTP* works with any authenticator app; you choose the hash (SHA-1, SHA-256, SHA-512) and the code length (6 or 8). *Duo Universal Prompt* is the other choice. You switch MFA on **per user group** with that group's *Multi-factor authentication* field. At their next login each member sees a QR code and enrols.

Roll MFA out group by group. Never start with the group that holds your only Super admin. If enrolment goes wrong you lock yourself out.

[↑ Back to TOC](#table-of-contents)

### API tokens

A script can log in with `user.login` and a password, but then:

- The password sits in the script or its environment, and it is the same secret that opens the frontend.
- Every run creates a new session and a *Login* entry in the audit log. The course `zapi` helper does exactly this when no token is set.
- Changing the password breaks every script at once.

An **API token** is a separate credential bound to one user. It carries that user's role and group permissions and nothing more. You can give it an expiry date, disable it, regenerate it or delete it without touching the user's password, and *Users → API tokens* shows when it was last used. The token value is shown **once**, when it is created. Send it in the `Authorization: Bearer <token>` header.

```mermaid
sequenceDiagram
    participant S as Script
    participant API as Zabbix API
    Note over S,API: Password login (avoid in scripts)
    S->>API: user.login (username, password)
    API-->>S: session ID (new session, audit "Login")
    S->>API: host.get + Bearer session ID
    Note over S,API: API token (preferred)
    S->>API: host.get + Bearer token
    API-->>S: result (role and group rules applied)
```

[↑ Back to TOC](#table-of-contents)

### Encrypting agent traffic with PSK

By default server, proxy and agent talk in clear text. Zabbix supports TLS with certificates or with a **pre-shared key (PSK)**. A PSK is a pair:

- **PSK identity**: a name, sent in clear text during the handshake. It is not secret, so do not put anything sensitive in it.
- **PSK value**: at least 32 hexadecimal characters (128 bits). Use 64 (256 bits). On the agent it lives in a file that only the `zabbix` user can read.

Encryption is set in both directions. *Connections to host* covers passive checks (server → agent). *Connections from host* covers active checks (agent → server) and lists what the server accepts. On the agent the matching settings are `TLSConnect` and `TLSAccept`.

In this lab the PSK file reaches the agent as a **Podman secret mounted as a file**. There is no bind mount and no key in the image. A Quadlet drop-in adds the secret and the four `ZBX_TLS*` variables to the existing `zbx-target-c` unit without editing the repo's unit file.

```mermaid
flowchart LR
    GEN[Random 32 bytes as hex] -->|podman secret create| SEC[(Secret zbx-target-c-psk)]
    SEC -->|"Secret= in drop-in<br/>mounted at /run/secrets, mode 0400"| AG[zbx-target-c agent2]
    SEC -->|value pasted into host Encryption tab| DB[(Zabbix DB)]
    SRV[zbx-server] <-->|TLS PSK, identity<br/>PSK zbx-target-c 001| AG
```

Network discovery uses unencrypted agent checks, so a PSK-only agent no longer answers discovery. Module 08 shows this.

[↑ Back to TOC](#table-of-contents)

### Maintenance windows

A maintenance period tells Zabbix that silence or noise is planned. Create it in *Data collection → Maintenance*.

| Maintenance type | Data | Problems | Actions |
|---|---|---|---|
| With data collection | Collected and stored | Created, shown as suppressed | Suppressed if the action has *Pause operations for suppressed problems* ticked |
| No data collection | Received by server/proxy but **dropped** | Not evaluated from new data | None |

Each period has *Active since* / *Active till* (the outer window) and one or more *Periods* (*One time only*, *Daily*, *Weekly*, *Monthly*). A maintenance whose start is still in the future shows the state **Upcoming** (older versions called it "Approaching").

The scope can be host groups, hosts and tags. New in 8.0:

- **Triggers**: suppress problems of the chosen triggers, whatever the host's maintenance state.
- **Event name**: suppress problems whose name *contains* or *does not contain* a string.
- **On-demand maintenance**: in *Monitoring → Problems*, click a problem name. The event menu offers a maintenance for that host, trigger, event name or tags, starting now. The problem update form offers it too.

Trigger, event-name and tag scopes need *With data collection*. In the event details the suppression reason is shown: orange for maintenance, grey for manual suppression.

[↑ Back to TOC](#table-of-contents)

### Secret macros

User macros come in three types:

| Type | Stored | Shown in the frontend and API | Use for |
|---|---|---|---|
| Text | Plain | Yes | Thresholds, paths, names |
| Secret text | In the Zabbix DB | Masked. After saving you can only *Set new value* | Passwords, community strings, API keys |
| Vault secret | In HashiCorp Vault or CyberArk | Path only | Organisations with a vault |

Secret values are resolved only where they are needed, for example in item parameters or a webhook. The documentation rules them out in trigger expressions, and URLs that contain a secret macro are not resolved. A secret macro protects the value from people *reading the configuration*. It does not protect it from someone who can edit an item and send the value elsewhere, so pair it with tight permissions.

[↑ Back to TOC](#table-of-contents)

### Audit log

*Reports → Audit log* records who changed what, from where and when: logins, failed logins, logouts and every create, update or delete through the frontend or the API. Each change has a *Details* view showing old and new values. Logging is controlled in *Administration → Audit log* (*Enable audit logging*, plus a housekeeping period). The list can be filtered by user, resource and action and exported as CSV.

[↑ Back to TOC](#table-of-contents)

## Lab

All UI paths are in the frontend at <http://127.0.0.1:12200>. API commands run in the toolbox container, which is part of the pod. Toolbox commands take the Admin password from `ZBX_PASSWORD`, so export it once (after setting `ADMIN_PW` in the prerequisites):

```bash
export ZBX_PASSWORD="$ADMIN_PW"
```

### Part 1: Roles

1. Go to *Users → User roles* and open *User role*. Under *API access* note that *Enabled* is not ticked. Do the same for *Admin role*. In 8.0 only *Super admin role* has API access out of the box.
2. Click *Create user role*:
   - *Name* `Course stakeholder role`, *User type* **User**.
   - Under *Access to UI elements* leave *Dashboards*, *Monitoring → Problems*, *Hosts* and *Latest data*, and *Reports → Availability report*. Untick the rest.
   - Under *Access to actions* untick every action. A stakeholder only looks.
   - Leave *API access* off. Click *Add*.
3. Click *Create user role* again:
   - *Name* `Course operator role`, *User type* **User**.
   - Keep the monitoring UI elements.
   - Under *Access to actions* keep *Acknowledge problems*, *Add problem comments*, *Suppress problems* and *Create and edit dashboards*. Untick *Execute scripts* and *Close problems*.
   - Under *API access* tick *Enabled*, choose *API methods* **Allow list** and add `host.get`, `item.get`, `history.get`, `problem.get`, `event.get` and `event.acknowledge`. Click *Add*.

The same two roles through the API:

```bash
scripts/toolbox.sh zapi role.create '{"name":"Course stakeholder role","type":1,
  "rules":{"api.access":0,"actions.default_access":0}}'
scripts/toolbox.sh zapi role.create '{"name":"Course operator role","type":1,
  "rules":{"api.access":1,"api.mode":1,
    "api":["host.get","item.get","history.get","problem.get","event.get","event.acknowledge"],
    "actions":[{"name":"edit_dashboards","status":1},{"name":"execute_scripts","status":0},{"name":"close_problems","status":0}]}}'
```

`api.mode` `1` means allow list. Expected output: `{"jsonrpc":"2.0","result":{"roleids":["5"]},"id":1}` (your IDs may differ).

[↑ Back to TOC](#table-of-contents)

### Part 2: User groups and users

1. *Users → User groups → Create user group*:
   - *Group name* `Course operators`.
   - *Host permissions* tab: add `Course/Linux targets` with **Read**. Operators acknowledge problems; they do not change configuration.
   - Click *Add*.
2. Create the group `Course stakeholders` the same way, also with **Read** on `Course/Linux targets`.
3. *Users → Users → Create user*:
   - *Username* `operator1`, *Groups* `Course operators`, a password of at least 12 characters with mixed case, a digit and a symbol.
   - *Permissions* tab: *Role* `Course operator role`.
   - Click *Add*.
4. Create `viewer1` in `Course stakeholders` with *Role* `Course stakeholder role`.
5. Open `operator1` again, tab *Permissions*. Zabbix shows the effective result: role, user type and the host groups with their rights.

Through the API (look up the group and role IDs first):

```bash
scripts/toolbox.sh zapi hostgroup.get '{"filter":{"name":["Course/Linux targets"]},"output":["groupid"]}'
scripts/toolbox.sh zapi usergroup.create '{"name":"Course operators","hostgroup_rights":[{"id":"<groupid>","permission":2}]}'
scripts/toolbox.sh zapi user.create '{"username":"operator1","passwd":"<strong password>","roleid":"<operator roleid>","usrgrps":[{"usrgrpid":"<usrgrpid>"}]}'
```

In `hostgroup_rights` the permission is `0` deny, `2` read, `3` read-write.

[↑ Back to TOC](#table-of-contents)

### Part 3: Prove the permissions

1. Open a private browser window and log in as `viewer1`. The menu only shows *Dashboards*, *Monitoring* and *Reports*. *Monitoring → Hosts* lists only `zbx-target-a/b/c`; `Zabbix server` is invisible. A problem has no *Update* option.
2. Log in as `operator1`. You can acknowledge a problem but there is no *Data collection* menu.
3. Try the API as each user. Login always works; the method filter decides the rest:

   ```bash
   ZBX_USER=viewer1 ZBX_PASSWORD='<viewer1 password>' \
     scripts/toolbox.sh zapi host.get '{"output":["host"]}'
   ```

   Expected: `"error":{"code":-32500,"message":"Application error.","data":"No permissions to call \"host.get\"."}`

   ```bash
   ZBX_USER=operator1 ZBX_PASSWORD='<operator1 password>' \
     scripts/toolbox.sh zapi host.get '{"output":["host"]}'
   ```

   Expected: only the three targets, no `Zabbix server`.

   ```bash
   ZBX_USER=operator1 ZBX_PASSWORD='<operator1 password>' \
     scripts/toolbox.sh zapi hostgroup.get '{"output":["name"]}'
   ```

   Expected: `No permissions to call "hostgroup.get".` because it is not on the allow list.

[↑ Back to TOC](#table-of-contents)

### Part 4: An API token for a script

1. *Users → API tokens → Create API token*:
   - *Name* `operator1 report script`, *User* `operator1`.
   - Tick *Set expiration date and time* and enter `2028-01-01 00:00:00`.
   - Click *Add*.
2. Zabbix shows the *Auth token* once. Copy it now. Then put it into the shell without it showing up in your history:

   ```bash
   read -rs -p 'Token: ' ZBX_TOKEN; echo; export ZBX_TOKEN
   scripts/toolbox.sh zapi problem.get '{"output":["name","severity"],"recent":true}'
   ```

   With `ZBX_TOKEN` set, `zapi` sends `Authorization: Bearer <token>` and skips `user.login`. Expected: a `result` array (possibly empty).
3. Back in *Users → API tokens*, the *Last accessed at* column now has a time.
4. Try a method outside the allow list with the token, for example `zapi user.get`. It fails in the same way. The token can do no more than its user.
5. Open the token, click *Regenerate*, and run step 2 again with the old value: it fails with *Not authorized*. This is how you rotate a token that leaked.

Through the API the token is created in two steps. It is only usable after `token.generate`:

```bash
unset ZBX_TOKEN   # back to Admin
scripts/toolbox.sh zapi token.create '{"name":"operator1 nightly","userid":"<operator1 userid>","expires_at":"1830297600"}'
scripts/toolbox.sh zapi token.generate '["<tokenid>"]'
```

`1830297600` is `2028-01-01 00:00:00` UTC as a Unix timestamp.

[↑ Back to TOC](#table-of-contents)

### Part 5: Password policy and MFA

1. *Users → Authentication*, tab *Authentication*. Set *Minimum password length* `12`. Tick all three *Password must contain* boxes and *Avoid easy-to-guess passwords*. Click *Update*.
2. Try to set `viewer1`'s password to `password123`. The form refuses it and lists the rules it breaks.
3. Tab *MFA settings*: tick *Enable multi-factor authentication*, then *Add* a method. *Type* **TOTP**, *Name* `Course TOTP`, *Hash function* **SHA-1**, *Code length* **6**. Click *Add*, then *Update*. SHA-1 with 6 digits works with every authenticator app.
4. *Users → User groups → Course operators*: set *Multi-factor authentication* to `Course TOTP` and click *Update*. Leave `Zabbix administrators` alone, so `Admin` cannot be locked out.
5. Log in as `operator1` in a private window. After the password a QR code and a secret appear. Scan it with an authenticator app and enter the code.
6. To reset a user who lost their phone, clear their TOTP secret. They enrol again at the next login:

   ```bash
   scripts/toolbox.sh zapi user.get '{"filter":{"username":["operator1"]},"output":["userid"]}'
   scripts/toolbox.sh zapi user.resettotp '["<operator1 userid>"]'
   ```

   Expected: `{"jsonrpc":"2.0","result":{"userids":["3"]},"id":1}` (your ID may differ).

[↑ Back to TOC](#table-of-contents)

### Part 6: PSK encryption for zbx-target-c

The steps run in this order: create the key, give it to the agent, then tell the server. In between, the agent refuses the server, and you will see that in the logs.

1. Create a 256-bit key as a Podman secret. The toolbox reads 32 random bytes and prints them as hex; Podman reads the secret from stdin. The key never touches a file:

   ```bash
   scripts/toolbox.sh sh -c 'head -c 32 /dev/urandom | od -An -tx1 | tr -d " \n"' \
     | podman secret create zbx-target-c-psk -
   podman secret ls --filter name=zbx-target-c-psk
   ```

2. Add a Quadlet drop-in for `zbx-target-c`. The repo's unit stays untouched; the drop-in sits next to the installed unit:

   ```bash
   mkdir -p ~/.config/containers/systemd/course-zabbix/zbx-target-c.container.d
   cat > ~/.config/containers/systemd/course-zabbix/zbx-target-c.container.d/10-psk.conf <<'EOF'
   [Container]
   Secret=zbx-target-c-psk,type=mount,target=/run/secrets/zbx-target-c.psk,mode=0400,uid=1997
   Environment=ZBX_TLSCONNECT=psk
   Environment=ZBX_TLSACCEPT=psk
   Environment="ZBX_TLSPSKIDENTITY=PSK zbx-target-c 001"
   Environment=ZBX_TLSPSKFILE=/run/secrets/zbx-target-c.psk
   EOF
   systemctl --user daemon-reload
   systemctl --user restart zbx-target-c.service
   ```

   `uid=1997` is the `zabbix` user in the agent image, and `mode=0400` makes the file readable by that user only.

3. Check that the secret arrived as a file and not in an environment variable:

   ```bash
   podman exec zbx-target-c ls -l /run/secrets/zbx-target-c.psk
   ```

   Expected: `-r-------- 1 zabbix root 64 … /run/secrets/zbx-target-c.psk`

4. Watch the agent refuse the still-unencrypted server:

   ```bash
   podman logs --since 2m zbx-target-c 2>&1 | tail -n 5
   ```

   Expected lines: `cannot accept unencrypted connection` for passive checks, and `ssl/tls alert handshake failure` with `active check configuration update ... started to fail` for active checks. In *Data collection → Hosts* the agent interface of `zbx-target-c` turns red.

5. Show the key once, so you can paste it into the frontend. Copy it and clear the terminal afterwards:

   ```bash
   podman secret inspect --showsecret --format '{{.SecretData}}' zbx-target-c-psk; echo
   ```

6. *Data collection → Hosts → zbx-target-c*, tab **Encryption**:
   - *Connections to host*: **PSK**.
   - *Connections from host*: untick *No encryption*, tick **PSK**.
   - *PSK identity*: `PSK zbx-target-c 001` (exactly as in the drop-in).
   - *PSK*: paste the 64 hex characters.
   - Click *Update*.

7. Within about a minute the agent log shows `active check configuration update from [zbx-server:10051] is working again`, and the interface turns green.

8. Prove both sides from the server container. Without encryption:

   ```bash
   podman exec zbx-server zabbix_get -s zbx-target-c -k agent.ping
   ```

   Expected: `zabbix_get [...]: Get value error: cannot read from socket: [104] Connection reset by peer`.

   With PSK, feeding the key through stdin so it is never written to disk:

   ```bash
   podman secret inspect --showsecret --format '{{.SecretData}}' zbx-target-c-psk \
     | podman exec -i zbx-server zabbix_get -s zbx-target-c -k agent.version \
         --tls-connect=psk --tls-psk-identity="PSK zbx-target-c 001" --tls-psk-file=/dev/stdin
   ```

   Expected: `8.0.0`.

The drop-in stays in `~/.config/containers/systemd/course-zabbix/` until you remove it, even across `scripts/stop.sh` and `scripts/start.sh`. Part 10 shows how to remove it.

[↑ Back to TOC](#table-of-contents)

### Part 7: Maintenance windows

1. *Data collection → Maintenance → Create maintenance period*:
   - *Name* `Course patch window`, *Maintenance type* **With data collection**.
   - *Active since* now, *Active till* tomorrow.
   - *Periods → Add*: *Period type* **One time only**, *Date* 10 minutes from now (format `yyyy-MM-dd HH:mm`), *Maintenance period length* 30 minutes.
   - *Hosts*: `zbx-target-c`.
   - Click *Add*.
2. The list shows the state **Upcoming**. After the start time it changes to **Active**, and `zbx-target-c` gets an orange wrench icon in *Monitoring → Hosts*.
3. While it is active, cause a problem: `systemctl --user stop zbx-target-c.service`. After about 3 minutes *Agent on zbx-target-c is unreachable* appears in *Monitoring → Problems* only when *Show suppressed problems* is ticked in the filter. Open the event: the suppression reason names `Course patch window`. Start the agent again with `systemctl --user start zbx-target-c.service`.
4. Open your module 06 action (*Alerts → Actions → Trigger actions*) and check *Pause operations for suppressed problems*. When ticked, no notification is sent during maintenance.
5. On-demand trigger maintenance (8.0): in *Monitoring → Problems* click the name of any problem on `zbx-target-a` or `zbx-target-b`. In the event menu pick the maintenance option for **this trigger**, set the length and confirm. *Data collection → Maintenance* now lists a new period with the trigger under *Triggers*. Only that trigger is suppressed; the rest of the host still alerts.

The same trigger maintenance through the API (start now, 30 minutes):

```bash
NOW=$(date +%s)
scripts/toolbox.sh zapi maintenance.create "{\"name\":\"Mute one trigger\",\"maintenance_type\":0,
  \"active_since\":$NOW,\"active_till\":$((NOW+86400)),
  \"triggers\":[{\"triggerid\":\"<triggerid>\"}],
  \"timeperiods\":[{\"timeperiod_type\":0,\"start_date\":$NOW,\"period\":1800}]}"
```

`maintenance_type` `0` is with data collection. Trigger maintenance requires it.

[↑ Back to TOC](#table-of-contents)

### Part 8: A secret macro

1. *Data collection → Hosts → zbx-target-c*, tab *Macros*. Add `{$DB.PASSWORD}` with value `s3cr3t-Value`. Open the type drop-down next to the value and choose **Secret text**. Click *Update*.
2. Open the tab again: the value shows as `******`, and the only option is *Set new value*.
3. Ask the API:

   ```bash
   scripts/toolbox.sh zapi usermacro.get '{"hostids":"<zbx-target-c hostid>","output":"extend"}'
   ```

   Expected: the macro with `"type":"1"` and **no** `value` field. Even Super admin cannot read it back.
4. Keep secret macros out of trigger expressions. The documentation rules them out there, and the API does not stop you from saving such a trigger, so the rule is on you. Use text macros for thresholds and secret macros for credentials.

[↑ Back to TOC](#table-of-contents)

### Part 9: Read the audit log

1. *Administration → Audit log*: check that *Enable audit logging* is ticked.
2. *Reports → Audit log*. Filter *Users* = `Admin` and look at the last hour. You will find:
   - *Add* on *User role*, *User group*, *User*, *API token* and *Maintenance*.
   - *Update* on *Host* for the encryption change. *Details* shows `tls_connect` and `tls_accept` changing but never the PSK value.
   - Many *Login* entries for `Admin`. These come from every `zapi` call made without a token. With `ZBX_TOKEN` set there are none. This is the clearest argument for tokens.
3. Filter *Users* = `viewer1` and find the API login from Part 3.
4. The same data through the API:

   ```bash
   scripts/toolbox.sh zapi auditlog.get '{"output":["clock","username","action","resourcetype","resourcename"],"sortfield":"clock","sortorder":"DESC","limit":10}'
   ```

   `action` `0` is add, `1` update, `2` delete, `8` login; `resourcetype` `45` is an API token.

[↑ Back to TOC](#table-of-contents)

### Part 10: Remove PSK before uninstalling

Keep PSK on `zbx-target-c` for module 08: it shows why discovery cannot see encrypted agents. Before you run `scripts/uninstall.sh`, undo it. The uninstall check reports any leftover `zbx-*` secret and exits with an error.

1. *Data collection → Hosts → zbx-target-c*, tab *Encryption*: set both directions to *No encryption* and click *Update*.
2. Remove the drop-in and the secret, then restart the agent:

   ```bash
   rm -f ~/.config/containers/systemd/course-zabbix/zbx-target-c.container.d/10-psk.conf
   rmdir ~/.config/containers/systemd/course-zabbix/zbx-target-c.container.d 2>/dev/null || true
   systemctl --user daemon-reload
   systemctl --user restart zbx-target-c.service
   podman secret rm zbx-target-c-psk
   ```

3. `podman exec zbx-server zabbix_get -s zbx-target-c -k agent.ping` prints `1` again.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- Two new roles: `Course stakeholder role` (no actions, no API) and `Course operator role` (acknowledge and comment, API allow list).
- `viewer1` sees only the three targets and cannot call `host.get`. `operator1` sees the targets, can acknowledge, and can call the six allowed methods.
- An API token for `operator1` with an expiry date and a *Last accessed at* time.
- A 12-character password policy and TOTP MFA for `Course operators`.
- `zbx-target-c` reachable only with PSK: plain `zabbix_get` fails, PSK `zabbix_get` returns `8.0.0`, and the host interface is green.
- A host maintenance that went from **Upcoming** to **Active**, and a trigger-only maintenance.
- A secret macro the API will not return.
- Audit log entries for every step.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| `No permissions to call "host.get"` for a user who should have it | *Users → User roles → role → API access* | Tick *Enabled*; add the method or `*` to the allow list. An empty allow list denies everything. |
| User sees no hosts at all | *Users → Users → user → Permissions* tab | Add a host-group permission in one of the user's groups; check for a *Deny* in another group. |
| `Not authorized` with a token | *Users → API tokens* | Token disabled, expired or regenerated; its user disabled or in a disabled group. |
| Locked out by MFA | Is the user in a group with MFA? | As `Admin`, run `user.resettotp` for the user (Part 5), or set the group's *Multi-factor authentication* to *Disabled*. |
| Agent log: `cannot accept unencrypted connection` | Host *Encryption* tab | *Connections to host* must be PSK. |
| Agent log: `handshake failure` | Identity and key on both sides | The identity must match character for character, including spaces. Compare the key with `podman secret inspect --showsecret`. |
| `zbx-target-c` will not start after the drop-in | `systemctl --user status zbx-target-c.service` | The secret must exist (`podman secret ls`); check the drop-in for typos; run `daemon-reload` after edits. |
| PSK file unreadable in the container | `podman exec zbx-target-c ls -l /run/secrets/` | The secret line needs `uid=1997` and `mode=0400`. |
| `scripts/uninstall.sh` reports a leftover secret | `podman secret ls` | Do Part 10, then run uninstall again. |
| Maintenance never becomes Active | *Active since/till* and period date | The period must lie inside the outer window. Times are in the frontend user's time zone. |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can explain why `operator1` sees `zbx-target-b` (group) and can acknowledge (role), and which object you would change to take either away.
- A colleague asks for "API access" for a dashboard script. You create a token for a dedicated user whose role allows only the methods it needs.
- You can explain how you would rotate the PSK of `zbx-target-c` with the steps from the PSK lab: create a new secret, restart the agent, then update the host's *Encryption* tab.
- You know the difference between host maintenance with and without data collection, and when to use trigger maintenance instead.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. A user is in two groups. One gives *Read-write* on `Course/Linux targets`, the other *Deny*. What can they do with `zbx-target-a`?
2. A new role has *API access* enabled and an empty allow list. Which methods can its users call?
3. Name three reasons to give a script an API token instead of a password.
4. Which part of a PSK pair is secret, and where must each part be configured?
5. Why does network discovery fail to find a PSK-only agent?
6. What happens to item values that arrive during a *No data collection* maintenance?
7. Where should a secret macro not be used, and what does a secret macro not protect against?
8. Where would you look to find who disabled a host yesterday?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: User groups](https://www.zabbix.com/documentation/8.0/en/manual/config/users_and_usergroups/usergroup)
- [Zabbix 8.0: Permissions](https://www.zabbix.com/documentation/8.0/en/manual/config/users_and_usergroups/permissions)
- [Zabbix 8.0: User roles](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/users/user_roles)
- [Zabbix 8.0: Authentication](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/users/authentication)
- [Zabbix 8.0: MFA settings](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/users/authentication/mfa)
- [Zabbix 8.0: API tokens](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/users/api_tokens)
- [Zabbix 8.0: API token methods](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/token)
- [Zabbix 8.0: Role object (API rules)](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/role/object)
- [Zabbix 8.0: Encryption](https://www.zabbix.com/documentation/8.0/en/manual/encryption)
- [Zabbix 8.0: Using pre-shared keys](https://www.zabbix.com/documentation/8.0/en/manual/security/using_pre_shared_keys)
- [Zabbix 8.0: Maintenance](https://www.zabbix.com/documentation/8.0/en/manual/maintenance)
- [Zabbix 8.0: User macros](https://www.zabbix.com/documentation/8.0/en/manual/config/macros/user_macros)
- [Zabbix 8.0: Secret user macros](https://www.zabbix.com/documentation/8.0/en/manual/config/macros/secret_macros)
- [Zabbix 8.0: Audit log](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/reports/audit_log)
- [Podman: Quadlet `Secret=` option](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
