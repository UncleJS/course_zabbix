# Core Pod Lab

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

This directory contains the baseline Podman pod lab used by the course.

## Table of Contents

- [Outcome](#outcome)
- [Files](#files)
- [Usage](#usage)
- [Initial Login](#initial-login)
- [Validation](#validation)

## Outcome

At the end of this lab you will have:

- A Zabbix web interface on `http://localhost:12200`
- A Zabbix server listening on host port `12202`
- A MySQL database on host port `12203`
- Three monitored Linux-like targets with published agent ports
- A webhook receiver on host port `12209`

[Go to TOC](#table-of-contents)

## Files

- `01-create-pod.sh`: creates the pod and volume
- `02-start-core-stack.sh`: starts MySQL, Zabbix server, web frontend, core agent, and webhook sink
- `03-start-targets.sh`: starts three monitored targets
- `99-destroy-lab.sh`: removes the lab resources

[Go to TOC](#table-of-contents)

## Usage

```bash
cd labs/core-pod
./01-create-pod.sh
./02-start-core-stack.sh
./03-start-targets.sh
```

[Go to TOC](#table-of-contents)

## Initial Login

- URL: `http://localhost:12200`
- Default username: `Admin`
- Default password: `zabbix`

Change the password after the first login during the security module.

[Go to TOC](#table-of-contents)

## Validation

Run these checks after startup:

```bash
podman pod ps
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
curl -I http://localhost:12200
```

The frontend may take a minute to become ready on the first run because the database schema must initialize.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).