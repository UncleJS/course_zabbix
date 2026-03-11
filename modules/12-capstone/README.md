# Module 12: Capstone

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Capstone Brief](#capstone-brief)
- [Required Outcomes](#required-outcomes)
- [Suggested Scenario](#suggested-scenario)
- [Deliverables](#deliverables)
- [Evaluation Focus](#evaluation-focus)
- [Completion Standard](#completion-standard)

## Capstone Brief

Build a small but production-shaped monitoring deployment using the course lab as your foundation. Your design should be technically correct, operationally defendable, and understandable by another administrator.

[Go to TOC](#table-of-contents)

## Required Outcomes

- A working Zabbix deployment on the provided Podman lab
- At least three monitored hosts
- At least one reusable template
- At least three meaningful triggers across multiple severities
- At least one action that delivers to the webhook receiver
- A user and permission model beyond the default administrator
- A short design note describing tradeoffs and next steps

[Go to TOC](#table-of-contents)

## Suggested Scenario

Model a small company with one application platform, one database dependency, and one operations team. Decide what matters most to that team. Your configuration should reflect that operational reality instead of trying to monitor every possible metric.

[Go to TOC](#table-of-contents)

## Deliverables

1. Topology summary
2. Host and template inventory
3. Trigger and alert design summary
4. Security and access summary
5. Troubleshooting guide for one predictable failure mode

[Go to TOC](#table-of-contents)

## Evaluation Focus

- Does the deployment solve a clear monitoring problem?
- Are the triggers actionable?
- Is the configuration reusable?
- Is the alert path testable?
- Is the system maintainable by someone else?

[Go to TOC](#table-of-contents)

## Completion Standard

You complete the capstone when another reviewer can start your lab, inspect your choices, trigger one failure, see the alert path work, and understand why your design looks the way it does.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).