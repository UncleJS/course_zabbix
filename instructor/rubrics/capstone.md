# Capstone Rubric

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Scoring](#scoring)
- [Categories](#categories)
- [Pass Standard](#pass-standard)

## Scoring

Use a 0-3 score for each category.

- 0: missing or incorrect
- 1: partially working but weak
- 2: correct and usable
- 3: strong, defensible, and well-explained

[Go to TOC](#table-of-contents)

## Categories

### Environment
- Lab starts cleanly
- Core services are reachable
- Targets are present and instrumented

### Monitoring Design
- Items map to real operating concerns
- Triggers are actionable and clearly named
- Template use reduces duplication

### Alerting
- At least one alert path works end to end
- Severity and conditions are sensible
- Recovery behavior is demonstrated

### Security and Operations
- Accounts and permissions are intentional
- Maintenance or change discipline is visible
- Backup and upgrade thinking is documented

### Communication
- Design note is understandable
- Tradeoffs are explained honestly
- Reviewer can reproduce the intended outcome

[Go to TOC](#table-of-contents)

## Pass Standard

Recommend a passing threshold of 10 out of 15 with no zero score in Environment or Monitoring Design.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).