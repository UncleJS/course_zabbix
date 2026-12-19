# Module 06: Alerting and Actions

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [Triggers, actions and media](#triggers-actions-and-media)
  - [Message content and macros](#message-content-and-macros)
  - [Escalations and recovery](#escalations-and-recovery)
  - [Alert quality and fatigue](#alert-quality-and-fatigue)
- [Lab](#lab)
  - [Part 1: Webhook media type](#part-1-webhook-media-type)
  - [Part 2: Media for a user](#part-2-media-for-a-user)
  - [Part 3: Trigger action](#part-3-trigger-action)
  - [Part 4: Fire and verify](#part-4-fire-and-verify)
  - [Part 5: Tune](#part-5-tune)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Build a webhook media type that posts a structured payload to the lab's receiver.
- Assign media to a user and test delivery.
- Create a trigger action with conditions, escalation steps, recovery and update operations.
- Verify delivery through the receiver logs and *Reports → Action log*.
- Tune notifications so they stay actionable.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 05](../05-templates-dashboards/README.md) completed (triggers on all three targets from the template).
- The webhook sink is running: `systemctl --user status zbx-webhook-sink.service`, and http://127.0.0.1:12209/ loads.

[↑ Back to TOC](#table-of-contents)

## Lesson

### Triggers, actions and media

Detecting a problem and telling someone are separate steps. A **trigger** creates events. An **action** decides which events cause which **operations**. An operation sends a message through a **media type** to a user's **media** (a concrete address such as an email, a chat ID or a webhook parameter), or runs a remote command.

```mermaid
flowchart LR
    EV[Event] --> C{Action conditions}
    C -- match --> OP[Operations by step]
    OP --> MT[Media type]
    MT --> UM[User media: Send to]
    UM --> DEST[Destination]
    C -- no match --> X[No notification]
```

A **webhook** media type runs a JavaScript function inside the server, so any HTTP API (chat, ticketing, paging) can be a destination. In this lab the destination is a small receiver in the same pod that prints each request to its log. Because the server and the sink share the pod network, the URL is `http://127.0.0.1:8090/zabbix`.

[↑ Back to TOC](#table-of-contents)

### Message content and macros

A useful alert answers: **what, where, how bad, since when, what next.** Use macros so the message is built from the event:

| Macro | Value |
|---|---|
| `{EVENT.ID}` | Event identifier, handy for linking |
| `{EVENT.NAME}` | Problem name |
| `{EVENT.SEVERITY}` | Severity name |
| `{EVENT.STATUS}` | Text state of the event: `PROBLEM` while open, the resolved state once it recovers |
| `{EVENT.VALUE}` | `1` for problem, `0` for recovery |
| `{EVENT.TIME}`, `{EVENT.DATE}` | When the problem started |
| `{EVENT.RECOVERY.TIME}`, `{EVENT.RECOVERY.DATE}` | When it recovered (empty on problem) |
| `{HOST.NAME}` | Host the event is for |
| `{TRIGGER.DESCRIPTION}` | The trigger's description: your first diagnostic step |
| `{TRIGGER.URL}` | Link to a runbook, if set |

Zabbix 8.0 **dropped** a set of long-deprecated macros, so templates and messages copied from older material may break:

| Dropped in 8.0 | Use instead |
|---|---|
| `{TRIGGER.COMMENT}` | `{TRIGGER.DESCRIPTION}` |
| `{TRIGGER.KEY}` | `{ITEM.KEY}` |
| `{HOSTNAME<1-9>}` | `{HOST.HOST<1-9>}` |
| `{IPADDRESS<1-9>}` | `{HOST.IP<1-9>}` |
| `{STATUS}` | `{TRIGGER.STATUS}` (or `{EVENT.STATUS}` for the event's own state) |
| `{USER.ALIAS}` | `{USER.USERNAME}` |
| `{ACK.DATE}`, `{ACK.TIME}`, `{ACK.MESSAGE}` | `{EVENT.UPDATE.DATE}`, `{EVENT.UPDATE.TIME}`, `{EVENT.UPDATE.MESSAGE}` |
| `{EVENT.ACK.HISTORY}` | `{EVENT.UPDATE.HISTORY}` |
| `{PROFILE.*}` | `{INVENTORY.*}` |

If a notification arrives with the literal text of a macro, suspect a dropped one.

Also new in 8.0: the official HTTP templates and webhook media types **verify TLS certificates by default**, controlled by the macro `{$HTTP.TLS.VERIFY}` (`full`, `peer` or `none`). Upgrading does not replace media types you already have, so re-import them to get this behaviour. In your own webhook scripts, `new HttpRequest()` still does **not** verify certificates unless you ask for it with `new HttpRequest({SSLVerifyPeer: true, SSLVerifyHost: true})`. Our sink speaks plain HTTP, so there is nothing to verify; for real HTTPS destinations turn verification on.

[↑ Back to TOC](#table-of-contents)

### Escalations and recovery

An action's **operations** are numbered **steps**. Each step has a duration (the *Default operation step duration*, 1h unless you change it, minimum 60s; the lab uses 1 minute) and can notify different people. Step 1 might notify the on-call engineer, step 2 the team lead after 15 minutes, step 3 a manager. Escalation stops when the problem recovers. Acknowledging does **not** stop it by itself: give an operation the condition *Event is not acknowledged* if it should be skipped once someone has acknowledged the problem.

```mermaid
sequenceDiagram
    participant Z as Zabbix
    participant O as On-call
    participant L as Team lead
    Z->>O: Step 1 (0 min) PROBLEM
    Note over Z: Step duration passes, still open
    Z->>L: Step 2 (+1 min) PROBLEM
    Note over Z: Recovery
    Z->>O: Recovery message
    Z->>L: Recovery message
```

The *Operations* tab of an action has two more lists besides the escalation steps: **Recovery operations** (run once when the problem resolves) and **Update operations** (run when someone acknowledges, comments, changes severity or closes the problem; the user who made the update is not notified about their own change). Neither escalates. Always test the recovery message, not just the problem message.

Two checkboxes on the same tab matter in practice: *Pause operations for symptom problems* (with cause and symptom grouping, only the cause keeps escalating) and *Pause operations for suppressed problems* (hold escalation while the host is in maintenance and continue afterwards).

[↑ Back to TOC](#table-of-contents)

### Alert quality and fatigue

- Trigger first, notify second: a bad trigger cannot be rescued by clever routing.
- Notify on **High and above** by default; show lower severities on dashboards.
- Escalate on time and impact, not on every repeat.
- Include host, severity, symptom and next step in every message.
- Review the *Action log* weekly and remove or retune anything nobody acted on.

[↑ Back to TOC](#table-of-contents)

## Lab

### Part 1: Webhook media type

1. Open *Alerts → Media types → Create media type*.
2. Fill in: *Name* `Course webhook`, *Type* **Webhook**.
3. Add these *Parameters* (name → value):

   | Name | Value |
   |---|---|
   | `url` | `http://127.0.0.1:8090/zabbix` |
   | `event_id` | `{EVENT.ID}` |
   | `event_name` | `{EVENT.NAME}` |
   | `severity` | `{EVENT.SEVERITY}` |
   | `host` | `{HOST.NAME}` |
   | `status` | `{EVENT.STATUS}` |
   | `value` | `{EVENT.VALUE}` |
   | `started` | `{EVENT.DATE} {EVENT.TIME}` |
   | `recovered` | `{EVENT.RECOVERY.DATE} {EVENT.RECOVERY.TIME}` (in a problem message these macros are not resolved, so the sink shows the literal text; that is expected) |
   | `description` | `{TRIGGER.DESCRIPTION}` |
   | `to` | `{ALERT.SENDTO}` |

4. Paste this *Script*:

   ```javascript
   try {
       var params = JSON.parse(value);
       var request = new HttpRequest();
       request.addHeader('Content-Type: application/json');

       var payload = {
           event_id: params.event_id,
           event: params.event_name,
           severity: params.severity,
           host: params.host,
           status: params.status,
           value: params.value,
           started: params.started,
           recovered: params.recovered,
           description: params.description,
           to: params.to
       };

       var response = request.post(params.url, JSON.stringify(payload));
       var code = request.getStatus();

       if (code < 200 || code >= 300) {
           throw 'sink returned HTTP ' + code + ': ' + response;
       }
       return 'OK ' + code;
   }
   catch (error) {
       Zabbix.log(3, 'course webhook failed: ' + error);
       throw 'Course webhook failed: ' + error;
   }
   ```

5. On the *Message templates* tab add one entry each for *Problem*, *Problem recovery* and *Problem update*. The webhook builds its payload from parameters, so the subject and message can be short, for example subject `{EVENT.STATUS}: {EVENT.NAME}` and message `{EVENT.NAME} on {HOST.NAME} ({EVENT.SEVERITY})`. Click *Add*.
6. In the media type list click *Test* in the `Course webhook` row. The test form lists every parameter with its macro. Unresolved macros make the test fail, so replace each macro with a sample value (for example `event_name` = `Test problem`, `severity` = `High`, `to` = `ops`), keep `url` as it is, and click *Test*. Expect *Media type test successful* with `OK 200` (the script's return value) in the *Response* field. *Open log* shows the script's log lines if the test fails.
7. Check the receiver saw it:

   ```bash
   podman logs --tail 20 zbx-webhook-sink
   ```

   You should see a JSON body with the sample values. Open http://127.0.0.1:12209/ to see the same.

[↑ Back to TOC](#table-of-contents)

### Part 2: Media for a user

1. Create a user for notifications so you do not edit `Admin`: *Users → Users → Create user*, *Username* `oncall`, a new password, *Groups* `Zabbix administrators`; on the *Permissions* tab choose *Role* `Admin role`.
2. On the *Media* tab click *Add*: *Type* `Course webhook`, *Send to* `oncall`, *When active* `1-7,00:00-24:00`, *Use if severity*: all (or at least High and Disaster). Click *Add* in the media form, then *Add* to create the user.
3. Give `oncall` read access to the host group: *Users → User groups → Zabbix administrators → Host permissions* must include `Course/Linux targets` with at least *Read*. Without it the user is not told about those hosts' problems.
4. Since Zabbix 7.4 users can manage their own media by default: *User settings → Profile*, *Media* tab. The role option *Create and edit own media* controls this, so a user can fix their own address without an administrator.

[↑ Back to TOC](#table-of-contents)

### Part 3: Trigger action

1. Open *Alerts → Actions → Trigger actions → Create action*.
2. *Name*: `Notify on-call: high problems`.
3. *Conditions* (all must match, type of calculation *And*):
   - *Trigger severity* is greater than or equals *High*,
   - *Host group* equals `Course/Linux targets`.
4. *Operations* tab:
   - Set *Default operation step duration* to `1m` (lab value; production often 15m or more).
   - Under *Operations* click *Add*: *Steps* from `1` to `1`, *Send to users* `oncall`, *Send to media type* `Course webhook`.
   - Add a second operation: *Steps* from `2` to `2`, *Send to users* `Admin`, *Send to media type* `Course webhook`, and *Conditions* → *Event is not acknowledged*. (A *To* value of `0` would repeat the step every minute until recovery.)
5. Under *Recovery operations* click *Add* and choose *Notify all involved*. This notifies everyone who got a problem message for the event.
6. Under *Update operations* add *Notify all involved* as well, so acknowledgements and severity changes are visible.
7. Leave *Pause operations for suppressed problems* ticked (the default), so nothing escalates while a host is in maintenance. Click *Add*.
8. Give `Admin` media too (*Users → Users → Admin → Media*) of type `Course webhook` with *Send to* `admin`; otherwise step 2 has nobody to notify.

[↑ Back to TOC](#table-of-contents)

### Part 4: Fire and verify

1. Watch the sink in one terminal:

   ```bash
   podman logs -f zbx-webhook-sink
   ```

2. Stop a target in another:

   ```bash
   systemctl --user stop zbx-target-a.service
   ```

3. After about 3 minutes the *Agent unreachable* trigger fires. Within seconds the sink prints a payload with `"status":"PROBLEM"`, `"severity":"High"` and `"host":"zbx-target-a"` addressed to `oncall`.
4. One minute later (step 2) a second payload addressed to `admin` appears, as long as the problem is still open and not acknowledged.
5. Acknowledge the problem as `Admin` in *Monitoring → Problems*: click *Update* in the problem's row, add a message, tick *Acknowledge* and click *Update*. An update payload arrives for `oncall`; `Admin` gets none, because users are not notified about their own updates.
6. Start the target again and verify recovery:

   ```bash
   systemctl --user start zbx-target-a.service
   ```

   Payloads with `"value":"0"`, the resolved status text and a filled `recovered` timestamp arrive for both users.
7. Open *Reports → Action log*. Each notification is one row with time, action, media type, recipient and status *Sent*. Failed rows show the error text.
8. Open http://127.0.0.1:12209/ to see the same payloads in the browser.

[↑ Back to TOC](#table-of-contents)

### Part 5: Tune

1. Make the problem message actionable by adding the trigger's description to the sink payload (already done) and set the trigger description to a concrete first step.
2. Break the condition on purpose: change the action condition to *Trigger severity ≥ Disaster*, stop target b, and confirm no payload arrives and *Action log* is empty for it. Revert the condition afterwards.
3. Break delivery on purpose: set the media type's `url` parameter to `http://127.0.0.1:8099/zabbix`, stop a target, and read the failure in *Action log* and `podman logs zbx-server`. Restore the URL.
4. Write in your runbook which notifications you would remove if you were paged six times a day.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- Media type test returns `OK 200` and the sink logs the sample payload.
- A stopped target produces a PROBLEM payload for `oncall`, an escalation payload for `admin` after one more minute (unless acknowledged first), and recovery payloads (`"value":"0"`) after recovery.
- *Reports → Action log* shows every message as *Sent*.
- Lower-severity problems do not notify anyone.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Media test fails with a connection error | `podman logs zbx-webhook-sink`; `systemctl --user status zbx-webhook-sink.service` | Start the sink; the URL must be `127.0.0.1:8090`, since server and sink share the pod |
| Test works but real alerts do not arrive | Action enabled? Conditions match? | *Alerts → Actions*: check status Enabled and the severity and host group conditions |
| Action log empty | User has media with the right type and severities, and read permission on the host group | Fix the user group permissions and media |
| Action log says "no media defined" | Step's user lacks `Course webhook` media | Add the media (Part 2, Part 3 step 8) |
| Message text contains `{TRIGGER.COMMENT}` or similar | Removed macro | Use the 8.0 replacement from the lesson |
| Webhook fails with a TLS error against a real HTTPS service | 8.0 verifies certificates by default | Fix the certificate chain; do not disable verification in production |
| Duplicate notifications | Two actions match the same event | Narrow conditions or merge actions |
| No recovery message | *Recovery operations* empty | Add *Notify all involved* |
| Escalation never reaches step 2 | Problem recovered before the step duration, or was acknowledged (step 2 has *Event is not acknowledged*) | Expected; keep the problem open and unacknowledged to test |
| Media type test fails at once | A parameter still contains a macro such as `{EVENT.ID}` | Replace every macro with a sample value in the test form |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- A problem event generates a webhook call with the fields you chose.
- The recovery event arrives and links to the same event ID.
- You saw an escalation step and an update operation.
- The action scope is narrow enough to avoid noise, and you can defend each condition.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why is it dangerous to notify on every warning by default?
2. What should a useful alert message always include?
3. What is the difference between a media type and user media?
4. Why test recovery messages separately from problem messages?
5. Which macro replaced `{TRIGGER.COMMENT}` in 8.0?
6. Why does the lab's webhook URL use `127.0.0.1`?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Actions](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/action)
- [Zabbix 8.0: Webhook media type](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/media/webhook)
- [Zabbix 8.0: Additional JavaScript objects (HttpRequest, Zabbix.log)](https://www.zabbix.com/documentation/8.0/en/manual/config/items/preprocessing/javascript/javascript_objects)
- [Zabbix 8.0: Action operations](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/action/operation)
- [Zabbix 8.0: Escalations](https://www.zabbix.com/documentation/8.0/en/manual/config/notifications/action/escalations)
- [Zabbix 8.0: Supported macros](https://www.zabbix.com/documentation/8.0/en/manual/appendix/macros/supported_by_location)
- [Zabbix 8.0: What's new](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)
- [Zabbix 8.0: Upgrade notes (dropped macros)](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade_notes_800)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
