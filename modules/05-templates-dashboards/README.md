# Module 05: Templates and Dashboards

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [Why templates](#why-templates)
  - [Macros and overrides](#macros-and-overrides)
  - [Template lifecycle and upgrades](#template-lifecycle-and-upgrades)
  - [Dashboards and widgets](#dashboards-and-widgets)
- [Lab](#lab)
  - [Part 1: Build the template](#part-1-build-the-template)
  - [Part 2: Link and override](#part-2-link-and-override)
  - [Part 3: Compare with the official template](#part-3-compare-with-the-official-template)
  - [Part 4: Operator dashboard](#part-4-operator-dashboard)
  - [Part 5: Manager dashboard](#part-5-manager-dashboard)
  - [Part 6: Export and import](#part-6-export-and-import)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Move per-host configuration into a reusable template with user macros.
- Override macro values per host and understand the resolution order.
- Compare your template with the official *Linux by Zabbix agent* template.
- Know that templates are not upgraded automatically when Zabbix is upgraded.
- Build an operator dashboard and a manager dashboard with the right widgets.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 04](../04-hosts-items-triggers/README.md) completed: three hosts with six items and three triggers each.

[↑ Back to TOC](#table-of-contents)

## Lesson

### Why templates

Configuring items and triggers host by host does not scale and drifts. A **template** holds items, triggers, graphs, discovery rules, dashboards and macros; **linking** it to hosts applies them all. Change the template once and every linked host follows. Rules of thumb:

- One template per concern ("Linux baseline", "MariaDB", "Nginx"), composed by nesting rather than copied.
- Templates go in **template groups** (separate from host groups).
- Never leave special-case edits on individual hosts if they could be a macro.

[↑ Back to TOC](#table-of-contents)

### Macros and overrides

User macros (`{$NAME}`) let a template carry sensible defaults while hosts override them. Zabbix resolves a macro by looking at, in order: the **host**, then templates linked to the host (nearest first), then **global** macros. A host-level value therefore always wins over the template default.

Use macros for thresholds, intervals and paths; use a name that explains itself: `{$PROC.NUM.MAX}`, `{$DISK.PUSED.MAX}`. Macros can also have context, such as `{$DISK.PUSED.MAX:"/var"}`, which becomes powerful with discovery in module 08.

```mermaid
flowchart LR
    H[Host macro] -->|wins over| T[Template macro]
    T -->|wins over| G[Global macro]
```

[↑ Back to TOC](#table-of-contents)

### Template lifecycle and upgrades

**Templates are not upgraded automatically when you upgrade Zabbix.** The server upgrade migrates the database schema; the templates in your database stay as they were. New official templates ship with the release and are imported separately (*Data collection → Templates → Import*, or on a fresh install). Practical consequences:

- Official templates you use are copies; after an upgrade, re-import newer versions deliberately and review the differences, not blindly.
- Keep your own templates under version control as exported YAML.
- Never edit an official template in place; clone it, or nest it and add your own template on top. Edits are overwritten at the next import.

[↑ Back to TOC](#table-of-contents)

### Dashboards and widgets

Dashboards present data for a purpose. Design one per audience:

| Audience | Question | Widgets |
|---|---|---|
| Operator | What is wrong now? | Problems, Host availability, Top hosts, Top items, Item value (with sparkline), Host card |
| Manager | Are we meeting our goals? | Graph, SLA report, Problems by severity |

Zabbix 8.0 widgets worth knowing: **Host card** and **Top items** (7.2 and later, replacing Data overview), **Item card** (7.4), **Scatter plot** (8.0, one metric plotted against another, one point per data point), and the **Item value** widget's sparkline. In 8.0 *Top items* can also aggregate several matching items into one column, and the *Graph* widget can invert its Y axis.

Also new in 8.0: dashboard **export and import** (YAML, JSON or XML) from the dashboard list or a dashboard's actions menu, so a dashboard can live in version control next to your templates. Zabbix also publishes ready-made **out-of-the-box dashboards** in its public dashboards repository (for example multicloud cost and virtual machine views); you download one and import it. A fresh install itself comes with the *Global view* dashboard.

[↑ Back to TOC](#table-of-contents)

## Lab

### Part 1: Build the template

1. Open *Data collection → Template groups → Create template group*. Name it `Course/Templates`.
2. Open *Data collection → Templates → Create template*:
   - *Template name*: `Course Linux baseline`
   - *Template groups*: `Course/Templates`
   - Click *Add*.
3. Open the new template → *Macros* and add:

   | Macro | Value | Description |
   |---|---|---|
   | `{$PROC.NUM.MAX}` | `20` | Process count above which a target has a problem |
   | `{$DISK.PUSED.MAX}` | `90` | Used percentage of `/` that is a problem |
   | `{$MEM.PAVAILABLE.MIN}` | `10` | Available memory percentage below which we alert |

4. Move the items from module 04 into the template. The simplest way: open `zbx-target-a` → *Items*, tick the six items, *Copy* → *Templates* → `Course Linux baseline`. (Item copy to templates works the same way as to hosts.)
5. Open the template's *Triggers → Create trigger* and rebuild the three triggers using the template as the host reference:

   ```text
   nodata(/Course Linux baseline/agent.ping,3m)=1
   min(/Course Linux baseline/proc.num[],2m)>{$PROC.NUM.MAX}
   max(/Course Linux baseline/vfs.fs.size[/,pused],10m)>{$DISK.PUSED.MAX}
   ```

   Add a fourth: `Low memory on {HOST.NAME}` (Warning) with `max(/Course Linux baseline/vm.memory.size[pavailable],5m)<{$MEM.PAVAILABLE.MIN}`. Re-create the process-count recovery expression (`max(/Course Linux baseline/proc.num[],2m)<={$PROC.NUM.MAX}-10`) and the dependencies on the unreachable trigger as in module 04.

[↑ Back to TOC](#table-of-contents)

### Part 2: Link and override

1. On each of `zbx-target-a/b/c`: delete the host-level items and triggers from module 04 (otherwise you will have duplicates), delete the host macro `{$PROC.NUM.MAX}` on a and b, and link the template (*Templates* tab → select `Course Linux baseline` → *Update*).
2. Keep the host-level `{$PROC.NUM.MAX}` on `zbx-target-c` and change it to `15`. In the host's *Macros* tab choose *Inherited and host macros* to see the effective value, where it came from, and the template default next to it.
3. Open *Monitoring → Latest data* for the three hosts: the same items return. Active item data resumes without changes.

[↑ Back to TOC](#table-of-contents)

### Part 3: Compare with the official template

1. Open *Data collection → Templates*, search `Linux by Zabbix agent`.
2. Open it and compare with yours:
   - how many items it has and which macros it exposes (`{$CPU.UTIL.CRIT}`, `{$MEMORY.UTIL.MAX}`, ...),
   - that it uses discovery (LLD) for filesystems and network interfaces instead of one fixed `/`,
   - how its trigger names and descriptions are written.
3. Write two sentences in your runbook: what you would adopt from it, and why your template is still a useful teaching baseline.
4. Optional: link *Linux by Zabbix agent* to `zbx-target-b` as well and see which extra data appears. Unlink it afterwards, choosing *Unlink and clear* so its items are removed.

[↑ Back to TOC](#table-of-contents)

### Part 4: Operator dashboard

1. Open *Dashboards → Create dashboard*. Name: `Operations`. Click *Add widget* repeatedly:

   | Widget | Settings |
   |---|---|
   | *Problems* | Host groups `Course/Linux targets`, show *Problems*, sort by severity |
   | *Host availability* | Host groups `Course/Linux targets` |
   | *Top hosts* | Host group as above; one column from item `Processes`, *Order by* that column, *Host limit* 3 |
   | *Top items* | Host group as above; item pattern `Processes` (one row per host) |
   | *Item value* | Host `zbx-target-c`, item `Processes`; under *Show* tick *Sparkline* |
   | *Host card* | Host `zbx-target-a`; pick fields such as availability, tags and inventory |

2. Arrange: Problems wide on top, availability and Top hosts beneath, Item value and Host card on the right. Click *Save changes*.
3. Optionally add an **Item card** widget (Item `Agent ping` on `zbx-target-a`) and a **Scatter plot** with a data set that puts `Memory available %` on the X axis and `Processes` on the Y axis for the three targets.
4. Test it: stop a target (`systemctl --user stop zbx-target-b.service`) and watch Problems and Host availability change. Start it again.

[↑ Back to TOC](#table-of-contents)

### Part 5: Manager dashboard

1. Create another dashboard named `Service overview` with:
   - *Graph* widget: item `CPU load (1 min)` for all three hosts, time period last 1 hour. The three lines overlap because load is shared by the containers (module 04); that is a good talking point, not a fault,
   - *Problems by severity* showing counts per severity for the host group,
   - *SLA report* (requires a service and SLA: *Services → Services* create service `Course lab`, *Services → SLA* create an SLA with a 99.5% SLO, then reference it in the widget).
2. Keep it short: a manager looks at it for ten seconds. Remove any widget that does not answer "are we healthy and trending in the right direction?".
3. Share it later from the dashboard's actions menu → *Sharing*, giving a user group read-only access (module 07 covers users and roles).

[↑ Back to TOC](#table-of-contents)

### Part 6: Export and import

1. Open *Data collection → Templates*, tick `Course Linux baseline`, choose *Export* and save the YAML. Store it in your own version control.
2. Open the `Operations` dashboard, open its actions menu and choose *Export* (or tick it in the *Dashboards* list and use *Export* there). Pick YAML. The file can be imported on another 8.0 server with *Import* in the dashboard list.
3. Optional: download one of the out-of-the-box dashboards from the Zabbix dashboards repository and import it, to see how official dashboards are built. They expect the matching cloud templates, so widgets stay empty in this lab.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- Template `Course Linux baseline` in group `Course/Templates` with six items, four triggers and three macros.
- Three hosts linked to it; Latest data populated; target-c shows its own macro override.
- An `Operations` dashboard that reflects a stopped target within about a minute.
- A `Service overview` dashboard for managers.
- An exported YAML of your template.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Duplicate items or triggers on a host | Host *Items* list shows both inherited and local entries | Delete the local ones; keep the template ones |
| Trigger expression rejected in the template | Host part must be the template name | Use `/Course Linux baseline/key` |
| Macro value not taking effect | Host *Macros → Inherited and host macros* column "Effective" | Remove or fix the host override; check spelling and the `{$ }` form |
| Widget empty | Widget filters, host group, time period | Widen filters; confirm items have data in the period |
| Cannot find Item card or Scatter plot | Zabbix version | Item card exists since 7.4, Scatter plot since 8.0; confirm *Reports → System information* shows 8.0.x |
| SLA widget empty | Service and SLA configured? | Create the service and SLA first, and let it collect a few minutes |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- All three targets inherit items and triggers from one template.
- At least one host overrides a macro and you can show where the value comes from.
- You can explain why updating Zabbix does not update your templates.
- You have an operator and a manager dashboard, and can say who each is for.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. What problem do templates solve as the number of hosts grows?
2. Why use user macros for thresholds instead of hard-coding values in triggers?
3. In what order does Zabbix resolve a user macro?
4. Why should you not edit an official template in place?
5. What should an operator dashboard show that a manager dashboard should not?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Templates](https://www.zabbix.com/documentation/8.0/en/manual/config/templates)
- [Zabbix 8.0: User macros](https://www.zabbix.com/documentation/8.0/en/manual/config/macros/user_macros)
- [Zabbix 8.0: Dashboards](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/dashboards)
- [Zabbix 8.0: Dashboard widgets](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/dashboards/widgets)
- [Zabbix 8.0: Upgrade procedure](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade)
- [Zabbix 8.0: Upgrade notes](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade_notes_800)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
