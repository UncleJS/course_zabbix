# Lab Architecture

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Design Goals](#design-goals)
- [Core Topology](#core-topology)
- [Why Podman Pods](#why-podman-pods)
- [Storage Model](#storage-model)
- [Image Baseline](#image-baseline)
- [Operational Workflow](#operational-workflow)
- [Recovery Rules](#recovery-rules)
- [Security Notes](#security-notes)

## Design Goals

The lab is designed to be reproducible on a single Linux workstation, realistic enough to teach operational habits, and small enough for beginners to recover from mistakes without rebuilding everything from zero.

[Go to TOC](#table-of-contents)

## Core Topology

The default course uses one Podman pod for the central stack and standalone target containers for monitored systems.

### Core pod
- `zbx-core-mysql`: MySQL 8 database
- `zbx-core-server`: Zabbix server
- `zbx-core-web`: Zabbix web frontend
- `zbx-core-agent`: Zabbix agent attached to the core pod for self-monitoring
- `zbx-webhook-receiver`: simple HTTP sink for action tests

### Target containers
- `zbx-target-linux-a`: baseline Linux target with agent
- `zbx-target-linux-b`: second Linux target with agent
- `zbx-target-linux-c`: third Linux target with agent and optional noisy behavior for trigger labs

### Advanced additions
- `zbx-proxy-remote`: Zabbix proxy for distributed monitoring labs
- `zbx-java-gateway`: optional for Java monitoring discussion
- `zbx-snmptrapd`: optional container for SNMP trap concepts

[Go to TOC](#table-of-contents)

## Why Podman Pods

Podman pods let the course model a service stack that shares networking while still keeping the deployment easy to reset. The Zabbix server, web frontend, and database communicate over localhost inside the pod, which simplifies student troubleshooting and matches the official Podman deployment style shown by Zabbix.

[Go to TOC](#table-of-contents)

## Storage Model

- MySQL data persists in a named volume
- Zabbix server external scripts can be mounted from the host later in the course
- Webhook receiver state is disposable
- Advanced labs can create extra named volumes for proxy data or test payloads

[Go to TOC](#table-of-contents)

## Image Baseline

- `mysql:8.0`
- `zabbix/zabbix-server-mysql:alpine-7.0-latest`
- `zabbix/zabbix-web-nginx-mysql:alpine-7.0-latest`
- `zabbix/zabbix-agent2:alpine-7.0-latest`
- `zabbix/zabbix-proxy-sqlite3:alpine-7.0-latest` for proxy labs

[Go to TOC](#table-of-contents)

## Operational Workflow

1. Create the core pod and publish the reserved host ports.
2. Start MySQL and wait until it is responsive.
3. Start the Zabbix server and web frontend.
4. Start the core agent and webhook receiver.
5. Start target containers and validate agent reachability.
6. Log in to the frontend and finish the course labs.

[Go to TOC](#table-of-contents)

## Recovery Rules

- If the frontend is unreachable, check the pod and published ports first.
- If no data appears, inspect agent reachability and the server queue before changing triggers.
- If a container restart breaks the stack, verify volume bindings and environment variables before rebuilding.
- If a learner gets lost, destroy the target containers first, not the core pod.

[Go to TOC](#table-of-contents)

## Security Notes

- The course starts with a trusted lab network for ease of learning.
- Security hardening arrives later through PSK, user role separation, and explicit operational controls.
- Avoid exposing more host ports than required by the course.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../LICENSE.md).