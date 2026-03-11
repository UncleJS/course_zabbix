# Module 04: Hosts, Items, and Triggers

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

- Add monitored hosts cleanly
- Create and tune items with purpose
- Build trigger logic that reflects operational reality
- Avoid the most common beginner errors in trigger design

[Go to TOC](#table-of-contents)

## Lesson

Hosts are the objects that bind interfaces, templates, inventory, macros, and collected data into something operationally useful. Items define what data is collected. Triggers decide when a condition becomes a problem.

The biggest mistake in early Zabbix usage is creating items first and only later asking what they are for. Reverse that order. Decide what failure you care about, then select the minimum data needed to detect it.

Trigger design principles:

- Prefer stable conditions over fragile single-point spikes.
- Use severity intentionally.
- Use dependencies so child problems do not flood operators during parent failures.
- Write names that describe the operator-facing problem, not the raw metric expression.

[Go to TOC](#table-of-contents)

## Lab

1. Add the three target containers as hosts.
2. Create at least three items per target: CPU load, memory availability, and agent ping.
3. Create one warning trigger and one high-severity trigger.
4. Simulate a failure by stopping one target container.
5. Observe the problem, event, and recovery flow.

[Go to TOC](#table-of-contents)

## Checkpoint

- Each target host appears in the frontend.
- At least one item per host has incoming values.
- At least one trigger fires and recovers as expected.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why should trigger names be readable by a human under pressure?
2. When should a value be graphed but not alerted on?
3. What problem does trigger dependency solve?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).