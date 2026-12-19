# Plan: Zabbix Course Authoring

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

Authoring plan for the 8.0 edition of an original English Zabbix course and instructor pack, from general IT beginner to expert-capable operator. Labs are standardized on Zabbix 8.0 LTS with MariaDB 11.8 LTS, run as rootless Podman pods managed by Quadlet units, with every published host port inside 12200-12220. All paths below are relative to the repository root.

## Table of Contents

- [Steps](#steps)
- [Relevant Files](#relevant-files)
- [Verification](#verification)
- [Decisions](#decisions)
- [Further Considerations](#further-considerations)

## Steps

1. Keep the repository scaffold and content contract stable: root learning documents, module folders, lab folders, `quadlet/`, `scripts/`, `containers/`, instructor material and assessments. Each module has objectives, prerequisites, lesson, lab, expected result, troubleshooting, checkpoint, review questions, and further reading.
2. Maintain the lab architecture in [docs/LAB_ARCHITECTURE.md](../LAB_ARCHITECTURE.md): one core pod `zbx-core`, a `zbx-net` network, named volumes, Podman secrets, and Quadlet units. Pin Zabbix 8.0 LTS and MariaDB 11.8 to reduce drift in commands and troubleshooting paths. Image tags live only in `scripts/common.sh` and the units (Zabbix `alpine-8.0.0`, upgrade source `alpine-7.0.32`, MariaDB 11.8). Units have no `[Install]` section, so nothing starts at boot.
3. Keep the published port map in [docs/PORT_MAP.md](../PORT_MAP.md) inside 12200-12220. The database is never published; targets are reached on `zbx-net`. Internal container ports stay on vendor defaults.
4. Foundation phase (modules 00-03): fundamentals, architecture, Quadlet-based environment, first login. Early labs are single-path and recovery-friendly.
5. Administration phase (modules 04-07): items, triggers, templates, dashboards, media types, actions, roles, MFA, tokens, PSK, maintenance. Reuse the same core lab and add complexity gradually.
6. Expert phase (modules 08-12): discovery and API with Bearer tokens, proxies and proxy groups, performance, backup and a real 7.0 → 8.0 upgrade rehearsal, capstone. IPMI, large SNMP estates and Windows stay conceptual or optional; Java gateway, SNMP traps, OpenTelemetry APM, MCP server and complex event processing live in [labs/advanced-topologies](../../labs/advanced-topologies/README.md).
7. Instructor pack in [instructor](../../instructor/README.md): pacing, answer keys, expected outputs, common failures, rubrics. Self-paced and instructor tracks use the same labs.
8. Validation material: knowledge checks, practical checkpoints, rubrics, and end-to-end bring-up instructions.
9. Editorial and technical verification: terminology, original wording, version accuracy, and a clean-machine run of every lab.

[↑ Back to TOC](#table-of-contents)

## Relevant Files

- [README.md](../../README.md): landing page, quick start, lifecycle scripts
- [COURSE_OUTLINE.md](../../COURSE_OUTLINE.md): canonical module map
- [docs/LAB_ARCHITECTURE.md](../LAB_ARCHITECTURE.md): topology, storage, secrets, services
- [docs/PORT_MAP.md](../PORT_MAP.md): host-to-container ports
- [docs/WHATS_NEW_8.0.md](../WHATS_NEW_8.0.md): edition and version changes
- [modules](../../modules): modules 00 to 12, including `08-discovery-lld-api`
- `quadlet/`: core pod, network and volume units; installed to `~/.config/containers/systemd/course-zabbix/`
- `scripts/`: lifecycle scripts (`common.sh`, `install.sh`, `build.sh`, `start.sh`, `stop.sh`, `restart.sh`, `status.sh`, `toolbox.sh`, `uninstall.sh`)
- `containers/`: Containerfiles for the toolbox, webhook sink and noisy target
- [labs/core-pod](../../labs/core-pod): baseline lab guide
- [labs/proxy](../../labs/proxy), [labs/upgrade](../../labs/upgrade): units for modules 09 and 11; `labs/upgrade/upgrade-lab.sh` drives the rehearsal
- [labs/advanced-topologies](../../labs/advanced-topologies): optional extensions
- [instructor](../../instructor): teaching notes, answer keys, rubrics
- [assessments](../../assessments): quizzes and checkpoints

[↑ Back to TOC](#table-of-contents)

## Verification

1. Confirm the module count, the beginner-to-expert progression, and the split between self-paced and instructor material.
2. Confirm every published port is unique and inside 12200-12220, and that 3306 is not published anywhere.
3. On a clean machine run `scripts/install.sh`, `scripts/start.sh`, then `scripts/status.sh`. Verify the web UI on <http://127.0.0.1:12200>, `scripts/toolbox.sh zapi apiinfo.version` returning `8.0.0`, database readiness, server health, and the local agent.
4. Run `scripts/uninstall.sh --purge --remove-quadlets` and confirm it reports no leftovers. Re-run it to confirm it is idempotent.
5. For each module, confirm prerequisites are covered earlier and each lab has a deterministic success check.
6. Run the module 11 upgrade rehearsal and the capstone end to end, relying on no undeclared external service.
7. Check every Markdown file for badges, TOC, back links, license footer, and Mermaid-only diagrams, and check that relative links resolve.

[↑ Back to TOC](#table-of-contents)

## Decisions

- Two deliverable tracks: self-paced learner material and an instructor pack.
- English only; beginners at entry, expert-capable at the end.
- Zabbix 8.0 LTS (GA 2026-11-05), the current long-term release.
- MariaDB 11.8 LTS is the single standard database. It replaces MySQL 8 from the 7.0 edition and also works for the 7.0 upgrade rehearsal.
- Rootless Podman with Quadlet units and lifecycle scripts; named volumes only; Podman secrets for credentials.
- Published host ports restricted to 12200-12220; the database port is never published.
- Original wording; official documentation is a reference, not text to reproduce.
- License: AGPL-3.0-or-later, copyright UncleJS, replacing the earlier CC BY-NC-SA 4.0.

[↑ Back to TOC](#table-of-contents)

## Further Considerations

1. Keep one canonical core pod for most of the course; introduce proxy, upgrade and integration pods only in the advanced modules.
2. Treat Windows, IPMI and large SNMP environments as optional or conceptual unless dedicated labs are requested.
3. Re-verify version facts against the official [8.0 documentation](https://www.zabbix.com/documentation/8.0/en/manual) when a patch release changes behavior.

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
