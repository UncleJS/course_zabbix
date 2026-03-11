# Module 02: Zabbix Architecture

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

- Identify the role of each major Zabbix component
- Understand passive and active collection flows
- Learn where preprocessing, alerting, and storage happen
- Build a mental model for troubleshooting later modules

[Go to TOC](#table-of-contents)

## Lesson

The Zabbix server is the brain of the platform. It receives or requests data, evaluates triggers, schedules work, and coordinates alerts. The database stores configuration and history. The frontend exposes the administrative and operator interface. Agents collect metrics on monitored hosts. Proxies extend the design to remote or segmented environments.

In this course, the first lab keeps the server, frontend, and database in one Podman pod. That does not mean they are one component. It only means they share a local network namespace and are easier for a beginner to inspect.

Key process concepts:

- Pollers perform checks initiated by the server.
- Active agents send data to the server on their own schedule.
- Preprocessing can transform values before storage or trigger evaluation.
- Escalators and action logic turn problems into notifications.

[Go to TOC](#table-of-contents)

## Practice

1. Sketch the path of a passive agent check from server to dashboard.
2. Sketch the path of an active agent check to the server.
3. Explain where a proxy fits in the path and why you might add one.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can name the roles of server, frontend, database, agent, and proxy.
- You can explain why the frontend being available does not prove that the server is healthy.

[Go to TOC](#table-of-contents)

## Review Questions

1. Which component evaluates triggers?
2. Which component persists history data?
3. Why can a proxy reduce operational risk in remote locations?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).