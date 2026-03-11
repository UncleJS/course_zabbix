# Module 01: Monitoring Fundamentals

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Objectives](#objectives)
- [Lesson](#lesson)
- [Practice](#practice)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)

## Objectives

- Distinguish metrics, events, symptoms, and root causes
- Understand alert quality and alert fatigue
- Learn the difference between real service health and infrastructure noise
- Build the vocabulary needed for later Zabbix work

[Go to TOC](#table-of-contents)

## Lesson

Monitoring is not the same as collecting a large number of values. A healthy monitoring system helps operators answer three questions quickly: what is failing, who is affected, and what action should happen next.

Good monitoring design balances three layers:

- Collection: the system gathers useful data at sensible intervals.
- Evaluation: thresholds, dependencies, baselines, and logic turn data into meaning.
- Response: alerts, dashboards, and runbooks help people act without confusion.

Zabbix can model all three layers, but beginners often over-focus on collection. The usual result is a large inventory of items with poor triggers and noisy notifications. This course deliberately trains the opposite habit: start from operational intent and work backward into items and triggers.

[Go to TOC](#table-of-contents)

## Practice

1. Write down five things you would monitor on a Linux server.
2. Separate each one into symptom, cause, or business impact.
3. Choose one condition that should create an alert and one that should only appear on a dashboard.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can explain why more metrics do not automatically produce better monitoring.
- You can describe one example of a noisy alert and one example of an actionable alert.

[Go to TOC](#table-of-contents)

## Review Questions

1. What is alert fatigue?
2. Why should trigger severity reflect operational impact rather than personal preference?
3. What is the difference between a trend and a point-in-time value?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).