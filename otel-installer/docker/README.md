# Docker Installation

Deploy the OpenTelemetry Collector in Docker with Coralogix integration.

## Overview

This script runs the Coralogix OpenTelemetry Collector as a Docker container, supporting:
- **Local configuration mode**: Configuration file provided locally
- **Supervisor mode**: Remote configuration via Fleet Management

## Prerequisites

- Docker installed and running
- `curl` command
- Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/)
- For Supervisor mode: Coralogix [domain](https://coralogix.com/docs/coralogix-domain/)

> [!IMPORTANT]
> **Configuration Required**
>
> A configuration file must be provided when installing the collector with a local configuration file.

## Quick Start

### Local Configuration Mode

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" \
  -- -c /path/to/config.yaml
```

| Variable              | Description                                                                                 |
|-----------------------|---------------------------------------------------------------------------------------------|
| CORALOGIX_PRIVATE_KEY | Your Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/) |

### Supervisor Mode (Fleet Management)

```bash
CORALOGIX_DOMAIN="<your-domain>" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" \
  -- --supervisor \
  --opamp-attribute fleet.test.id=fleet-demo \
  --opamp-attribute 'deployment.environment=staging blue'
```

`--opamp-attribute` adds a non-identifying **agent** attribute to the Supervisor's OpAMP configuration. Fleet Management can use these attributes in configuration-group selectors; they are not telemetry resource attributes. The option is repeatable and splits on the first `=`, so values can contain `=` and can be shell-quoted. Keys and values must be non-empty. Duplicate keys and attempts to override the built-in `service.name` or `cx.agent.type` attributes fail before the installer changes the container. The option is valid only with `--supervisor`.

Supervised image tags `0.16.0` and later accept Collector upgrades from Fleet Management by default. The Collector binary and Supervisor state stay in a Docker volume when you reinstall with the same image tag. Each tag uses its own volume. Use `--disable-package-upgrades` to run the Collector bundled with the image.

## eBPF Profiling (opt-in)

Add `--enable-profiling` to also run the eBPF profiler on the host. It profiles every process on the host, including processes in other containers, so your application containers need no changes.

```bash
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" \
  -- -c /path/to/config.yaml --enable-profiling
```

The profiler works like the eBPF profiler in the Kubernetes integration:

- It runs as a second container, `coralogix-ebpf-profiler`, with `--privileged`, `--pid host`, `--network host` and `--uts host`. eBPF needs these to see all processes, and the host network and hostname give the real host name and EC2 metadata.
- It serves its internal metrics on `localhost:8889`, so it does not clash with a collector on the host using the default 8888.
- It adds host resource attributes (host name, `host.id`, cloud metadata on EC2) and sends profiles over OTLP to the collector on `localhost:${OTLP_GRPC_PORT}`.
- The collector exports the profiles to Coralogix. The installer starts the collector with `--feature-gates=service.profilesSupport`, and keeps it whenever the collector config has a `profiles` pipeline, even without `--enable-profiling`.
- In Supervisor mode, the profiler uses the supervised image and connects to Fleet Management as agent type `ebpf-profiler`. Its Supervisor state stays in the `coralogix-ebpf-profiler-supervisor-data` Docker volume, so reinstalls keep the same agent in Fleet Management. The base collector config also gets an `otlp` receiver, a `coralogix` exporter (application `docker`, subsystem `ebpf-profiler`) and a `profiles` pipeline, so profiles flow before Fleet Management sends a configuration. Profiler configurations written for Kubernetes do not work as-is: they use `MY_POD_IP` and a `health_check` on port 13133, which the collector already uses. Base a Fleet Management configuration on the installer's profiler config instead.

Requirements:

- Linux with kernel 4.19 or newer on x86_64, or 5.5 or newer on arm64. macOS and Windows are not supported.
- In local configuration mode, your collector config needs a `profiles` pipeline. The installer warns if it does not find one:

```yaml
exporters:
  coralogix:
    domain: "<your-domain>"
    private_key: ${env:CORALOGIX_PRIVATE_KEY}
    application_name: "<application name>"
    subsystem_name: "<subsystem name>"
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

Without Kubernetes, the profiler takes the service name from the `OTEL_SERVICE_NAME` or `OTEL_RESOURCE_ATTRIBUTES` environment variable of each profiled process. Set it on your application containers, for example `docker run -e OTEL_SERVICE_NAME=orders-api ...`. Otherwise the service name is the path of the executable.

To set the environment shown in the Profiles catalog, add a `deployment.environment.name` resource attribute in the collector config, for example with a `resource` processor in the `profiles` pipeline. In Supervisor mode, set it in the Fleet Management configuration. `--opamp-attribute` labels the agent in Fleet Management only and is not added to profiles.

### Linux hosts without Docker

On a host without Docker, run the collector with the [standalone installer](../standalone/README.md) and the profiler as a systemd service next to it.

1. Install the collector with a config it can start with, such as the installer's default config.

2. Enable profiles support. The packaged service reads `OTELCOL_OPTIONS` from `/etc/otelcol-contrib/otelcol-contrib.conf`, which takes precedence over `Environment=` in drop-ins, so add the feature gate there and keep the existing options:

   ```bash
   sudo sed -i '/^OTELCOL_OPTIONS=/{/service.profilesSupport/!s/"$/ --feature-gates=service.profilesSupport"/}' /etc/otelcol-contrib/otelcol-contrib.conf
   grep '^OTELCOL_OPTIONS=' /etc/otelcol-contrib/otelcol-contrib.conf
   ```

3. Add the `profiles` pipeline shown above to `/etc/otelcol-contrib/config.yaml`, then restart the collector and check that it stays active:

   ```bash
   sudo systemctl restart otelcol-contrib
   sleep 5 && systemctl is-active otelcol-contrib
   ```

4. Download the profiler and verify its checksum. Use `arm64` instead of `amd64` on arm64 hosts:

   ```bash
   VERSION=0.165.0
   TARBALL="otelcol-ebpf-profiler_${VERSION}_linux_amd64.tar.gz"
   curl -fsSLO "https://github.com/open-telemetry/opentelemetry-collector-releases/releases/download/v${VERSION}/${TARBALL}"
   curl -fsSLO "https://github.com/open-telemetry/opentelemetry-collector-releases/releases/download/v${VERSION}/${TARBALL}.sha256"
   echo "$(cut -d' ' -f1 "${TARBALL}.sha256")  ${TARBALL}" | sha256sum -c
   tar -xzf "$TARBALL" otelcol-ebpf-profiler
   sudo install -m 0755 otelcol-ebpf-profiler /usr/local/bin/otelcol-ebpf-profiler
   ```

5. Save the profiler config as `/etc/otelcol-ebpf-profiler/config.yaml`. It serves its internal metrics on port 8889, because the collector already uses 8888:

   ```yaml
   receivers:
     profiling:

   processors:
     memory_limiter:
       check_interval: 5s
       limit_percentage: 80
       spike_limit_percentage: 25
     resourcedetection:
       detectors: [env, system, ec2]
       timeout: 2s
       override: false
       system:
         hostname_sources: [os]
         resource_attributes:
           host.id:
             enabled: true

   exporters:
     otlp_grpc/collector:
       endpoint: localhost:4317
       tls:
         insecure: true

   service:
     telemetry:
       metrics:
         readers:
           - pull:
               exporter:
                 prometheus:
                   host: localhost
                   port: 8889
     pipelines:
       profiles:
         receivers: [profiling]
         processors: [memory_limiter, resourcedetection]
         exporters: [otlp_grpc/collector]
   ```

6. Create and start the service:

   ```bash
   sudo tee /etc/systemd/system/otelcol-ebpf-profiler.service >/dev/null <<'EOF'
   [Unit]
   Description=OpenTelemetry eBPF profiler
   After=network-online.target otelcol-contrib.service
   Wants=network-online.target

   [Service]
   ExecStart=/usr/local/bin/otelcol-ebpf-profiler --config /etc/otelcol-ebpf-profiler/config.yaml --feature-gates=service.profilesSupport
   Restart=always
   RestartSec=5
   User=root

   [Install]
   WantedBy=multi-user.target
   EOF
   sudo systemctl daemon-reload && sudo systemctl enable --now otelcol-ebpf-profiler
   ```

Check it with `sudo journalctl -u otelcol-ebpf-profiler -f`.

## Environment Variables

### Required Variables

| Variable              | Required        | Description                                                                            |
|-----------------------|-----------------|----------------------------------------------------------------------------------------|
| CORALOGIX_PRIVATE_KEY | Yes             | Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/) |
| CORALOGIX_DOMAIN      | Supervisor only | Coralogix [domain](https://coralogix.com/docs/coralogix-domain/)                       |

### Optional Variables

| Variable          | Default | Description                                 |
|-------------------|---------|---------------------------------------------|
| OTLP_GRPC_PORT    | 4317    | Host port for OTLP gRPC                     |
| OTLP_HTTP_PORT    | 4318    | Host port for OTLP HTTP                     |
| HEALTH_CHECK_PORT | 13133   | Host port for health check                  |
| MEMORY_LIMIT_MIB  | 512     | Memory limit in MiB for the collector       |
|                   |         | (can also be set via `--memory-limit` flag) |

### Configuration Environment Variables

The collector configuration can reference this environment variable:

- `${env:OTEL_MEMORY_LIMIT_MIB}` - Memory limit for the memory_limiter processor

**Example configuration:**

```yaml
processors:
  memory_limiter:
    check_interval: 5s
    limit_mib: ${env:OTEL_MEMORY_LIMIT_MIB:-512}

receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318

extensions:
  health_check:
    endpoint: 0.0.0.0:13133
```

**Notes:**
- `MEMORY_LIMIT_MIB` controls the collector's memory usage to prevent OOM kills

## Script Options

| Option                           | Description                                                                                                                                 |
|----------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------|
| `-v, --version <version>`        | Local configuration mode: collector image tag (default: Helm chart `appVersion`)                                                            |
| `--collector-version <version>`  | Collector image version (local configuration mode)                                                                                          |
| `--supervisor-version <version>` | Supervised collector image tag (supervisor mode; default: `otel-supervised-collector/CURRENT_IMAGE_VERSION`)                                |
| `-c, --config <path>`            | Path to custom configuration file                                                                                                           |
| `-s, --supervisor`               | Use supervisor mode                                                                                                                         |
| `--disable-package-upgrades`     | Disable Collector package upgrades in Supervisor mode                                                                                       |
| `--opamp-attribute <key=value>`  | Add a repeatable Supervisor OpAMP non-identifying agent attribute; supervisor mode only. Duplicate and built-in keys are rejected.          |
| `--memory-limit <MiB>`           | Memory limit in MiB for the collector (default: 512)                                                                                        |
|                                  | Config must reference: `${env:OTEL_MEMORY_LIMIT_MIB}`                                                                                       |
|                                  | (ignored in supervisor mode)                                                                                                                |
| `--enable-profiling`             | Also run the eBPF profiler container (Linux only). See [eBPF Profiling](#ebpf-profiling-opt-in)                                             |
| `--profiler-version <version>`   | eBPF profiler image tag (default: `otel-supervised-ebpf-profiler/CURRENT_COLLECTOR_VERSION`, or `CURRENT_IMAGE_VERSION` in supervisor mode) |
| `-f, --foreground`               | Run in foreground (default: detached)                                                                                                       |
| `--uninstall`                    | Stop and remove the container                                                                                                               |
| `-h, --help`                     | Show help message                                                                                                                           |

## Container Images

| Mode                               | Image                                                                                         |
|------------------------------------|-----------------------------------------------------------------------------------------------|
| Local Configuration                | `otel/opentelemetry-collector-contrib`                                                        |
| Supervisor                         | `cgx.jfrog.io/coralogix-docker-images/coralogix-otel-supervised-collector` (same as Helm/K8s) |
| eBPF profiler, local configuration | `otel/opentelemetry-collector-ebpf-profiler`                                                  |
| eBPF profiler, Supervisor          | `cgx.jfrog.io/coralogix-docker-images/coralogix-otel-supervised-ebpf-profiler`                |

Supervisor image tags follow [`otel-supervised-collector/CURRENT_IMAGE_VERSION`](https://github.com/coralogix/telemetry-shippers/blob/master/otel-supervised-collector/CURRENT_IMAGE_VERSION), not the Helm chart `appVersion`.

## Exposed Ports

| Port  | Purpose               | Override            |
|-------|-----------------------|---------------------|
| 4317  | OTLP gRPC receiver    | `OTLP_GRPC_PORT`    |
| 4318  | OTLP HTTP receiver    | `OTLP_HTTP_PORT`    |
| 13133 | Health check endpoint | `HEALTH_CHECK_PORT` |

If ports conflict with existing services, override them:

```bash
OTLP_GRPC_PORT=14317 OTLP_HTTP_PORT=14318 CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml
```

## Examples

### Basic Usage

```bash
# With custom config (recommended)
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config /path/to/config.yaml

# With custom memory limit
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml --memory-limit 2048

# Specific version
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml --version 0.140.1

# Supervisor mode
CORALOGIX_DOMAIN="eu2.coralogix.com" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --supervisor \
  --opamp-attribute fleet.test.id=fleet-demo \
  --opamp-attribute 'deployment.environment=staging=blue'

# Run in foreground
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml --foreground
```

### Gateway Mode with Custom Memory

```bash
# Gateway mode with 2GB memory limit (using flag)
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config gateway-config.yaml --memory-limit 2048

# Alternative: using environment variable
MEMORY_LIMIT_MIB=2048 CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config gateway-config.yaml
```

### Custom Ports

```bash
# Use non-default ports to avoid conflicts
OTLP_GRPC_PORT=14317 OTLP_HTTP_PORT=14318 CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml
```

### Supervisor Mode with Custom Settings

```bash
# Supervisor mode (memory limit is ignored, managed by OpAMP server)
CORALOGIX_DOMAIN="eu2.coralogix.com" CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --supervisor
```

**Note:** `--memory-limit` and `MEMORY_LIMIT_MIB` are ignored in supervisor mode as configuration is managed remotely by the OpAMP server.

### Management Commands

```bash
# Stop and remove
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --uninstall
```

## Container Management

```bash
# View logs
docker logs -f coralogix-otel-collector

# Check status
docker ps | grep coralogix-otel-collector

# Health check
curl -s http://localhost:13133/health

# Restart
docker restart coralogix-otel-collector

# Stop and remove
docker stop coralogix-otel-collector && docker rm coralogix-otel-collector
```

## Upgrade

Running the script again automatically replaces the existing container with the new version:

```bash
# Upgrade to latest
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml

# Upgrade to specific version
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml --version 0.141.0

# Upgrade and change memory limit (using flag)
CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml --memory-limit 2048

# Alternative: using environment variable
MEMORY_LIMIT_MIB=2048 CORALOGIX_PRIVATE_KEY="<your-private-key>" \
  bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --config config.yaml
```

**Note:** You can change the memory limit during an upgrade by using the `--memory-limit` flag or setting the `MEMORY_LIMIT_MIB` environment variable when running the script again.

## Uninstall

```bash
bash -c "$(curl -fsSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --uninstall
```

Or manually:

```bash
docker stop coralogix-otel-collector && docker rm coralogix-otel-collector
```

## Notes

- **Config storage**: Config files are stored in `~/.coralogix-otel-collector/` and persist across reboots
- **Local configuration mode**: Requires a config file (`-c` or `--config`). A configuration file must be provided for the collector to function properly
- **Supervisor mode**: Config is managed remotely via Coralogix Fleet Management. The `-c`/`--config` flag is ignored in supervisor mode with a warning
- **Port conflicts**: Script checks for port availability before starting and provides clear error messages
- **Environment variables**: Configuration files should use environment variable substitution (e.g., `${env:OTEL_MEMORY_LIMIT_MIB}`) to leverage the script's environment variable support
- **Memory management**: The `MEMORY_LIMIT_MIB` environment variable helps prevent OOM kills by configuring the memory_limiter processor
- **Network binding**: Receivers bind to `0.0.0.0` by default to allow Docker port mapping to work correctly. External access is controlled via Docker port mapping (`-p` flags)
- Container name: `coralogix-otel-collector`
