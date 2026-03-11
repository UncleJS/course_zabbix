# Port Map

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Port Allocation](#port-allocation)
- [Guidance](#guidance)

## Port Allocation

All host-published ports in this course must stay within `12200-12220`.

| Host port | Protocol | Container service | Default internal port | Purpose |
| --- | --- | --- | --- | --- |
| 12200 | TCP | Zabbix web frontend HTTP | 8080 | Main learner entry point |
| 12201 | TCP | Zabbix web frontend HTTPS | 8443 | Optional HTTPS lab |
| 12202 | TCP | Zabbix server trapper | 10051 | Server listener for active agents and senders |
| 12203 | TCP | MySQL | 3306 | Debugging and admin access |
| 12204 | TCP | Core pod Zabbix agent | 10050 | Passive checks against the core stack |
| 12205 | TCP | Target host A agent | 10050 | Passive checks for target A |
| 12206 | TCP | Target host B agent | 10050 | Passive checks for target B |
| 12207 | TCP | Target host C agent | 10050 | Passive checks for target C |
| 12208 | TCP | Zabbix proxy | 10051 | Advanced proxy lab |
| 12209 | TCP | Webhook receiver | 8081 | Test sink for actions and webhooks |
| 12210 | UDP | SNMP trap receiver | 1162 | Optional SNMP trap lab |
| 12211 | TCP | Java gateway | 10052 | Optional Java monitoring lab |
| 12212 | TCP | Reserved | n/a | Capstone use |
| 12213 | TCP | Reserved | n/a | Capstone use |
| 12214 | TCP | Reserved | n/a | Capstone use |
| 12215 | TCP | Reserved | n/a | Capstone use |
| 12216 | TCP | Reserved | n/a | Capstone use |
| 12217 | TCP | Reserved | n/a | Capstone use |
| 12218 | TCP | Reserved | n/a | Capstone use |
| 12219 | TCP | Reserved | n/a | Capstone use |
| 12220 | TCP | Reserved | n/a | Capstone use |

[Go to TOC](#table-of-contents)

## Guidance

- Keep internal container ports on their vendor defaults unless a lab explicitly teaches changing them.
- Publish only the ports learners need from the host.
- If a new service is added later, use one of the reserved ports instead of reusing an existing allocation.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../LICENSE.md).