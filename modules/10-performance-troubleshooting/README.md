# Module 10: Performance and Troubleshooting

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

- Diagnose slow or unhealthy Zabbix behavior systematically
- Understand queue pressure, preprocessing, and retention costs
- Use logs and process state before changing configuration blindly
- Build a practical troubleshooting habit

[Go to TOC](#table-of-contents)

## Lesson

Performance problems in Zabbix usually come from one of four places: too much work, poor timing, expensive processing, or under-sized infrastructure. The correct response depends on where the pressure originates.

Troubleshooting discipline matters more than memorizing fixes. Start by locating the symptom precisely. Is collection delayed, are triggers slow, is the frontend slow, or is the database saturated? Each symptom points to a different bottleneck.

Work from evidence:

- Check server queues and recent data freshness.
- Read logs from the affected component.
- Inspect container health and restart behavior.
- Review update intervals, discovery rules, and data retention.

[Go to TOC](#table-of-contents)

## Lab

1. Intentionally create a noisy condition on one target.
2. Observe what changes in the frontend and logs.
3. Lower one item interval too aggressively and evaluate the side effects.
4. Write a troubleshooting note with symptom, evidence, likely cause, and fix.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can describe a structured troubleshooting path.
- You can identify one example of load caused by bad monitoring design.
- You can separate database slowness from trigger logic errors.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why is changing multiple things at once a bad troubleshooting method?
2. What is the difference between more data and better data?
3. Why should you inspect logs before redesigning templates?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).