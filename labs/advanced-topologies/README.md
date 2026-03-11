# Advanced Topologies

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

This directory holds expansion ideas for the later modules.

## Table of Contents

- [Included Concepts](#included-concepts)
- [Guidance](#guidance)

## Included Concepts

- Proxy-based remote-site monitoring
- Optional Java gateway exposure on port `12211`
- Optional SNMP trap flow on port `12210/udp`
- Capstone-specific use of reserved host ports `12212-12220`

[Go to TOC](#table-of-contents)

## Guidance

- Do not introduce advanced components during the beginner modules.
- Add one component at a time and document why it exists.
- Keep the core pod stable while you test expansion patterns.
- If an advanced component does not support a clear learning objective, leave it out.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).