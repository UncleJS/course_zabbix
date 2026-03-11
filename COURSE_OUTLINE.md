# Course Outline

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Delivery Model](#delivery-model)
- [Phase 1: Foundations](#phase-1-foundations)
- [Phase 2: Administration](#phase-2-administration)
- [Phase 3: Expert Operations](#phase-3-expert-operations)
- [Assessment Model](#assessment-model)
- [Recommended Pace](#recommended-pace)

## Delivery Model

- Format: self-paced course with instructor pack
- Difficulty path: beginner to expert
- Target platform: Linux with Podman pods
- Standard stack: Zabbix 7.0 LTS, MySQL 8, Zabbix agent 2 where practical

[Go to TOC](#table-of-contents)

## Phase 1: Foundations

### Module 00: Foundations
- Why monitoring matters
- How to use this course
- Lab expectations and success criteria
- Basic Linux and Podman assumptions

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

### Module 03: Lab Environment
- Podman pods and why they fit this course
- Core lab topology
- Building the baseline stack
- Verifying the environment

[Go to TOC](#table-of-contents)

## Phase 2: Administration

### Module 04: Hosts, Items, and Triggers
- Adding hosts and interfaces
- Choosing item keys and update intervals
- Trigger design and expression logic
- Trigger hygiene, dependencies, and severity

### Module 05: Templates and Dashboards
- Template inheritance and linkage
- Building reusable templates
- Dashboard design for operators and managers
- Avoiding duplicated logic

### Module 06: Alerting and Actions
- Media types and recipients
- Action conditions and escalation logic
- Webhook testing with a local receiver
- Reducing alert fatigue

### Module 07: Users and Security
- Roles, permissions, and least privilege
- Secret handling and PSK planning
- Maintenance windows and operational discipline
- Auditability and change control

[Go to TOC](#table-of-contents)

## Phase 3: Expert Operations

### Module 08: Discovery, LLD, and API Automation
- Discovery rules and safe rollout
- Low-level discovery design
- API authentication and scripting patterns
- Bulk changes without configuration drift

### Module 09: Proxies and Distributed Monitoring
- When to deploy a proxy
- Proxy buffering and offline behavior
- Multi-site monitoring design
- Container-friendly proxy labs

### Module 10: Performance and Troubleshooting
- Queue analysis and slow points
- Housekeeping, preprocessing, and retention
- Log-first troubleshooting
- Sizing decisions and failure drills

### Module 11: Backup, Upgrade, and Operations
- Backup strategy for database and configuration
- Upgrade planning for LTS environments
- Operational runbooks and rollback thinking
- Steady-state ownership tasks

### Module 12: Capstone
- Build a small but production-shaped monitoring deployment
- Add targets, templates, alerts, users, and one automation workflow
- Document design choices and tradeoffs
- Defend the deployment against a review checklist

[Go to TOC](#table-of-contents)

## Assessment Model

- End-of-module review questions
- Practical checkpoints after each lab-bearing module
- One mid-course practical assessment
- One final capstone rubric

[Go to TOC](#table-of-contents)

## Recommended Pace

- Fast track: 5 days full time
- Standard track: 4 to 6 weeks part time
- Instructor-led track: 8 to 10 half-day sessions

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](./LICENSE.md).