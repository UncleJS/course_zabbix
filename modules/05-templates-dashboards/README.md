# Module 05: Templates and Dashboards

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

- Build reusable templates instead of copying configuration by hand
- Understand inheritance and linkage
- Design dashboards for operators and stakeholders
- Separate useful views from vanity views

[Go to TOC](#table-of-contents)

## Lesson

Templates are where Zabbix becomes maintainable. A template collects related items, triggers, graphs, dashboards, discovery rules, and macros into one reusable unit. Linking templates to hosts scales better than hand-editing every host.

Good templates are opinionated but not rigid. They capture a stable monitoring pattern and use macros where local variation is expected. Dashboards then surface the most important slices of data for the right audience.

Dashboard rule of thumb:

- Operators need current state, recent problems, queue pressure, and noisy hosts.
- Managers need service summaries and trends.
- Nobody benefits from a dashboard that tries to show every metric at once.

[Go to TOC](#table-of-contents)

## Lab

1. Create one Linux baseline template.
2. Move your item and trigger logic from one host into the template.
3. Link the template to all target hosts.
4. Create a dashboard for the operator view.
5. Create a second dashboard with a more summary-oriented view.

[Go to TOC](#table-of-contents)

## Checkpoint

- The targets are primarily monitored through templates, not one-off configuration.
- Updating the template changes all linked hosts.
- At least one dashboard is useful during a simulated outage.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why is template sprawl dangerous?
2. When should you use a macro rather than duplicating a template?
3. What makes a dashboard actionable?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).