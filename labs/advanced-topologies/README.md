# Advanced Topologies

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

Optional components for the later modules and the capstone. Each one is a single Quadlet unit that you add to the running core lab; none of them is needed for the beginner modules.

## Table of Contents

- [Overview](#overview)
- [Java Gateway](#java-gateway)
- [SNMP Traps](#snmp-traps)
- [Optional Exploration Without Units](#optional-exploration-without-units)
  - [MCP Server for AI Agents](#mcp-server-for-ai-agents)
  - [OpenTelemetry APM](#opentelemetry-apm)
- [Guidance](#guidance)

## Overview

```mermaid
flowchart LR
  subgraph net["zbx-net 10.89.120.0/24"]
    server["zbx-server (pod zbx-core)"]
    jgw["zbx-java-gateway :10052"]
    traps["zbx-snmptraps :1162/udp"]
    vol[("volume zbx-snmptraps-data")]
  end
  server -- "JMX items" --> jgw
  traps -- "writes snmptraps.log" --> vol
  vol -- "reads" --> server
```

| Component | Unit | Start with | Host port |
|---|---|---|---|
| Java gateway | `labs/advanced-topologies/quadlet/zbx-java-gateway.container` | `scripts/start.sh --with java` | none (12211 reserved; reached on `zbx-net`) |
| SNMP trap receiver | `labs/advanced-topologies/quadlet/zbx-snmptraps.container` | `scripts/start.sh --with snmptraps` | 127.0.0.1:12210/udp → 1162/udp |

The server is already prepared for both: `ZBX_JAVAGATEWAY=zbx-java-gateway`, `ZBX_STARTJAVAPOLLERS=1`, `ZBX_ENABLE_SNMP_TRAPS=true` and the shared volume `zbx-snmptraps-data` mounted at `/var/lib/zabbix/snmptraps`. Port 12212 belongs to the upgrade rehearsal (module 11); ports 12213 to 12220 stay free for capstone work.

[↑ Back to TOC](#table-of-contents)

## Java Gateway

```bash
scripts/start.sh --with java
podman logs zbx-java-gateway | tail -n 3
```

The server is already configured for the gateway (`ZBX_JAVAGATEWAY=zbx-java-gateway`, one Java poller) and reaches it by name on `zbx-net`. The gateway accepts requests only from `10.89.120.0/24` (`ZBX_SERVER` in the unit), so the server and the lab proxies can use it.

1. Prove the path from the server to the gateway with an internal item on the *Zabbix server* host: type **Zabbix internal**, key `zabbix[java,,ping]`, type of information *Numeric (unsigned)*. Its value turns to `1` within a minute.
2. For real JMX data, add a Java application container to `zbx-net` with JMX enabled (for example on port 9999), give a host a **JMX** interface pointing at it and link *Generic Java JMX*.

The gateway publishes no host port (12211 stays reserved): Zabbix reaches it on `zbx-net`, and so does the toolbox, for example `scripts/toolbox.sh bash -c 'nc -z zbx-java-gateway 10052 && echo open'`.

[↑ Back to TOC](#table-of-contents)

## SNMP Traps

```bash
scripts/start.sh --with snmptraps
```

`zbx-snmptraps` receives traps on UDP 1162 and writes them to `snmptraps.log` in the `zbx-snmptraps-data` volume. The server mounts the same volume and its SNMP trapper reads that file (`ZBX_ENABLE_SNMP_TRAPS=true`). The server matches each trap to a host by the **source address** of the trap.

1. Create a host `snmp-lab` with an **SNMP** interface (SNMPv2, community `public`) at IP `10.89.120.10`. That is the fixed address of the core pod on `zbx-net`, so traps sent from the toolbox come from it.
2. Add two items of type **SNMP trap**, type of information *Log*:
   - key `snmptrap[coldStart]`: catches traps whose text matches the regular expression `coldStart`;
   - key `snmptrap.fallback`: catches every trap from this address that no other item matched.
3. Wait about a minute for the configuration cache, then send a cold start trap from the toolbox:

   ```bash
   scripts/toolbox.sh snmptrap -v 2c -c public zbx-snmptraps:1162 '' \
     1.3.6.1.6.3.1.1.5.1 1.3.6.1.2.1.1.6.0 s "course trap test"
   ```

4. Check that the receiver wrote it, then open *Latest data* for `snmp-lab`. The `snmptrap[coldStart]` item holds the trap text.

   ```bash
   podman exec zbx-snmptraps tail -n 6 /var/lib/zabbix/snmptraps/snmptraps.log
   ```

If no host has an SNMP interface at the source address, the server log shows `unmatched trap received from "<address>"` and no item gets the value. From another machine, send traps to this host on UDP port 12210; they then arrive with that machine's address (or the rootless network gateway's), and the host interface must use that address.

[↑ Back to TOC](#table-of-contents)

## Optional Exploration Without Units

These 8.0 features are worth a look in the capstone, but the course ships no units for them. Read the official pages and add your own `.container` unit on `zbx-net` if you want to try them.

### MCP Server for AI Agents

Zabbix 8.0 ships an MCP (Model Context Protocol) server image, `zabbix/zabbix-mcp-server`, that lets AI agents query Zabbix through a controlled set of API tools. It needs the frontend API URL (inside the pod: `http://127.0.0.1:8080/api_jsonrpc.php`) and an API token for a user whose role allows API access. Inside the core pod, port 8443 is already used by the frontend image, so set its listen port to something else (for example 9443).

- [What's new in 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)
- [zabbix-docker 8.0 (MCP server variables)](https://github.com/zabbix/zabbix-docker/tree/8.0)

[↑ Back to TOC](#table-of-contents)

### OpenTelemetry APM

8.0 can take OpenTelemetry traces (OTLP) into a proxy and store them in ClickHouse for APM views. This needs a ClickHouse history backend and changes to the server and proxy configuration, which is too heavy for the course lab.

- [What's new in 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)
- [Zabbix 8.0 manual](https://www.zabbix.com/documentation/8.0/en/manual)

[↑ Back to TOC](#table-of-contents)

## Guidance

- Do not introduce advanced components during the beginner modules.
- Add one component at a time and write down why it exists.
- Keep the core pod stable while you test expansion patterns.
- If a component does not support a clear learning objective, leave it out.

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
