# Module 08: Discovery, LLD, and API Automation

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

- Use discovery carefully rather than indiscriminately
- Understand where low-level discovery adds value
- Learn how the Zabbix API supports safe bulk changes
- Reduce manual drift in larger environments

[Go to TOC](#table-of-contents)

## Lesson

Discovery can accelerate adoption, but uncontrolled discovery can also create item explosions, poor naming, and alert floods. Expert Zabbix operators do not enable discovery everywhere. They choose where it is safe, useful, and governable.

Low-level discovery is powerful when a resource class changes over time, such as filesystems, interfaces, or containerized workloads. The challenge is deciding what should be discovered automatically and what should stay explicit.

The API becomes essential once you manage many hosts, templates, or operational exceptions. Repetitive manual edits are slow and error-prone. Scripted changes are faster, reviewable, and easier to repeat.

[Go to TOC](#table-of-contents)

## Lab

1. Review one built-in discovery pattern and identify its operational value.
2. Create one controlled low-level discovery example or simulate it conceptually if the lab target is too small.
3. Use the API to list hosts, host groups, or templates.
4. Write a small script plan for bulk host onboarding.
5. Record the safeguards you would require before using discovery in production.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can explain when discovery is appropriate and when it is dangerous.
- You can authenticate to the API and retrieve useful data.
- You have a repeatable approach for bulk changes.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why can uncontrolled discovery harm a monitoring system?
2. What kinds of changes are safer through the API than through the UI?
3. When should LLD be constrained with filters or macros?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).