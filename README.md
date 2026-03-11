# Zabbix From Beginner to Expert

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

This repository is a complete, self-paced Zabbix course with instructor support material. It starts from monitoring fundamentals and finishes with distributed monitoring, automation, operational hardening, and a capstone deployment.

## Table of Contents

- [Zabbix From Beginner to Expert](#zabbix-from-beginner-to-expert)
  - [Table of Contents](#table-of-contents)
  - [Audience](#audience)
  - [What You Will Learn](#what-you-will-learn)
  - [Course Path](#course-path)
  - [Start Here](#start-here)
  - [Repository Layout](#repository-layout)
  - [Prerequisites](#prerequisites)
  - [Completion Standard](#completion-standard)

The course standardizes on these choices:

- Zabbix 7.0 LTS
- MySQL as the database backend
- Podman pods for all core lab infrastructure
- Published host ports restricted to 12200-12220
- English-language content

## Audience

This course is written for general IT beginners who want to grow into competent Zabbix administrators and eventually operate Zabbix at an expert level. Linux familiarity helps, but the early modules assume only basic command-line comfort.

[Go to TOC](#table-of-contents)

## What You Will Learn

- Monitoring fundamentals and operational thinking
- Zabbix architecture and data flow
- Podman pod deployment for a repeatable lab
- Hosts, items, triggers, templates, dashboards, and alerts
- User roles, security controls, and maintenance workflows
- Discovery, low-level discovery, API automation, and custom checks
- Proxies, distributed monitoring, performance tuning, and troubleshooting
- Backup, upgrade planning, operational hygiene, and capstone delivery

[Go to TOC](#table-of-contents)

## Course Path

1. Foundations
2. Monitoring fundamentals
3. Zabbix architecture
4. Lab environment and Podman pods
5. Hosts, items, and triggers
6. Templates and dashboards
7. Alerting and actions
8. Users and security
9. Discovery, LLD, and API automation
10. Proxies and distributed monitoring
11. Performance and troubleshooting
12. Backup, upgrade, and operations
13. Capstone

[Go to TOC](#table-of-contents)

## Start Here

1. Read [coursePlan.md](./coursePlan.md).
2. Read [COURSE_OUTLINE.md](./COURSE_OUTLINE.md).
3. Build the lab from [docs/LAB_ARCHITECTURE.md](./docs/LAB_ARCHITECTURE.md) and [labs/core-pod/README.md](./labs/core-pod/README.md).
4. Work through the modules in order.
5. Use the instructor and assessment material if you are teaching the course.

[Go to TOC](#table-of-contents)

## Repository Layout

- [README.md](./README.md): course landing page
- [COURSE_OUTLINE.md](./COURSE_OUTLINE.md): module-by-module scope
- [docs/LAB_ARCHITECTURE.md](./docs/LAB_ARCHITECTURE.md): topology and lab design
- [docs/PORT_MAP.md](./docs/PORT_MAP.md): host port allocation for all exposed services
- [labs/core-pod](./labs/core-pod): baseline Podman pod lab
- [labs/advanced-topologies](./labs/advanced-topologies): advanced expansion patterns
- [modules](./modules): lesson content
- [instructor](./instructor): teaching notes and rubrics
- [assessments](./assessments): quizzes and checkpoints

[Go to TOC](#table-of-contents)

## Prerequisites

- Linux workstation with Podman installed
- 8 GB RAM minimum, 16 GB preferred
- 20 GB free disk space
- Ability to run rootless Podman or sudo-enabled Podman
- Internet access to pull container images the first time

[Go to TOC](#table-of-contents)

## Completion Standard

You have completed the course when you can build the lab from scratch, instrument multiple hosts, create reusable templates, design actionable triggers, automate through the API, deploy a proxy, recover from common failures, and present a working capstone deployment.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](./LICENSE.md).