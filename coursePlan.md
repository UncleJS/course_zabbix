# Plan: Zabbix Course Authoring

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/license-CC--BY--NC--SA%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)
[![Zabbix 7.0 LTS](https://img.shields.io/badge/Zabbix-7.0%20LTS-d40000.svg)](https://www.zabbix.com/)
[![Infrastructure: Podman Pods](https://img.shields.io/badge/Infrastructure-Podman%20Pods-0099e5.svg)](https://podman.io/)

Create an original English Zabbix course and instructor pack that starts at general IT beginner level and ends at an expert-capable operations level. Standardize the labs on Zabbix 7.0 LTS with MySQL, run the infrastructure in Podman pods, and constrain all published host ports to 12200-12220. The recommended execution is to build the repository scaffold first, then author the course in phases so the lab topology, lesson sequence, and assessments stay aligned.

## Table of Contents

- [Steps](#steps)
- [Relevant Files](#relevant-files)
- [Verification](#verification)
- [Decisions](#decisions)
- [Further Considerations](#further-considerations)

## Steps

1. Define the repository scaffold and content contract in the empty workspace at `/home/jacos/0_opencode/course_zabbix`. Create the root learning documents, module folders, lab folders, instructor materials, and validation areas so every later writing task has a stable target. This step also defines the writing standard: each module should contain objectives, prerequisites, lesson content, lab instructions, checkpoints, troubleshooting, and review questions.
2. Establish the lab architecture and reusable infrastructure specification. Standardize on Podman pods rather than standalone containers, with one primary pod for the core stack and additional pods or standalone monitored targets introduced later as the course expands. Pin the course to Zabbix 7.0 LTS and MySQL to reduce drift in screenshots, commands, and troubleshooting paths. This step blocks the detailed lab authoring in later steps.
3. Design the published host port map for all labs, keeping every exposed port within 12200-12220. Recommended baseline: 12200 web UI HTTP, 12201 web UI HTTPS optional, 12202 Zabbix server trapper, 12203 MySQL admin/debug access, 12204 core host agent passive checks, 12205 monitored host A agent, 12206 monitored host B agent, 12207 monitored host C agent, 12208 proxy listener for advanced labs, 12209 webhook receiver or mock service, 12210 SNMP traps UDP if included, 12211 JMX gateway if included, 12212-12220 reserved for capstone, failure drills, and optional integrations. Internal container ports stay on their product defaults; only host publication is remapped.
4. Author the beginner foundation phase. This phase should cover monitoring fundamentals, Zabbix architecture, Podman pod basics, environment setup, first login, hosts, items, triggers, dashboards, and simple alerting. Keep the early labs single-path and recovery-friendly so a general IT beginner can succeed without prior monitoring experience. Depends on steps 1-3.
5. Author the intermediate administrator phase. Cover templates, host groups, users and roles, media types, actions, maintenance windows, discovery concepts, agent configuration patterns, and structured troubleshooting. Reuse the same core lab and layer complexity gradually instead of replacing the topology too early. Depends on step 4. Parallel work is possible on quizzes and instructor notes while lessons are being written.
6. Author the advanced and expert phase. Cover API automation, low-level discovery, proxy architecture, scaling and performance tuning, security hardening, backups and upgrades, log-driven troubleshooting, custom checks, and capstone operations scenarios. Keep hardware-specific or environment-specific topics such as IPMI, complex SNMP estates, and Windows monitoring either conceptual or optional so the container lab remains practical. Depends on steps 2-5.
7. Build the instructor pack in parallel with the later authoring phases. Include pacing guides, delivery notes, answer keys, expected lab outputs, common failure states, and assessment rubrics. The self-paced track and instructor track should reference the same labs and not fork the infrastructure.
8. Add validation and review material. Each module should end with short knowledge checks, a practical checkpoint, and an explicit success rubric. Add end-to-end verification instructions for bringing the Podman lab up, confirming container health, logging into the UI, validating agent data flow, and exercising alert paths. Depends on steps 4-7.
9. Perform editorial and technical verification. Review for consistent terminology, original wording, and version accuracy. Run through the labs from a clean environment, confirm the Podman pod instructions work with the chosen port map, and verify the capstone can be completed using only the course materials. Depends on all prior steps.

[Go to TOC](#table-of-contents)

## Relevant Files

- `/home/jacos/0_opencode/course_zabbix`: repository root for the course scaffold
- `/home/jacos/0_opencode/course_zabbix/README.md`: course landing page, audience, prerequisites, and navigation
- `/home/jacos/0_opencode/course_zabbix/COURSE_OUTLINE.md`: canonical module map and dependency chain
- `/home/jacos/0_opencode/course_zabbix/docs/LAB_ARCHITECTURE.md`: Podman pod topology, container roles, volumes, and port allocation
- `/home/jacos/0_opencode/course_zabbix/docs/PORT_MAP.md`: authoritative host-to-container mapping for 12200-12220
- `/home/jacos/0_opencode/course_zabbix/modules/00-foundations` through `/home/jacos/0_opencode/course_zabbix/modules/12-capstone`: lesson content and labs by progression
- `/home/jacos/0_opencode/course_zabbix/labs/core-pod`: primary Podman pod manifests, commands, and helper scripts
- `/home/jacos/0_opencode/course_zabbix/labs/advanced-topologies`: proxy, webhook, and failure-drill lab assets
- `/home/jacos/0_opencode/course_zabbix/instructor`: teaching notes, answer keys, and rubrics
- `/home/jacos/0_opencode/course_zabbix/assessments`: quizzes, checkpoints, and capstone evaluation

[Go to TOC](#table-of-contents)

## Verification

1. Validate the information architecture before writing: confirm the module count, the beginner-to-expert progression, and the split between self-paced and instructor materials.
2. Validate the lab topology on paper before authoring commands: every published port must be unique and remain inside 12200-12220.
3. After infrastructure files exist, bring the Podman pod up from a clean machine and verify web access, database readiness, server health, and at least one working agent.
4. For each authored module, confirm the stated prerequisites are already covered earlier in the sequence and that each lab has a deterministic success check.
5. Before completion, run the capstone path end to end and confirm the expert topics do not rely on undeclared external services or unsupported hardware features.

[Go to TOC](#table-of-contents)

## Decisions

- Include both deliverable tracks: self-paced learner materials and an instructor pack.
- Write the course in English.
- Target general IT beginners at entry, but finish with an expert-capable operational track.
- Use MySQL as the single standard database to keep the lab path consistent.
- Target Zabbix 7.0 LTS for stability.
- Use Podman pods as the infrastructure model throughout.
- Keep the published host port range constrained to 12200-12220.
- Keep the course original in wording and structure; use official documentation as a technical reference, not as text to reproduce.

[Go to TOC](#table-of-contents)

## Further Considerations

1. Recommendation: use a 12-module structure with 3 phases. Phase 1 foundations, Phase 2 administration, Phase 3 expert operations and capstone.
2. Recommendation: keep one canonical core pod for most of the course and introduce proxy or integration pods only in the advanced modules to limit learner cognitive load.
3. Recommendation: treat Windows, IPMI, and large SNMP environments as optional or conceptual extensions unless the user later requests dedicated labs for them.

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](./LICENSE.md).