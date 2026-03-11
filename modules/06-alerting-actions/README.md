# Module 06: Alerting and Actions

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

- Configure media types and action logic
- Send alerts to a local webhook sink
- Understand escalation design and recovery messaging
- Reduce unnecessary notification volume

[Go to TOC](#table-of-contents)

## Lesson

An alert is only useful if the right person receives it with enough context to act. Zabbix actions tie conditions to media, timing, recipients, and message content. Poorly designed actions create notification storms, while well-designed actions support calm operations.

This course uses a local webhook receiver on port `12209` to avoid external dependencies. That makes it safe to test action payloads, message formats, and escalation paths.

Principles for alerting:

- Trigger first, notify second.
- Escalate based on time and impact.
- Include the host, severity, symptom, and next step.
- Test recovery messages, not just problem messages.

[Go to TOC](#table-of-contents)

## Lab

1. Create a media type that targets the local webhook receiver.
2. Create an action for high-severity host failures.
3. Trigger a host outage by stopping one target container.
4. Confirm a webhook request arrives.
5. Restart the host and confirm the recovery event path.

[Go to TOC](#table-of-contents)

## Checkpoint

- A problem event generates a webhook call.
- A recovery event is visible and correctly linked.
- The action scope is narrow enough to avoid noise.

[Go to TOC](#table-of-contents)

## Review Questions

1. Why is it dangerous to notify on every warning by default?
2. What should a useful alert message always include?
3. Why should recovery notifications be tested too?

[Go to TOC](#table-of-contents)

---

This page is part of the Zabbix From Beginner to Expert course.

Course content is licensed under [CC BY-NC-SA 4.0](../../LICENSE.md).