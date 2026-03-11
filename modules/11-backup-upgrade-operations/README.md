# Module 11: Backup, Upgrade, and Operations

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Objectives](#objectives)
- [Lesson](#lesson)
- [Lab](#lab)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)

## Objectives

- Build a sustainable runbook for a Zabbix environment
- Understand what must be backed up and why
- Plan an LTS upgrade with verification and rollback thinking
- Treat monitoring as a service that requires steady ownership

[Go to TOC](#table-of-contents)

## Lesson

Operating Zabbix well means more than building it once. You need backups, change discipline, upgrade planning, account hygiene, and periodic review of alert quality. A monitoring platform decays if nobody owns it.

Backups should cover configuration and data with clear recovery goals. Upgrades should start in a lab, use a pinned version plan, and include validation at the UI, item, trigger, and notification layers.

Operational checklist examples:

- Review broken items and unsupported items weekly.
- Review stale dashboards and unused templates monthly.
- Review alert volume and false positives after every material change.
- Test restore and upgrade paths before relying on them.

[Go to TOC](#table-of-contents)

## Lab

1. Write a backup scope for this course lab.
2. Define a restore success condition.
3. Draft an upgrade plan from one Zabbix patch level to another within the LTS family.
4. Identify what you would test immediately after the upgrade.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can state what must be backed up for the lab.
- You can describe a safe order of operations for an upgrade rehearsal.
- You can explain why a backup is not trustworthy until restore is tested.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why should upgrades be rehearsed in a lab first?
2. What is the difference between backup completion and recoverability?
3. Why should false-positive review be part of operations?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).