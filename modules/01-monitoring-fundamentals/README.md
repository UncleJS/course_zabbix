# Module 01: Monitoring Fundamentals

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [Metrics, events and problems](#metrics-events-and-problems)
  - [Symptoms versus causes](#symptoms-versus-causes)
  - [SLIs, SLOs and what users feel](#slis-slos-and-what-users-feel)
  - [Thresholds, baselines and trends](#thresholds-baselines-and-trends)
  - [Alert fatigue and anti-patterns](#alert-fatigue-and-anti-patterns)
- [Lab](#lab)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Separate metrics, events and problems, and know which one a person should be woken for.
- Distinguish symptoms, causes and business impact.
- Express a service goal as an SLI and SLO, and derive alert conditions from it.
- Choose between static thresholds, baselines and trend-based conditions.
- Recognise alert fatigue and the anti-patterns that create it.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 00](../00-foundations/README.md) completed.
- No lab is needed; this module is paper work, and its output feeds modules 04–06.

[↑ Back to TOC](#table-of-contents)

## Lesson

### Metrics, events and problems

Monitoring tools collect three different kinds of thing, and confusing them is the root of most bad alerting.

| Concept | What it is | Example | Who needs it |
|---|---|---|---|
| Metric | A value sampled over time | CPU load 1.7 at 2026-12-19 10:00:00 | Graphs, capacity planning |
| Event | Something that happened at an instant | Trigger changed from OK to PROBLEM | The record of what changed |
| Problem | A condition that is currently wrong | "Disk / is 93% full" until resolved | The person who has to act |

In Zabbix terms: **items** collect metrics, **triggers** evaluate them, a trigger state change creates an **event**, and an unresolved PROBLEM event is shown as a **problem**. Not every metric deserves a trigger, and not every event deserves a notification.

```mermaid
flowchart LR
    M[Metric samples] --> T{Condition true?}
    T -- yes --> E1[Event: PROBLEM]
    E1 --> P[Open problem]
    P --> T2{Condition false?}
    T2 -- yes --> E2[Event: OK / recovery]
    E2 --> R[Problem resolved]
```

[↑ Back to TOC](#table-of-contents)

### Symptoms versus causes

A **symptom** is what a user or dependent system experiences ("the website returns 503"). A **cause** is why ("the database ran out of connections"). A **business impact** is why anyone cares ("checkout is down, revenue is at risk").

Alert on symptoms when you can, because they are what matters and they catch causes you did not think of. Collect causes as supporting data so the responder can diagnose quickly. Alert on a cause only when it will become a symptom soon and you can act before that (a disk filling up, a certificate expiring).

Worked example for a web shop:

| Observation | Class | Alert? |
|---|---|---|
| Checkout success rate dropped below 98% | Symptom / impact | Yes, page |
| Database connection pool at 100% | Cause | Dashboard, and a warning if it persists |
| CPU load 6.0 on app server | Cause (maybe) | No alert alone; graph it |
| Root filesystem 95% full and growing | Predictive cause | Yes, ticket during hours |
| One failed health probe | Noise | No; require several in a row |

[↑ Back to TOC](#table-of-contents)

### SLIs, SLOs and what users feel

A **service level indicator (SLI)** is a measurement of user-visible quality, such as the fraction of successful requests or the 95th-percentile latency. A **service level objective (SLO)** is the target for it: "99.5% of requests succeed over 30 days". The gap between 100% and the SLO is the **error budget**, the amount of failure you can afford.

With a 99.5% SLO over 30 days (43 200 minutes) the budget is 0.5%, roughly 216 minutes of full outage. Alert on how fast the budget is being consumed, not on every blip. Module 05 uses Zabbix's SLA reporting to show this to managers.

[↑ Back to TOC](#table-of-contents)

### Thresholds, baselines and trends

- **Static threshold**: "pused > 90". Simple and predictable. Right for hard limits (disk, memory, certificate days left).
- **Baseline**: compare to normal for this time of week. A load of 3.0 is a crisis on a quiet node and normal for a batch node. Zabbix supports this with functions such as `baselinewma` and `baselinedev`, covered in later modules.
- **Trend / forecast**: alert on where the metric is heading ("disk full in 4 days") rather than where it is. Functions such as `forecast` and `timeleft` do this.

Always combine a threshold with a **time window**: "average over 5 minutes is above X" survives single spikes; "last value above X" does not. Add **hysteresis** (different recover threshold) so a value hovering at the line does not flap.

[↑ Back to TOC](#table-of-contents)

### Alert fatigue and anti-patterns

Alert fatigue happens when people receive so many notifications that they stop reading them. Then the one that matters is missed. Common causes:

- Alerting on every warning "just in case".
- Alerting on causes that need no action ("CPU > 80%" on a machine built to run hot).
- Duplicate alerts: ten servers report the same upstream failure.
- Alerts with no owner, no severity discipline and no runbook.
- Flapping triggers with no hysteresis.
- Messages that say "Problem on host" without saying what to do.

The cure is a rule you can state in one line: **every notification must be actionable, urgent and owned**. If it fails one of these, make it a dashboard item, a daily report or a ticket instead.

[↑ Back to TOC](#table-of-contents)

## Lab

This is a design exercise with no tools. Use your `runbook.md` from module 00.

1. Pick a Linux server role (for example "internal file and web server").
2. Write down five things you would monitor.
3. Classify each as symptom, cause or business impact.
4. For each, decide: **page**, **ticket**, **dashboard only** or **ignore**. Write one sentence of justification.
5. For the one you would page on, write the condition in plain English including the time window and the recovery condition.
6. For one condition that should only appear on a dashboard, say which question the graph answers.
7. Choose a severity (Information, Warning, Average, High, Disaster) for each alerting item and justify it by *impact*, not by how worrying the number feels.

Sample answer sketch (yours will differ):

| # | What | Class | Decision | Condition |
|---|---|---|---|---|
| 1 | HTTP check of the intranet page | Symptom | Page, High | Fails 3 checks in a row (3 min); recover on 2 successes |
| 2 | Disk `/` usage | Predictive cause | Ticket, Warning | Used > 85% for 15 min; recover below 80% |
| 3 | CPU load | Cause | Dashboard only | Graphed to answer "was it slow because it was busy?" |
| 4 | Backup job age | Business impact | Ticket, Average | No successful backup in 26 hours |
| 5 | Agent unreachable | Cause (of blind spot) | Ticket, Average | No data for 5 min; dependent triggers suppressed |

[↑ Back to TOC](#table-of-contents)

## Expected Result

- A five-row table in your runbook with class, decision, condition and severity.
- Exactly one or two "page" decisions. If you paged on four or five, revisit step 4 with the rule "actionable, urgent and owned".

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Everything feels like it needs a page | Ask "who acts, and how fast?" for each | Downgrade to ticket or dashboard when nobody can act at night |
| Cannot tell cause from symptom | Ask "would a user notice this directly?" | If no, it is a cause |
| Conditions have no time window | Look for "is above X" with no duration | Add "for N minutes" or a minimum over a window |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can define metric, event and problem in one sentence each.
- You can state the difference between a symptom and a cause with an example.
- You have a written alert policy for five items with severities.
- You can explain what error budget means.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. What is alert fatigue, and what is the one-line test that prevents it?
2. Why should trigger severity reflect operational impact rather than personal preference?
3. What is the difference between a trend and a point-in-time value?
4. Why is a 5-minute average safer than "last value" for most alerts?
5. A 99.9% monthly SLO allows how many minutes of downtime in 30 days?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Triggers](https://www.zabbix.com/documentation/8.0/en/manual/config/triggers)
- [Zabbix 8.0: Trigger expressions](https://www.zabbix.com/documentation/8.0/en/manual/config/triggers/expression)
- [Zabbix 8.0: Service monitoring and SLA](https://www.zabbix.com/documentation/8.0/en/manual/it_services)
- [Google SRE book: Monitoring distributed systems](https://sre.google/sre-book/monitoring-distributed-systems/)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
