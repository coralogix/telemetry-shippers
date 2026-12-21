# Windows Installation

Install the OpenTelemetry Collector directly on Windows as a Windows Service.

## Overview

This PowerShell script deploys the Coralogix OpenTelemetry Collector as a Windows Service. It supports both **local configuration mode** (configuration file provided locally) and **supervisor mode** (remote configuration via Fleet Management).

## Prerequisites

- Windows 10/11, Windows Server 2016 or later
- PowerShell 5.1 or later
- Administrator privileges
- Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/)

> [!IMPORTANT]
> **Configuration Required**
>
> A configuration file must be provided when installing the collector. Use the example configuration from the [`otel-windows-standalone/build`](https://github.com/coralogix/telemetry-shippers/tree/master/otel-windows-standalone/build) folder. **Make sure to update the `domain` value** in the configuration file to match your [Coralogix domain](https://coralogix.com/docs/coralogix-domain/).

## Quick Start

Run the following command in an elevated PowerShell (Run as Administrator) to download the installer from GitHub and install with your config file:

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Config 'C:\path\to\your\config.yaml'
```

Replace `<your-private-key>` with your [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/) and `C:\path\to\your\config.yaml` with the path to your config file. Ensure the config file exists on the machine before running (e.g. create it in Notepad and save as `C:\otel\config.yaml`). **Copy the command as a single line;** the key must be in single quotes with a closing quote before the semicolon (e.g. `'your-key'; & $f`).

> **Note:** On **Windows Server 2016 or older**, prepend `[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; ` to the command so the download from GitHub succeeds (GitHub requires TLS 1.2+).
>
> **Note:** For specific versions, see [releases](https://github.com/coralogix/telemetry-shippers/releases) (look for `otel-installer-v*` tags).

## Environment Variables

### Required Variables

| Variable              | Required             | Description                                                                                 |
|-----------------------|----------------------|---------------------------------------------------------------------------------------------|
| CORALOGIX_PRIVATE_KEY | Yes                  | Your Coralogix [Send-Your-Data API key](https://coralogix.com/docs/send-your-data-api-key/) |
| CORALOGIX_DOMAIN      | Supervisor mode only | Your Coralogix [domain](https://coralogix.com/docs/coralogix-domain/)                       |

### Automatically Set Variables

The installer automatically sets these environment variables for the collector service:

| Variable              | Default   | Description                                                            |
|-----------------------|-----------|------------------------------------------------------------------------|
| OTEL_MEMORY_LIMIT_MIB | 512       | Memory limit in MiB (set via `-MemoryLimit` parameter)                 |
| OTEL_LISTEN_INTERFACE | 127.0.0.1 | Network interface for receivers (set via `-ListenInterface` parameter) |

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

### Windows Versions

- Windows 10 (all editions)
- Windows 11 (all editions)
- Windows Server 2016 and later

### Architectures

- x64 (amd64)
- ARM64

## Install with Custom Configuration

To install with your own configuration file (script is downloaded from GitHub and run from temp):

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Config 'C:\path\to\config.yaml'
```

## Install Specific Version

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Version 0.144.0
```

## Install with Custom Memory Limit

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -MemoryLimit 2048
```

> **Note:** Your configuration must reference `${env:OTEL_MEMORY_LIMIT_MIB}` for this to take effect.

## Install as Gateway (Listen on All Interfaces)

By default, the collector listens only on `127.0.0.1`. To accept connections from other hosts (gateway mode):

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -ListenInterface 0.0.0.0
```

> **Note:** Your configuration must reference `${env:OTEL_LISTEN_INTERFACE}` for this to take effect.

## Dynamic Metadata Parsing (IIS Logs)

Enable dynamic metadata parsing for file-based logs, such as IIS logs with header-based format detection:

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -EnableDynamicIISParsing
```

This option creates a storage directory at `C:\ProgramData\OpenTelemetry\Collector\storage` and runs the collector with `--feature-gates=filelog.allowHeaderMetadataParsing`. Only available in regular mode, not supervisor mode.

> **Note:** If your configuration file uses the `file_storage` extension (e.g. for checkpoint state), you must also pass `-EnableDynamicIISParsing` so the installer creates the required storage directory. Without it, the service will fail to start with an error about the storage directory not existing.

## Supervisor Mode

Supervisor mode enables remote configuration management through Coralogix [Fleet Management](https://coralogix.com/docs/user-guides/fleet-management/overview/).

The generated config enables Collector package upgrades by default for Coralogix Supervisor 0.162.0 or later downloaded by the installer. Use `-DisablePackageUpgrades` to opt out. With a local Supervisor MSI, you can set `accepts_packages: true` under `capabilities` in a custom config passed to `-SupervisorOpampConfig`.

### Basic Installation

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_DOMAIN='<your-domain>'; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Supervisor
```

### With Fleet Management Selector Attributes

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_DOMAIN='<your-domain>'; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Supervisor -SupervisorOpampAttribute 'fleet.test.id=fleet-demo','deployment.environment=staging'
```

`-SupervisorOpampAttribute` is repeatable and adds non-identifying agent attributes for Fleet Management selectors. Duplicate keys and built-in `service.name` or `cx.agent.type` overrides fail. It cannot be combined with `-SupervisorOpampConfig`.

> **Note:** Supervisor mode requires version **0.144.0 or higher** (Windows MSI is available from this version). If the detected version is lower, the script will automatically use 0.144.0.

### With Specific Versions

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_DOMAIN='<your-domain>'; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Supervisor -SupervisorVersion 0.144.0 -CollectorVersion 0.144.0
```

### With Local MSI File

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_DOMAIN='<your-domain>'; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Supervisor -SupervisorMsi 'C:\path\to\opampsupervisor.msi'
```

### With Custom Base Collector Config

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_DOMAIN='<your-domain>'; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Supervisor -SupervisorCollectorBaseConfig 'C:\path\to\collector.yaml'
```

The base config is merged with remote configuration from Fleet Manager. The config cannot contain the `opamp` extension (the supervisor manages the OpAMP connection).

### Automatic IIS Tracing

On an x64 IIS 10 host, use **64-bit Windows PowerShell as Administrator**:

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_DOMAIN='<your-domain>'; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Supervisor -InstrumentIIS
```

For a targeted pilot, add `-IISAppPools 'Checkout'`. Pass several exact pool names as a PowerShell array, for example `-IISAppPools @('Checkout', 'Catalog')`. The installer retains an existing list on reinstall unless a replacement list is supplied. A fresh install with no list scans every eligible pool. Hosts using IIS Shared Configuration are skipped because changing one pool could affect multiple servers.

The installer starts the **Coralogix IIS Instrumentation** scheduled task as SYSTEM and scans every five minutes by default. Use `-IISScanIntervalMinutes` to change the interval. The task configures dedicated pools for framework-dependent, in-process ASP.NET Core apps running on x64 .NET 10. It skips shared pools, unsupported applications and existing instrumentation. By default, a running worker defers activation until a scan finds the pool idle. Use `-RecycleNewIISPools` to allow recycling newly configured running pools. If a managed pool becomes ineligible, the task removes its own matching settings so new workers do not inherit them. IIS may recycle a worker when configuration changes.

The generated base config receives traces at `http://127.0.0.1:4318/v1/traces` and sends traces and derived request, error and latency metrics to Coralogix under the `windows-iis` application. A custom base config takes precedence. Keep the local OTLP HTTP receiver and a trace pipeline to Coralogix, and include a span-metrics pipeline for APM when supplying a custom base or Fleet Management config. Pool identities need read and execute access to the instrumentation package under `%ProgramFiles%\Coralogix IIS Instrumentation`.

The task checks the local OTLP receiver before activation. A managed pool means its startup configuration matches. Verify trace delivery and APM metrics with a request to the instrumented app. During uninstall, if a previous worker stays running, wait for it to exit or recycle just that pool, then retry uninstall. The installer keeps the package until the old worker has stopped.

When running from a repository checkout, keep `coralogix-iis-instrumentation.ps1` alongside the installer. The published installer includes its matching helper.

```powershell
Get-ScheduledTaskInfo -TaskName 'Coralogix IIS Instrumentation'
Get-Content "$env:ProgramFiles\Coralogix IIS Instrumentation\state\latest-run.json"
```

## Script Parameters

| Parameter                               | Description                                                      |
|-----------------------------------------|------------------------------------------------------------------|
| `-Version <version>`                    | Install specific collector version                               |
| `-Config <path>`                        | Path to custom configuration file                                |
| `-MemoryLimit <MiB>`                    | Total memory in MiB to allocate (default: 512)                   |
| `-ListenInterface <ip>`                 | Network interface for receivers (default: 127.0.0.1)             |
| `-Supervisor`                           | Install with OpAMP Supervisor mode                               |
| `-InstrumentIIS`                        | Enable recurring IIS instrumentation in Supervisor mode          |
| `-IISAppPools <names>`                   | Restrict activation to exact pool names                          |
| `-RecycleNewIISPools`                   | Allow recycling newly configured running pools                   |
| `-IISScanIntervalMinutes <minutes>`      | IIS scan interval from 1 to 1440 minutes (default 5)              |
| `-DisablePackageUpgrades`               | Disable Collector package upgrades in Supervisor mode            |
| `-SupervisorVersion <version>`          | Supervisor version (supervisor mode only)                        |
| `-CollectorVersion <version>`           | Collector version (supervisor mode only)                         |
| `-SupervisorMsi <path>`                 | Path to local OpAMP Supervisor MSI file                          |
| `-SupervisorCollectorBaseConfig <path>` | Path to base collector config for supervisor mode                |
| `-SupervisorOpampConfig <path>`         | Path to custom OpAMP supervisor config file                      |
| `-SupervisorOpampAttribute <key=value>` | Add repeatable Supervisor OpAMP non-identifying agent attribute  |
| `-InstrumentIIS`                        | Configure supported IIS pools for tracing (requires Supervisor)  |
| `-RecycleNewIISPools`                   | Allow recycling newly configured running pools                   |
| `-IISScanIntervalMinutes <minutes>`     | Minutes between IIS scans (default: 5)                           |
| `-EnableDynamicIISParsing`              | Enable dynamic IIS log parsing with header-based field detection |
| `-Uninstall`                            | Remove the collector (keeps config)                              |
| `-Uninstall -Purge`                     | Remove the collector and all configuration                       |
| `-Help`                                 | Show help message                                                |

## Installation Locations

### Local Configuration Mode

| Component     | Location                                                       |
|---------------|----------------------------------------------------------------|
| Binary        | `C:\Program Files\OpenTelemetry Collector\otelcol-contrib.exe` |
| Configuration | `C:\ProgramData\OpenTelemetry\Collector\config.yaml`           |
| Service       | `otelcol-contrib` (Windows Service)                            |
| Logs          | Windows Event Log (Application)                                |

### Supervisor Mode

| Component         | Location                                                              |
|-------------------|-----------------------------------------------------------------------|
| Collector Binary  | `C:\Program Files\OpenTelemetry Collector\otelcol-contrib.exe`        |
| Supervisor Binary | `C:\Program Files\OpenTelemetry OpAMP Supervisor\opampsupervisor.exe` |
| Supervisor Config | `C:\Program Files\OpenTelemetry OpAMP Supervisor\config.yaml`         |
| Collector Config  | `C:\Program Files\OpenTelemetry OpAMP Supervisor\collector.yaml`      |
| Effective Config  | `C:\ProgramData\opampsupervisor\state\effective.yaml`                 |
| Service           | `opampsupervisor` (Windows Service)                                   |
| Logs              | Windows Event Log (Application) - Source: `opampsupervisor`           |

## Service Management

### Local Configuration Mode

```powershell
# Check status
Get-Service otelcol-contrib

# View logs (Event Log)
Get-EventLog -LogName Application -Source otelcol-contrib -Newest 50

# Restart / Stop / Start
Restart-Service otelcol-contrib
Stop-Service otelcol-contrib
Start-Service otelcol-contrib

# Validate config
& "C:\Program Files\OpenTelemetry Collector\otelcol-contrib.exe" validate --config "C:\ProgramData\OpenTelemetry\Collector\config.yaml"
```

### Supervisor Mode

```powershell
# Check status
Get-Service opampsupervisor

# View logs
Get-EventLog -LogName Application -Source opampsupervisor -Newest 50 | Format-List

# Restart / Stop / Start
Restart-Service opampsupervisor
Stop-Service opampsupervisor
Start-Service opampsupervisor

# Check collector process (managed by supervisor)
Get-Process otelcol-contrib -ErrorAction SilentlyContinue
```

### Viewing Configuration Files (Supervisor Mode)

```powershell
# View effective config (actual config after merge with Fleet Management)
Get-Content "C:\ProgramData\opampsupervisor\state\effective.yaml"
```

## Uninstall

Remove the collector while keeping configuration and logs (script is downloaded from GitHub and run):

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; & $f -Uninstall
```

Remove the collector and all data:

```powershell
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; & $f -Uninstall -Purge
```

> **Note:** For regular mode, uninstall uses the Windows MSI uninstaller. You can also uninstall manually via **Windows Settings > Apps > "OpenTelemetry Collector"**.

When IIS tracing is installed, uninstall disables the scheduled task and removes IIS settings owned by the installer before removing its files. If IIS cleanup fails, the task stays disabled and the helper and state remain available for retry. If a running worker still holds instrumentation files open, wait for it to exit and run uninstall again.

## Configuration Behavior

| Scenario        | Action                            |
|-----------------|-----------------------------------|
| Fresh install   | Creates default empty config      |
| Config exists   | Preserves existing config         |
| With `-Config`  | Uses provided config              |
| Auto-upgrade    | Preserves existing config         |
| Supervisor mode | Config managed remotely via OpAMP |

## Troubleshooting

### Service Fails to Start

If the installer reports that the service failed to start, it will print recent errors from the Application Event Log. You can also run:

```powershell
Get-EventLog -LogName Application -Source otelcol-contrib -Newest 20
```

Common causes:

- **IIS receiver in config but IIS not installed:** Remove the `iis` receiver (and its use in pipelines) from your config if the machine does not have the IIS role, or install the Web Server (IIS) role.
- **`file_storage` extension but storage directory missing:** Your config references `file_storage` but the storage directory does not exist. Re-run the installer with `-EnableDynamicIISParsing` to create `C:\ProgramData\OpenTelemetry\Collector\storage` automatically. The installer will detect and report this error specifically if the service fails to start.
- **Invalid config:** Run: `& "C:\Program Files\OpenTelemetry Collector\otelcol-contrib.exe" validate --config "C:\ProgramData\OpenTelemetry\Collector\config.yaml"`
- **Missing env var:** Ensure `CORALOGIX_PRIVATE_KEY` is set for the service (the installer sets it; if you reconfigure manually, set it in the service’s environment).

### SSL/TLS Connection Error (Windows Server 2016 and older)

If you encounter "The request was aborted: Could not create SSL/TLS secure channel" when running the installation script, your system may be defaulting to TLS 1.0. GitHub requires TLS 1.2.

**Optional fix for affected versions:** On Windows Server 2016, Windows Server 2012 R2, or older Windows 10, enable TLS 1.2 before downloading:

```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Config 'C:\path\to\config.yaml'
```

### Script Execution Policy

If you get execution policy errors:

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

Or run with bypass:

```powershell
powershell -ExecutionPolicy Bypass -Command { $u='https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.ps1'; $f="$env:TEMP\coralogix-otel-collector.ps1"; Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing; $env:CORALOGIX_PRIVATE_KEY='<your-private-key>'; & $f -Config 'C:\otel\config.yaml' }
```

### Process Not Found

If `Get-Process otelcol-contrib` returns "Cannot find a process":

1. **Check if the service is running:**

   ```powershell
   Get-Service otelcol-contrib
   # or for supervisor mode:
   Get-Service opampsupervisor
   ```

2. **Check why it failed:**

   ```powershell
   # For local configuration mode
   Get-EventLog -LogName Application -Source otelcol-contrib -Newest 20

   # For supervisor mode
   Get-EventLog -LogName Application -Source opampsupervisor -Newest 50 | Format-List
   ```

3. **Try starting the service manually:**

   ```powershell
   Start-Service otelcol-contrib
   Get-Service otelcol-contrib
   ```

### Administrator Privileges

The script requires administrator privileges. Right-click PowerShell and choose **Run as Administrator**, then run the install command again.

## Additional Resources

| Resource                    | Link                                                                                             |
|-----------------------------|--------------------------------------------------------------------------------------------------|
| GitHub Repository           | [telemetry-shippers](https://github.com/coralogix/telemetry-shippers/tree/master/otel-installer) |
| OpenTelemetry Documentation | [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)                              |

## Support

**Need help?**

Our world-class customer success team is available 24/7 to walk you through your setup and answer any questions that may come up.

Feel free to reach out to us **via our in-app chat** or by sending us an email at [support@coralogix.com](mailto:support@coralogix.com).
