# Course Outline

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Delivery Model](#delivery-model)
- [Phase 1: Foundations](#phase-1-foundations)
  - [Module 00: Foundations](#module-00-foundations)
  - [Module 01: Monitoring Fundamentals](#module-01-monitoring-fundamentals)
  - [Module 02: Zabbix Architecture](#module-02-zabbix-architecture)
  - [Module 03: Lab Environment](#module-03-lab-environment)
- [Phase 2: Administration](#phase-2-administration)
  - [Module 04: Hosts, Items, and Triggers](#module-04-hosts-items-and-triggers)
  - [Module 05: Templates and Dashboards](#module-05-templates-and-dashboards)
  - [Module 06: Alerting and Actions](#module-06-alerting-and-actions)
  - [Module 07: Users and Security](#module-07-users-and-security)
- [Phase 3: Expert Operations](#phase-3-expert-operations)
  - [Module 08: Discovery, LLD, and API Automation](#module-08-discovery-lld-and-api-automation)
  - [Module 09: Proxies and Distributed Monitoring](#module-09-proxies-and-distributed-monitoring)
  - [Module 10: Performance and Troubleshooting](#module-10-performance-and-troubleshooting)
  - [Module 11: Backup, Upgrade, and Operations](#module-11-backup-upgrade-and-operations)
  - [Module 12: Capstone](#module-12-capstone)
- [Optional Extensions](#optional-extensions)
- [Assessment Model](#assessment-model)
- [Recommended Pace](#recommended-pace)

## Delivery Model

- Format: self-paced course with instructor pack
- Difficulty path: beginner to expert
- Target platform: Linux with rootless Podman and Quadlet
- Standard stack: Zabbix 8.0 LTS, MariaDB 11.8 LTS, Zabbix agent 2 where practical
- Lifecycle: `scripts/install.sh`, `build.sh`, `start.sh`, `stop.sh`, `restart.sh`, `status.sh`, `toolbox.sh`, `uninstall.sh`, plus `labs/upgrade/upgrade-lab.sh` for module 11 (see the [README](README.md#lifecycle-scripts))
- Returning from the 7.0 edition: see [docs/WHATS_NEW_8.0.md](docs/WHATS_NEW_8.0.md)

[↑ Back to TOC](#table-of-contents)

## Phase 1: Foundations

### Module 00: Foundations
- Why monitoring matters
- How to use this course
- Lab expectations and success criteria
- Basic Linux and rootless Podman assumptions

### Module 01: Monitoring Fundamentals
- Metrics, events, alerts, noise, and signal
- Service health versus infrastructure health
- SLIs, SLOs, thresholds, trends, and baselines
- Common anti-patterns in monitoring

### Module 02: Zabbix Architecture
- Server, frontend, database, agent, proxy, Java gateway
- Passive checks versus active checks
- Pollers, trappers, preprocessors, and escalators
- Data flow from collection to action
- What 8.0 adds to the architecture (proxy groups, ClickHouse history option, OTLP into proxies)

### Module 03: Lab Environment
- Podman pods and Quadlet units, and why they fit this course
- Core lab topology (`zbx-core` pod, `zbx-net` network, named volumes, Podman secrets)
- Building and starting the stack with the lifecycle scripts
- Verifying the environment and changing the default password

[↑ Back to TOC](#table-of-contents)

## Phase 2: Administration

### Module 04: Hosts, Items, and Triggers
- Adding hosts and interfaces
- Choosing item keys and update intervals
- Trigger expressions, severity, and naming
- Trigger hygiene and dependencies

### Module 05: Templates and Dashboards
- Template inheritance, linkage, macros, and template groups
- Building reusable templates
- Dashboard design for operators and managers, with the new widgets: Host card, Top items, Item card, Scatter plot
- Dashboard export and import, and the out-of-the-box dashboards
- Avoiding duplicated logic

### Module 06: Alerting and Actions
- Media types and recipients
- Webhook media type tested against the local `zbx-webhook-sink`
- Action conditions and escalations
- Macros removed in 8.0 and their replacements
- TLS verification on by default for media types and templates
- Reducing alert fatigue

### Module 07: Users and Security
- Roles, permissions, and least privilege (API access is off by default for new roles in 8.0)
- MFA and API tokens
- PSK planning and secret handling
- Maintenance windows, on-demand trigger maintenance, and the "Upcoming" state
- Auditability and change control

[↑ Back to TOC](#table-of-contents)

## Phase 3: Expert Operations

### Module 08: Discovery, LLD, and API Automation
- Network discovery and safe rollout
- Low-level discovery design, including nested LLD and host prototypes on discovered hosts
- The Host Wizard
- API automation with `Authorization: Bearer` tokens
- Bulk changes without configuration drift

### Module 09: Proxies and Distributed Monitoring
- When to deploy a proxy
- Active proxies (`zbx-proxy-a`, `zbx-proxy-b`) and proxy groups (load balancing and failover)
- Proxy buffering and offline behavior
- Partial compatibility of 7.x proxies with an 8.0 server
- Multi-site monitoring design

### Module 10: Performance and Troubleshooting
- Internal items, the queue, and `diaginfo`
- Housekeeping, preprocessing, and retention
- Log-first troubleshooting and configuration through environment variables
- Sizing decisions and failure drills

### Module 11: Backup, Upgrade, and Operations
- `mariadb-dump` backup and restore drill into the `zbx-backup` volume
- A real 7.0.32 → 8.0.0 upgrade rehearsal with `labs/upgrade/upgrade-lab.sh` in the separate `zbx-upg` pod (frontend on port 12212): start, backup, upgrade, rollback
- Template upgrade is manual: templates are not upgraded automatically
- Operational runbooks and rollback thinking
- Steady-state ownership tasks

### Module 12: Capstone
- Build a small but production-shaped monitoring deployment
- Add targets, templates, alerts, users, and one automation workflow
- Document design choices and tradeoffs
- Defend the deployment against a review checklist

[↑ Back to TOC](#table-of-contents)

## Optional Extensions

Assets live in [labs/advanced-topologies](labs/advanced-topologies).

- Java gateway for JMX monitoring (`zbx-java-gateway`, reached by the server over `zbx-net`, not published; `scripts/start.sh --with java`)
- SNMP traps (`zbx-snmptraps`, port 12210/udp, `scripts/start.sh --with snmptraps`)
- OpenTelemetry APM with ClickHouse (8.0)
- MCP server for AI agents (8.0)
- Complex event processing (8.0)

[↑ Back to TOC](#table-of-contents)

## Assessment Model

- End-of-module review questions
- Practical checkpoints after each lab-bearing module
- One mid-course practical assessment
- One final capstone rubric

[↑ Back to TOC](#table-of-contents)

## Recommended Pace

- Fast track: 5 days full time
- Standard track: 4 to 6 weeks part time
- Instructor-led track: 8 to 10 half-day sessions

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
