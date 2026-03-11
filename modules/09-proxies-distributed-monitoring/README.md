# Module 09: Proxies and Distributed Monitoring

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

- Understand when a proxy is necessary
- Learn the data flow between proxy and server
- Design a remote-site monitoring pattern
- Avoid overusing proxies in simple environments

[Go to TOC](#table-of-contents)

## Lesson

A Zabbix proxy is useful when monitored targets are remote, bandwidth-constrained, intermittently connected, or administratively separated from the main server. The proxy buffers data and reduces direct communication paths back to the central server.

Experts deploy proxies for a reason, not because the topology looks impressive. A proxy adds another component to operate, patch, back up, and observe. Use it when it solves a real problem: locality, scale, segmentation, or resilience.

[Go to TOC](#table-of-contents)

## Lab

1. Read the advanced topology notes and sketch a remote-site pattern.
2. Start or plan a proxy container on host port `12208`.
3. Decide which targets should report through the proxy.
4. Describe how the system behaves if the site loses server connectivity.
5. Compare proxy buffering behavior to direct agent communication.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can justify a proxy with an operational scenario.
- You can explain what data is delayed versus lost during an outage.
- You can describe one case where a proxy is unnecessary.

[Go to TOC](#table-of-contents)

## Review Questions

1. What problem does buffering solve?
2. Why is a proxy not a substitute for server capacity planning?
3. What tradeoff do you accept when you add a proxy?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).