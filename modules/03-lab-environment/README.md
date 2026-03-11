# Module 03: Lab Environment

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

## Table of Contents

- [Objectives](#objectives)
- [Lab Steps](#lab-steps)
- [What To Verify](#what-to-verify)
- [Common Failure Patterns](#common-failure-patterns)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)

## Objectives

- Build the baseline Podman pod lab
- Verify the web frontend, server, database, and agent paths
- Learn the recovery steps for a broken startup
- Capture the first working baseline of the course

[Go to TOC](#table-of-contents)

## Lab Steps

1. Change into [labs/core-pod](../../labs/core-pod).
2. Run `./01-create-pod.sh`.
3. Run `./02-start-core-stack.sh`.
4. Run `./03-start-targets.sh`.
5. Open `http://localhost:12200` and wait for the frontend.
6. Log in with the default credentials.

[Go to TOC](#table-of-contents)

## What To Verify

- The pod exists and exposes the expected ports.
- The MySQL container is healthy enough to answer local checks.
- The Zabbix web frontend loads and can authenticate.
- The server process is running before you attempt item troubleshooting.
- Target containers exist for later modules.

[Go to TOC](#table-of-contents)

## Common Failure Patterns

- Web page unavailable: the pod was not created or the frontend is still starting.
- Login works but no data appears later: the server or agent path is broken.
- Containers restart repeatedly: inspect environment variables and container logs.

[Go to TOC](#table-of-contents)

## Checkpoint

- You can bring the whole baseline lab up from scratch.
- You can name which script creates the pod and which script starts the monitored targets.
- You can reach the frontend on port `12200`.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why does the lab start MySQL before the server?
2. Why is the first run slower than later runs?
3. Which published ports are essential for the early modules?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).