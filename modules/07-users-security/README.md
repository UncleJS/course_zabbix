# Module 07: Users and Security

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

- Understand user roles and permission boundaries
- Apply least-privilege thinking to Zabbix administration
- Introduce secure agent communication concepts
- Use maintenance windows without hiding real risk

[Go to TOC](#table-of-contents)

## Lesson

As a monitoring platform grows, access control becomes operationally important, not just administrative. The wrong permissions let inexperienced users break global templates, flood notifications, or hide production-impacting problems under maintenance.

This module focuses on separation of duties. Operators need visibility and controlled actions. Administrators need configuration power. Auditors need evidence. Experts should avoid using a single shared super-admin account for routine work.

Security topics in this course progress in layers:

- Stronger user hygiene in the frontend
- Controlled roles and group access
- Agent authentication planning with PSK where appropriate
- Careful handling of secrets and macros

[Go to TOC](#table-of-contents)

## Lab

1. Create an operator role with limited configuration permissions.
2. Create a read-only account for stakeholders.
3. Change the default admin password and document the policy.
4. Configure a maintenance window for a target host.
5. Draft a PSK rollout plan for the lab, even if you do not enable it yet.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can explain what each account type is allowed to do.
- You can prove maintenance suppresses expected noise without removing host visibility.
- You have documented how secrets will be handled later in the course.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why is a shared administrator account a bad operational pattern?
2. What is the difference between maintenance and fixing the root cause?
3. Why should agent authentication be planned before a large rollout?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).