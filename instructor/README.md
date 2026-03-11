# Instructor Guide

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

This course can be delivered as a self-paced program or as an instructor-led workshop series. The instructor material is designed to keep both modes aligned so learners are not asked to build a different lab or follow a different conceptual model.

## Table of Contents

- [Delivery Advice](#delivery-advice)
- [Suggested Instructor-Led Schedule](#suggested-instructor-led-schedule)
- [What To Watch For](#what-to-watch-for)
- [Teaching Standard](#teaching-standard)

## Delivery Advice

- Keep the first two sessions focused on concepts and lab stability.
- Do not rush into discovery, proxies, or automation before learners can explain items and triggers clearly.
- Prefer live troubleshooting over slide-heavy delivery in the administration modules.
- Treat the capstone as a design defense, not only a configuration exercise.

[Go to TOC](#table-of-contents)

## Suggested Instructor-Led Schedule

1. Session 1: Modules 00-02
2. Session 2: Module 03 and lab bring-up
3. Session 3: Module 04
4. Session 4: Modules 05-06
5. Session 5: Module 07
6. Session 6: Module 08
7. Session 7: Modules 09-10
8. Session 8: Modules 11-12 and capstone review

[Go to TOC](#table-of-contents)

## What To Watch For

- Learners confusing frontend availability with end-to-end health
- Learners building item sprawl before defining operator needs
- Learners creating triggers with poor names or no dependencies
- Learners overusing admin access instead of role-based accounts

[Go to TOC](#table-of-contents)

## Teaching Standard

Every lab should end with three questions:

1. What did we change?
2. How do we know it worked?
3. What would break if this were production?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../LICENSE.md).