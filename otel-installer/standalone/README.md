# Standalone Installation (Linux/macOS)

Install the OpenTelemetry Collector directly on Linux or macOS as a system service.

## Overview

This script deploys the Coralogix OpenTelemetry Collector as:
- **Linux**: systemd service
- **macOS**: LaunchDaemon (system-wide) or LaunchAgent (user-level)

Both support **local configuration mode** (configuration file provided locally) and **supervisor mode** (remote configuration via Fleet Management).

<!-- split title="Linux Installation" path="installation/linux/index.md" -->

# Linux Installation

Install the OpenTelemetry Collector as a systemd service on Linux.

## Prerequisites

- Linux (Debian, Ubuntu, RHEL, CentOS, Amazon Linux, SUSE)
- `curl` and `tar` commands
- Root/sudo access
- Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/)

> [!IMPORTANT]
> **Configuration Required**
>
> A configuration file must be provided when installing the collector. Use the example configuration from the [`otel-linux-standalone/build/otel-config.yaml`](https://github.com/coralogix/telemetry-shippers/tree/master/otel-linux-standalone/build/otel-config.yaml) file. **Make sure to update the `domain` value** in the configuration file to match your [Coralogix domain](https://coralogix.com/docs/coralogix-domain/).

## Environment Variables

### Required Variables

| Variable              | Required             | Description                                                                                 |
|-----------------------|----------------------|---------------------------------------------------------------------------------------------|
| CORALOGIX_PRIVATE_KEY | Yes                  | Your Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/) |
| CORALOGIX_DOMAIN      | Supervisor mode only | Your Coralogix [domain](https://coralogix.com/docs/coralogix-domain/)                       |

### Automatically Set Variables

The installer automatically sets these environment variables for the collector service:

| Variable              | Default   | Description                                                         |
|-----------------------|-----------|---------------------------------------------------------------------|
| OTEL_MEMORY_LIMIT_MIB | 512       | Memory limit in MiB (set via `--memory-limit` flag)                 |
| OTEL_LISTEN_INTERFACE | 127.0.0.1 | Network interface for receivers (set via `--listen-interface` flag) |

To use these in your configuration file:

```yaml
processors:
  memory_limiter:
    limit_mib: ${env:OTEL_MEMORY_LIMIT_MIB:-512}

receivers:
  otlp:
    protocols:
      grpc:
        endpoint: ${env:OTEL_LISTEN_INTERFACE:-127.0.0.1}:4317
```

## Supported Platforms

### Linux Distributions

- Debian, Ubuntu
- RHEL, CentOS, Fedora
- Amazon Linux, Amazon Linux 2023
- Rocky Linux, AlmaLinux, Oracle Linux
- SUSE Linux Enterprise Server, openSUSE

### Architectures

- x86_64 (amd64)
- ARM64 (aarch64)

## Install with Custom Configuration

To install with your own configuration file:

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml
```

## Install Specific Version

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --version 0.140.1
```

## Install with Custom Memory Limit

Allocate more memory to the collector (useful for high-volume environments):

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --memory-limit 2048
```

> **Note:** Your configuration must reference `${env:OTEL_MEMORY_LIMIT_MIB}` for this to take effect.

## Install as Gateway (Listen on All Interfaces)

By default, the collector listens only on `127.0.0.1` (localhost). To accept connections from other hosts (gateway mode):

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --listen-interface 0.0.0.0
```

> **Note:** Your configuration must reference `${env:OTEL_LISTEN_INTERFACE}` for this to take effect.

## Install with Custom Memory and Network Settings

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --memory-limit 2048 --listen-interface 0.0.0.0
```

## Linux Capabilities

Linux capabilities (`CAP_SYS_PTRACE`, `CAP_DAC_READ_SEARCH`) are required for:
- **Process metrics**: To read detailed process information (CPU, memory, disk I/O)

### Automatic Enablement

Capabilities are automatically enabled based on your installation mode:

**Local Configuration Mode:**
- Capabilities are automatically enabled when:
  - Process metrics are detected in your configuration

**Supervisor Mode:**
- Capabilities are enabled by default
- Use `--disable-capabilities` flag to opt-out:

```bash
CORALOGIX_DOMAIN="<your-domain>" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- --supervisor --disable-capabilities
```

> **Security Note:** Capabilities are granted only to the collector binary using Linux capabilities, avoiding the need to run as root. This is a secure, opt-in mechanism.

## eBPF Profiling

`--enable-profiling` also installs the OpenTelemetry eBPF profiler as a systemd service, `coralogix-ebpf-profiler`. It profiles all processes on the host and sends profiles over OTLP to the collector on port 4317. Linux only, in local configuration mode (`--supervisor` is not supported yet).

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --enable-profiling
```

- The profiler binary comes from the upstream `otelcol-ebpf-profiler` release. `--profiler-version` sets the version (default: [`CURRENT_COLLECTOR_VERSION`](../../otel-supervised-ebpf-profiler/CURRENT_COLLECTOR_VERSION)).
- It runs as root, since eBPF needs it, and serves its internal metrics on `localhost:8889` so it does not clash with the collector on 8888.
- It adds host resource attributes (host name, `host.id`, cloud metadata on EC2, GCP and Azure). The service name comes from each process's `OTEL_SERVICE_NAME` or `OTEL_RESOURCE_ATTRIBUTES`, otherwise the executable path.
- The collector runs with `--feature-gates=service.profilesSupport`, set in `/etc/otelcol-contrib/collector-options.env`. The installer also sets it whenever the config has a `profiles` pipeline.
- Requires kernel 4.19 or newer on x86_64, or 5.5 or newer on arm64.

Your config needs an `otlp` receiver on port 4317 and a `profiles` pipeline. The installer warns if it does not find one:

```yaml
exporters:
  coralogix:
    # ...
    profiles:
      headers:
        x-coralogix-ingress: otlp/v1.10.0

service:
  pipelines:
    profiles:
      receivers: [otlp]
      processors: [memory_limiter]
      exporters: [coralogix]
```

`--uninstall` also removes the profiler.

## Supervisor Mode

Supervisor mode enables remote configuration management through Coralogix [Fleet Management](https://coralogix.com/docs/user-guides/fleet-management/overview/):

```bash
CORALOGIX_DOMAIN="<your-domain>" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- --supervisor \
  --opamp-attribute fleet.test.id=fleet-demo \
  --opamp-attribute 'deployment.environment=staging blue'
```

`--opamp-attribute` adds repeatable non-identifying agent attributes for Fleet Management selectors. Values may contain `=` and be shell-quoted. Duplicate keys and built-in `service.name` or `cx.agent.type` overrides fail; the option requires supervisor mode.

### Supervisor Mode Features

- **Collector upgrades**: Coralogix Supervisor 0.162.0 and later accept Collector packages from Fleet Management by default. Use `--disable-package-upgrades` to opt out.
- **Automatic capabilities**: Linux capabilities are enabled by default to support process metrics when added via Fleet Manager (use `--disable-capabilities` to opt-out)
- **Installation summary**: View installation details and useful commands in `/etc/opampsupervisor/INSTALLATION_SUMMARY.txt`

## Script Options

| Option                           | Description                                                                                                        |
|----------------------------------|--------------------------------------------------------------------------------------------------------------------|
| `-v, --version <version>`        | Install specific collector version                                                                                 |
| `-c, --config <path>`            | Path to custom configuration file                                                                                  |
| `-s, --supervisor`               | Install with OpAMP Supervisor mode (Linux systemd or macOS LaunchDaemon)                                           |
| `--opamp-attribute <key=value>`  | Add a repeatable Supervisor OpAMP non-identifying agent attribute (supervisor mode only)                           |
| `--memory-limit <MiB>`           | Total memory in MiB to allocate to the collector (default: 512) (ignored in supervisor mode)                       |
| `--listen-interface <ip>`        | Network interface for receivers to listen on (default: 127.0.0.1). Use `0.0.0.0` for all interfaces (gateway mode) |
| `--disable-capabilities`         | Disable automatic Linux capabilities enablement (supervisor mode only, not recommended)                            |
| `--disable-package-upgrades`     | Disable Collector package upgrades in Supervisor mode                                                              |
| `--supervisor-version <version>` | Supervisor version (supervisor mode only)                                                                          |
| `--collector-version <version>`  | Collector version (supervisor mode only)                                                                           |
| `--enable-profiling`             | Also install the eBPF profiler as a systemd service (Linux, local configuration mode only)                         |
| `--profiler-version <version>`   | eBPF profiler version (with `--enable-profiling`)                                                                  |
| `--uninstall`                    | Remove the collector (keeps config)                                                                                |
| `--uninstall --purge`            | Remove the collector and all configuration                                                                         |
| `-h, --help`                     | Show help message                                                                                                  |

> **Note:** `--memory-limit` sets the `OTEL_MEMORY_LIMIT_MIB` environment variable. Your configuration must reference `${env:OTEL_MEMORY_LIMIT_MIB}` for this to take effect.
>
> **Note:** `--listen-interface` sets the `OTEL_LISTEN_INTERFACE` environment variable. Your configuration must reference `${env:OTEL_LISTEN_INTERFACE}` for this to take effect.

## Installation Locations

### Local Configuration Mode

| Component            | Location                                        |
|----------------------|-------------------------------------------------|
| Binary               | `/usr/bin/otelcol-contrib`                      |
| Configuration        | `/etc/otelcol-contrib/config.yaml`              |
| Installation Summary | `/etc/otelcol-contrib/INSTALLATION_SUMMARY.txt` |
| Service              | `otelcol-contrib.service` (systemd)             |
| Logs                 | `journalctl -u otelcol-contrib`                 |
| Profiler Binary      | `/usr/local/bin/otelcol-ebpf-profiler`          |
| Profiler Config      | `/etc/otelcol-contrib/profiler-config.yaml`     |
| Profiler Service     | `coralogix-ebpf-profiler.service` (systemd)     |

### Supervisor Mode

| Component            | Location                                                                                                                        |
|----------------------|---------------------------------------------------------------------------------------------------------------------------------|
| Collector Binary     | `/var/lib/opampsupervisor/otelcol-contrib` on Linux with package upgrades enabled. Otherwise, `/usr/local/bin/otelcol-contrib`. |
| Supervisor Config    | `/etc/opampsupervisor/config.yaml`                                                                                              |
| Collector Config     | `/etc/opampsupervisor/collector.yaml`                                                                                           |
| Effective Config     | `/var/lib/opampsupervisor/effective.yaml`                                                                                       |
| Installation Summary | `/etc/opampsupervisor/INSTALLATION_SUMMARY.txt`                                                                                 |
| Service              | `opampsupervisor.service` (systemd)                                                                                             |
| Logs                 | `/var/log/opampsupervisor/opampsupervisor.log`                                                                                  |

## Service Management

### Local Configuration Mode

```bash
# Check status
sudo systemctl status otelcol-contrib

# View logs
sudo journalctl -u otelcol-contrib -f

# Restart
sudo systemctl restart otelcol-contrib

# Validate config
/usr/bin/otelcol-contrib validate --config /etc/otelcol-contrib/config.yaml
```

### Supervisor Mode

```bash
# Check status
sudo systemctl status opampsupervisor

# View logs
sudo journalctl -u opampsupervisor -f
tail -f /var/log/opampsupervisor/opampsupervisor.log

# Restart
sudo systemctl restart opampsupervisor
```

## Uninstall

Remove the collector while keeping configuration and logs:

```bash
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- --uninstall
```

Remove the collector and all data:

```bash
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- --uninstall --purge
```

## Configuration Behavior

| Scenario        | Action                            |
|-----------------|-----------------------------------|
| Fresh install   | Creates default empty config      |
| Config exists   | Preserves existing config         |
| With `--config` | Uses provided config              |
| Supervisor mode | Config managed remotely via OpAMP |

### Environment Variables in Configuration

The installer automatically sets `OTEL_MEMORY_LIMIT_MIB` and `OTEL_LISTEN_INTERFACE` environment variables for the collector service. To use them in your custom configuration:

- **Memory Limiter:** `limit_mib: ${env:OTEL_MEMORY_LIMIT_MIB:-512}`
- **Receiver Endpoint:** `endpoint: ${env:OTEL_LISTEN_INTERFACE:-127.0.0.1}:4317`

The installer will warn you if you specify `--memory-limit` or `--listen-interface` but your configuration doesn't reference these variables.

## Troubleshooting

### Service fails to start

1. Check status: `sudo systemctl status otelcol-contrib`
2. Check logs: `sudo journalctl -u otelcol-contrib -n 50`
3. Validate config: `/usr/bin/otelcol-contrib validate --config /etc/otelcol-contrib/config.yaml`

### Switching between modes

Uninstall before switching between local configuration and supervisor modes:

```bash
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- --uninstall --purge
CORALOGIX_DOMAIN="<your-domain>" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- --supervisor
```

<!-- /split -->

<!-- split title="macOS Installation" path="installation/macos/index.md" -->

# macOS Installation

Install the OpenTelemetry Collector on macOS as a LaunchDaemon (system-wide) or LaunchAgent (user-level).

## Prerequisites

- macOS (Intel or Apple Silicon)
- `curl` and `tar` commands
- Root/sudo access
- Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/)

## Quick Start

Run the following command to install the collector with a configuration file:

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml
```

## Environment Variables

### Required Variables

| Variable                   | Required | Description                                                                                 |
|----------------------------|----------|---------------------------------------------------------------------------------------------|
| CORALOGIX_PRIVATE_KEY      | Yes      | Your Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/) |
| CORALOGIX_MACOS_USER_AGENT | No       | Set to `true` to install as user-level LaunchAgent (default: system-wide LaunchDaemon)      |

### Automatically Set Variables

The installer automatically sets these environment variables for the collector service:

| Variable              | Default   | Description                                                         |
|-----------------------|-----------|---------------------------------------------------------------------|
| OTEL_MEMORY_LIMIT_MIB | 512       | Memory limit in MiB (set via `--memory-limit` flag)                 |
| OTEL_LISTEN_INTERFACE | 127.0.0.1 | Network interface for receivers (set via `--listen-interface` flag) |

To use these in your configuration file:

```yaml
processors:
  memory_limiter:
    limit_mib: ${env:OTEL_MEMORY_LIMIT_MIB:-512}

receivers:
  otlp:
    protocols:
      grpc:
        endpoint: ${env:OTEL_LISTEN_INTERFACE:-127.0.0.1}:4317
```

Supervisor mode is supported as a system-wide LaunchDaemon. It does not support the user-level LaunchAgent mode.

## macOS LaunchAgent (User-Level)

Install as a user-level agent that runs at login (instead of system-wide at boot):

```bash
CORALOGIX_MACOS_USER_AGENT="true" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml
```

## Install with Custom Configuration

To install with your own configuration file:

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml
```

## Install Specific Version

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --version 0.140.1
```

## Install with Custom Memory Limit

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --memory-limit 2048
```

> **Note:** Your configuration must reference `${env:OTEL_MEMORY_LIMIT_MIB}` for this to take effect.

## Install as Gateway (Listen on All Interfaces)

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" \
  -- -c /path/to/config.yaml --listen-interface 0.0.0.0
```

> **Note:** Your configuration must reference `${env:OTEL_LISTEN_INTERFACE}` for this to take effect.

## Script Options

| Option                    | Description                                                                                                        |
|---------------------------|--------------------------------------------------------------------------------------------------------------------|
| `-v, --version <version>` | Install specific collector version                                                                                 |
| `-c, --config <path>`     | Path to custom configuration file                                                                                  |
| `--memory-limit <MiB>`    | Total memory in MiB to allocate to the collector (default: 512)                                                    |
| `--listen-interface <ip>` | Network interface for receivers to listen on (default: 127.0.0.1). Use `0.0.0.0` for all interfaces (gateway mode) |
| `--uninstall`             | Remove the collector (keeps config)                                                                                |
| `--uninstall --purge`     | Remove the collector and all configuration                                                                         |
| `-h, --help`              | Show help message                                                                                                  |

> **Note:** `--memory-limit` sets the `OTEL_MEMORY_LIMIT_MIB` environment variable. Your configuration must reference `${env:OTEL_MEMORY_LIMIT_MIB}` for this to take effect.
>
> **Note:** `--listen-interface` sets the `OTEL_LISTEN_INTERFACE` environment variable. Your configuration must reference `${env:OTEL_LISTEN_INTERFACE}` for this to take effect.

## Installation Locations

| Component     | LaunchDaemon (system-wide)                           | LaunchAgent (user-level)                             |
|---------------|------------------------------------------------------|------------------------------------------------------|
| Binary        | `/usr/local/bin/otelcol-contrib`                     | `/usr/local/bin/otelcol-contrib`                     |
| Configuration | `/etc/otelcol-contrib/config.yaml`                   | `/etc/otelcol-contrib/config.yaml`                   |
| Plist         | `/Library/LaunchDaemons/com.coralogix.otelcol.plist` | `~/Library/LaunchAgents/com.coralogix.otelcol.plist` |
| Logs          | `/var/log/otel-collector/otel-collector.log`         | `~/Library/Logs/otel-collector/otel-collector.log`   |

## Service Management

### LaunchDaemon (System-Wide)

```bash
# Check status
sudo launchctl list | grep otelcol

# View logs
tail -f /var/log/otel-collector/otel-collector.log

# Restart
sudo launchctl bootout system /Library/LaunchDaemons/com.coralogix.otelcol.plist
sudo launchctl bootstrap system /Library/LaunchDaemons/com.coralogix.otelcol.plist
```

### LaunchAgent (User-Level)

```bash
# Check status
launchctl list | grep otelcol

# View logs
tail -f ~/Library/Logs/otel-collector/otel-collector.log

# Restart
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.coralogix.otelcol.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.coralogix.otelcol.plist
```

## Uninstall

Remove the collector while keeping configuration and logs:

```bash
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- --uninstall
```

Remove the collector and all data:

```bash
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- --uninstall --purge
```

## Configuration Behavior

| Scenario      | Action                       |
|---------------|------------------------------|
| Fresh install | Creates default empty config |
| Config exists | Preserves existing config    |
| Auto-upgrade  | Preserves existing config    |

### Environment Variables in Configuration

The installer automatically sets `OTEL_MEMORY_LIMIT_MIB` and `OTEL_LISTEN_INTERFACE` environment variables for the collector service. To use them in your custom configuration:

- **Memory Limiter:** `limit_mib: ${env:OTEL_MEMORY_LIMIT_MIB:-512}`
- **Receiver Endpoint:** `endpoint: ${env:OTEL_LISTEN_INTERFACE:-127.0.0.1}:4317`

The installer will warn you if you specify `--memory-limit` or `--listen-interface` but your configuration doesn't reference these variables.

## Troubleshooting

### Service fails to start

1. Check plist exists: `ls -la /Library/LaunchDaemons/com.coralogix.otelcol.plist`
2. Check logs: `tail -f /var/log/otel-collector/otel-collector.log`
3. Validate config: `/usr/local/bin/otelcol-contrib validate --config /etc/otelcol-contrib/config.yaml`

<!-- /split -->

## Additional Resources

|                             |                                                                                                  |
|-----------------------------|--------------------------------------------------------------------------------------------------|
| GitHub Repository           | [telemetry-shippers](https://github.com/coralogix/telemetry-shippers/tree/master/otel-installer) |
| OpenTelemetry Documentation | [OpenTelemetry](https://opentelemetry.io/docs/collector/)                                        |

## Support

**Need help?**

Our world-class customer success team is available 24/7 to walk you through your setup and answer any questions that may come up.

Feel free to reach out to us **via our in-app chat** or by sending us an email at [support@coralogix.com](mailto:support@coralogix.com).
