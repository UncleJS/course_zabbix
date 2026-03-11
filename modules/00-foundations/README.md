# Module 00: Foundations

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
- [Hands-On Work](#hands-on-work)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)

## Objectives

- Understand how the course is structured
- Prepare a Linux workstation for the labs
- Know the success criteria for each module
- Establish a disciplined learning workflow

[Go to TOC](#table-of-contents)

## Prerequisites

- Basic Linux shell navigation
- Podman installed and usable
- Enough system resources for the course lab

[Go to TOC](#table-of-contents)

## Lesson

This course is built around a repeatable lab and steady progression. Early modules focus on concepts and predictable wins. Later modules assume you can already navigate the Zabbix interface, understand where data comes from, and reason about the difference between collection, evaluation, and action.

Treat the course like an operations environment, not a quiz bank. Capture what you changed, validate every assumption, and avoid guessing. When something fails, inspect the stack in order: container health, network reachability, server processing, item state, then trigger logic.

[Go to TOC](#table-of-contents)

## Hands-On Work

1. Verify `podman --version` works.
2. Read the port allocation in [docs/PORT_MAP.md](../../docs/PORT_MAP.md).
3. Read the baseline topology in [docs/LAB_ARCHITECTURE.md](../../docs/LAB_ARCHITECTURE.md).
4. Decide where you will keep notes, screenshots, and troubleshooting findings.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can explain the difference between course content, lab assets, and instructor material.
- You can describe the purpose of the host ports `12200`, `12202`, and `12203`.
- You are ready to create the lab without changing the design.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why does this course keep the early topology simple?
2. What is the operational risk of changing ports ad hoc during a lab?
3. Why is repeatability more valuable than novelty in a training environment?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).