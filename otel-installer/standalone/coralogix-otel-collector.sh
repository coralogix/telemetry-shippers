#!/usr/bin/env bash
# shellcheck disable=SC2034,SC1091,SC2015,SC2317,SC2064
#
# Coralogix OpenTelemetry Collector Installer
# Supports Linux and macOS
#
# One-line installation (sudo is handled automatically):
#   CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml
#
# Note: The script will automatically use sudo when needed. You can run it as root or as a regular user.
#
# Options:
#   -v, --version <version>       OTEL Collector version (default: latest from Coralogix Helm chart)
#   -c, --config <path>           Path to custom configuration file (disabled with --supervisor)
#   -s, --supervisor              Install with OpAMP Supervisor mode
#   --disable-package-upgrades    Disable Collector package upgrades in Supervisor mode
#   --memory-limit <MiB>          Total memory in MiB to allocate to the collector (default: 512)
#                                  Config must reference: ${env:OTEL_MEMORY_LIMIT_MIB}
#                                  (ignored in supervisor mode)
#   --listen-interface <ip>       Network interface for receivers to listen on (default: 127.0.0.1)
#                                  Config must reference: ${env:OTEL_LISTEN_INTERFACE}
#                                  (ignored in supervisor mode)
#   --disable-capabilities        Disable Linux capabilities (supervisor mode only)
#                                  In supervisor mode, capabilities are enabled by default
#                                  to support discovery/process metrics from OpAMP configs.
#                                  Use this flag to disable for stricter security.
#                                  (Regular mode: capabilities auto-enabled based on config)
#                                  (Linux only)
#   --supervisor-version <ver>    Supervisor version (supervisor mode only, default: same as --version)
#   --collector-version <ver>     Collector version (supervisor mode only, default: same as --version)
#   --enable-profiling            Also install the eBPF profiler as a systemd service (Linux only,
#                                  regular mode only). The config needs a profiles pipeline.
#   --profiler-version <ver>      eBPF profiler version (default: otel-supervised-ebpf-profiler/CURRENT_COLLECTOR_VERSION)
#   --uninstall                   Uninstall the collector (use --purge to remove all data)
#   --purge                       Remove all data when uninstalling (configuration, state, and logs)
#   -h, --help                    Show this help message
#
# Environment Variables:
#   CORALOGIX_PRIVATE_KEY   Coralogix private key (required)
#   CORALOGIX_DOMAIN        Coralogix domain (required for supervisor mode)
#   CORALOGIX_MACOS_USER_AGENT  Set to "true" to install as user-level LaunchAgent (macOS only)
#                               Default: system-wide LaunchDaemon (requires root)
#

set -euo pipefail

unset VERSION


SCRIPT_NAME="coralogix-otel-collector"
SERVICE_NAME="otelcol-contrib"
BINARY_NAME="otelcol-contrib"
BINARY_PATH_LINUX="/usr/bin/${BINARY_NAME}"

BINARY_PATH_DARWIN="/usr/local/bin/${BINARY_NAME}"
MANAGED_COLLECTOR_PATH="/var/lib/opampsupervisor/${BINARY_NAME}"
SUPERVISOR_COLLECTOR_PATH="$BINARY_PATH_DARWIN"
SUPERVISOR_CAPABILITIES_FILE="/etc/systemd/system/opampsupervisor.service.d/collector-capabilities.conf"
CONFIG_DIR="/etc/otelcol-contrib"
CONFIG_FILE="${CONFIG_DIR}/config.yaml"
LOG_DIR="/var/log/otel-collector"

PROFILER_SERVICE_NAME="coralogix-ebpf-profiler"
PROFILER_BINARY_PATH="/usr/local/bin/otelcol-ebpf-profiler"
PROFILER_CONFIG_FILE="${CONFIG_DIR}/profiler-config.yaml"
PROFILER_UNIT_FILE="/etc/systemd/system/${PROFILER_SERVICE_NAME}.service"
PROFILER_VERSION_URL="https://raw.githubusercontent.com/coralogix/telemetry-shippers/master/otel-supervised-ebpf-profiler/CURRENT_COLLECTOR_VERSION"
PROFILES_FEATURE_GATE="--feature-gates=service.profilesSupport"
# Loaded after the package's EnvironmentFile, so its OTELCOL_OPTIONS wins
COLLECTOR_OPTIONS_ENV_FILE="${CONFIG_DIR}/collector-options.env"
PACKAGE_ENV_FILE="${CONFIG_DIR}/otelcol-contrib.conf"

OTEL_COLLECTOR_RELEASES_BASE_URL="https://github.com/open-telemetry/opentelemetry-collector-releases/releases"
OTEL_SUPERVISOR_RELEASES_BASE_URL="https://github.com/coralogix/opentelemetry-collector-releases/releases"
OTEL_COLLECTOR_CHECKSUMS_FILE="opentelemetry-collector-releases_otelcol-contrib_checksums.txt"
OTEL_SUPERVISOR_CHECKSUMS_FILE="checksums.txt"
OTEL_SUPERVISOR_CORALOGIX_MIN_VERSION="0.146.0"
OTEL_SUPERVISOR_PACKAGE_UPGRADES_MIN_VERSION="0.162.0"
CHART_YAML_URL="https://raw.githubusercontent.com/coralogix/opentelemetry-helm-charts/main/charts/opentelemetry-collector/Chart.yaml"

LAUNCHD_PLIST_DAEMON="/Library/LaunchDaemons/com.coralogix.otelcol.plist"
LAUNCHD_PLIST_AGENT="${HOME}/Library/LaunchAgents/com.coralogix.otelcol.plist"
SUPERVISOR_LAUNCHD_PLIST="/Library/LaunchDaemons/com.coralogix.opampsupervisor.plist"
LAUNCHD_PLIST=""


VERSION="" 
CUSTOM_CONFIG_PATH=""
SUPERVISOR_MODE=false
SUPERVISOR_BASE_CONFIG_PATH=""
OPAMP_ATTRIBUTES=()
UNINSTALL_MODE=false
PURGE=false
MACOS_INSTALL_TYPE="daemon"
SUPERVISOR_VERSION_FLAG=""
COLLECTOR_VERSION_FLAG=""
MEMORY_LIMIT_MIB="${MEMORY_LIMIT_MIB:-512}"
LISTEN_INTERFACE="${LISTEN_INTERFACE:-127.0.0.1}"
USER_SET_MEMORY_LIMIT=false
USER_SET_LISTEN_INTERFACE=false
ENABLE_CAPABILITIES=false
DISABLE_CAPABILITIES_FLAG=false
DISABLE_PACKAGE_UPGRADES=false
ENABLE_PROFILING=false
PROFILER_VERSION=""

if [ "$UID" = "0" ] || [ "$(id -u)" -eq 0 ]; then
    SUDO_CMD=""
else
    SUDO_CMD="sudo"
fi

if [ -t 1 ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m'
else
    RED=''
    GREEN=''
    YELLOW=''
    BLUE=''
    NC=''
fi

log() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $*" >&2
}

error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
    exit 1
}

fail() {
    error "$@"
}

check_port() {
    local port="$1"
    local name="$2"
    
    if command -v lsof >/dev/null 2>&1; then
        if lsof -i ":${port}" -sTCP:LISTEN >/dev/null 2>&1; then
            return 1
        fi
    elif command -v netstat >/dev/null 2>&1; then
        if netstat -tuln 2>/dev/null | grep -q ":${port} "; then
            return 1
        fi
    elif command -v ss >/dev/null 2>&1; then
        if ss -tuln 2>/dev/null | grep -q ":${port} "; then
            return 1
        fi
    fi
    return 0
}

check_ports() {
    local ports_in_use=""
    
    if ! check_port 4317 "OTLP gRPC"; then
        ports_in_use="${ports_in_use}  - Port 4317 (OTLP gRPC)\n"
    fi
    if ! check_port 4318 "OTLP HTTP"; then
        ports_in_use="${ports_in_use}  - Port 4318 (OTLP HTTP)\n"
    fi
    if ! check_port 13133 "Health Check"; then
        ports_in_use="${ports_in_use}  - Port 13133 (Health Check)\n"
    fi
    
    if [ -n "$ports_in_use" ]; then
        echo ""
        warn "The following ports are already in use:"
        echo -e "$ports_in_use"
        echo "This may cause the collector to fail to start."
        echo ""
        echo "Common causes:"
        echo "  - Another collector instance is running (Docker or standalone)"
        echo "  - Another service is using these ports"
        echo ""
        echo "To check what's using a port: lsof -i :PORT"
        echo ""
        
        if [ ! -t 0 ]; then
            fail "Port conflict detected. Stop conflicting services and retry."
        fi
        
        read -p "Continue anyway? [y/N] " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            fail "Installation cancelled due to port conflicts"
        fi
    fi
}

validate_config_env_vars() {
    local config_file="$1"
    
    if [ "$SUPERVISOR_MODE" = true ]; then
        if [ "$USER_SET_MEMORY_LIMIT" = true ] || [ "$USER_SET_LISTEN_INTERFACE" = true ]; then
            warn "Note: --memory-limit and --listen-interface are ignored in supervisor mode"
            warn "Configuration is managed by the OpAMP server"
        fi
        return 0
    fi
    
    if [ ! -f "$config_file" ] || [ ! -r "$config_file" ]; then
        return 0
    fi
    
    if [ "$USER_SET_MEMORY_LIMIT" = true ]; then
        if ! grep -q "OTEL_MEMORY_LIMIT_MIB" "$config_file"; then
            warn "You specified --memory-limit but the config doesn't reference \${env:OTEL_MEMORY_LIMIT_MIB}"
            warn "The --memory-limit flag will have no effect."
            warn "Update your config to use: limit_mib: \${env:OTEL_MEMORY_LIMIT_MIB}"
        fi
    fi
    
    if [ "$USER_SET_LISTEN_INTERFACE" = true ]; then
        if ! grep -q "OTEL_LISTEN_INTERFACE" "$config_file"; then
            warn "You specified --listen-interface but the config doesn't reference \${env:OTEL_LISTEN_INTERFACE}"
            warn "The --listen-interface flag will have no effect."
            warn "Update your config to use: endpoint: \${env:OTEL_LISTEN_INTERFACE}:<port>"
        fi
    fi
}

usage() {
    cat <<EOF
Coralogix OpenTelemetry Collector Installer

Usage:
    $0 [OPTIONS]

Options:
    -v, --version <version>       OTEL Collector version to install
                                  (default: latest from Coralogix Helm chart)
    -c, --config <path>           Path to custom configuration file
                                  (not available with -s/--supervisor)
    -s, --supervisor              Install with OpAMP Supervisor mode
    --disable-package-upgrades     Disable Collector package upgrades in Supervisor mode
                                  (config is managed by the OpAMP server)
    --memory-limit <MiB>          Total memory in MiB to allocate to the collector
                                  Sets OTEL_MEMORY_LIMIT_MIB environment variable
                                  Config must reference: \${env:OTEL_MEMORY_LIMIT_MIB}
                                  (default: 512, ignored in supervisor mode)
    --listen-interface <ip>       Network interface for receivers to listen on
                                  Sets OTEL_LISTEN_INTERFACE environment variable
                                  Config must reference: \${env:OTEL_LISTEN_INTERFACE}
                                  (default: 127.0.0.1 for localhost only,
                                   use 0.0.0.0 for all interfaces)
                                  (ignored in supervisor mode)
    --disable-capabilities        Disable Linux capabilities (supervisor mode only)
                                  In supervisor mode, capabilities are enabled by default
                                  to support discovery/process metrics from OpAMP configs.
                                  Use this flag to disable for stricter security.
                                  (Regular mode: capabilities auto-enabled based on config)
                                  (Linux only)
    --supervisor-version <ver>    Supervisor version (supervisor mode only)
                                  (default: same as --version)
    --collector-version <ver>     Collector version (supervisor mode only)
                                  (default: same as --version)
    --opamp-attribute <key=value> Add a repeatable Supervisor non-identifying agent attribute
    --enable-profiling            Also install the eBPF profiler as a systemd service
                                  (Linux only, not available with -s/--supervisor).
                                  It profiles all host processes and sends profiles to
                                  the collector over OTLP (localhost:4317).
                                  The config needs a profiles pipeline.
    --profiler-version <ver>      eBPF profiler version
                                  (default: otel-supervised-ebpf-profiler/CURRENT_COLLECTOR_VERSION)
    --uninstall                   Uninstall the collector
                                  (use --purge to remove all data)
    --purge                       Remove all data when uninstalling
                                  (must be used with --uninstall)
    -h, --help                    Show this help message

Environment Variables:
    CORALOGIX_PRIVATE_KEY   Coralogix private key (required)
    CORALOGIX_DOMAIN        Coralogix domain (required for supervisor mode)
    CORALOGIX_MACOS_USER_AGENT  Set to "true" to install as user-level LaunchAgent (macOS only)
                                Default: system-wide LaunchDaemon (requires root)

Examples:
    # One-line installation (recommended)
    CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml

    # Install specific version
    CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml -v 0.140.1

    # Install with custom config
    CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml

    # Install with supervisor
    CORALOGIX_DOMAIN="your-domain" CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -s

    # Install with Fleet Management selector attributes
    CORALOGIX_DOMAIN="your-domain" CORALOGIX_PRIVATE_KEY="your-key" $0 -s \\
        --opamp-attribute fleet.test.id=fleet-demo \\
        --opamp-attribute 'deployment.environment=staging blue'

    # Install with supervisor using specific versions
    CORALOGIX_DOMAIN="your-domain" CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -s --supervisor-version 0.140.1 --collector-version 0.140.0

    # Install with external network access (gateway mode - listen on all interfaces)
    CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml --listen-interface 0.0.0.0

    # Install with custom memory limit and external access
    CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml --memory-limit 2048 --listen-interface 0.0.0.0

    # Supervisor mode: capabilities enabled by default (use --disable-capabilities to disable)
    # Regular mode: capabilities auto-enabled based on config (process metrics or discovery)

    # Install as user-level LaunchAgent on macOS (runs at login, logs to user directory)
    CORALOGIX_MACOS_USER_AGENT=true CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml

    # Install with eBPF profiling (config must include a profiles pipeline)
    CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/coralogix-otel-collector.sh)" -- -c /path/to/config.yaml --enable-profiling

    # Uninstall (keep config/logs)
    bash coralogix-otel-collector.sh --uninstall

    # Uninstall and remove all data
    bash coralogix-otel-collector.sh --uninstall --purge
EOF
}

detect_os() {
    case "$(uname)" in
        Linux)
            echo "linux"
            ;;
        Darwin)
            echo "darwin"
            ;;
        *)
            fail "Unsupported OS: $(uname). Only Linux and macOS are supported."
            ;;
    esac
}

detect_arch() {
    local arch
    arch=$(uname -m)
    case "$arch" in
        x86_64)
            echo "amd64"
            ;;
        aarch64|arm64)
            echo "arm64"
            ;;
        *)
            fail "Unsupported architecture: $arch. Only amd64 and arm64 are supported."
            ;;
    esac
}

check_root() {
    if [ "$(id -u)" -eq 0 ]; then
        return 0
    fi
    
    if ! command -v sudo >/dev/null 2>&1; then
        fail "This script requires root privileges. Please run as root or install sudo."
    fi
    
    if sudo -n true 2>/dev/null; then
        return 0
    fi
    
    log "This script requires root privileges. You will be prompted for your password once."
    if ! sudo -v; then
        fail "Unable to obtain sudo privileges. Please ensure you have sudo access."
    fi
}

check_dependencies() {
    local missing=()
    
    for cmd in curl tar; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing+=("$cmd")
        fi
    done
    
    if [ ${#missing[@]} -gt 0 ]; then
        fail "Missing required commands: ${missing[*]}. Please install them first."
    fi
}

fetch_default_version() {
    local chart_yaml
    local version
    
    chart_yaml=$(curl -fsSL "$CHART_YAML_URL" 2>/dev/null || echo "")
    
    if [ -z "$chart_yaml" ]; then
        warn "Unable to fetch Chart.yaml from $CHART_YAML_URL"
        echo ""
        echo "This may be due to network connectivity issues or GitHub being unavailable."
        echo ""
        echo "To proceed, please specify the version manually using the --version flag:"
        echo "  $0 --version 0.XXX.X"
        echo ""
        echo "You can find the latest version at appVersion field in the Chart.yaml file:"
        echo "  https://github.com/coralogix/opentelemetry-helm-charts/blob/main/charts/opentelemetry-collector/Chart.yaml"
        echo ""
        return 1
    fi
    
    version=$(echo "$chart_yaml" | grep -E "^appVersion:" | sed -E 's/^appVersion:[[:space:]]*//' | tr -d '[:space:]' || echo "")
    
    if [ -z "$version" ]; then
        warn "Unable to extract appVersion from Chart.yaml"
        echo ""
        echo "Please specify the version manually using the --version flag:"
        echo "  $0 --version 0.XXX.X"
        echo ""
        echo "You can find the latest version at appVersion field in the Chart.yaml file:"
        echo "  https://github.com/coralogix/opentelemetry-helm-charts/blob/main/charts/opentelemetry-collector/Chart.yaml"
        echo ""
        return 1
    fi
    
    echo "$version"
}

validate_version() {
    local version="$1"
    local release_url="${OTEL_COLLECTOR_RELEASES_BASE_URL}/tag/v${version}"
    local http_code
    
    http_code=$(curl -fsSL -o /dev/null -w "%{http_code}" "$release_url" 2>/dev/null || echo "000")
    
    if [ "$http_code" != "200" ]; then
        warn "Version v${version} not found in OpenTelemetry Collector releases"
        echo ""
        echo "Please verify the version exists at:"
        echo "  ${release_url}"
        echo ""
        echo "You can find available versions at:"
        echo "  ${OTEL_COLLECTOR_RELEASES_BASE_URL}"
        echo ""
        return 1
    fi
    
    return 0
}

version_at_least() {
    local version minimum
    version=${1#v}
    minimum=${2#v}

    awk -v version="$version" -v minimum="$minimum" '
        BEGIN {
            split(version, version_parts, ".")
            split(minimum, minimum_parts, ".")
            max_parts = length(version_parts) > length(minimum_parts) ? length(version_parts) : length(minimum_parts)
            for (i = 1; i <= max_parts; i++) {
                version_component = version_parts[i] + 0
                minimum_component = minimum_parts[i] + 0
                if (version_component > minimum_component) {
                    exit 0
                }
                if (version_component < minimum_component) {
                    exit 1
                }
            }
            exit 0
        }
    '
}

use_coralogix_supervisor_release() {
    version_at_least "$1" "$OTEL_SUPERVISOR_CORALOGIX_MIN_VERSION"
}

get_supervisor_release_url_prefix() {
    local version
    version=${1#v}

    if use_coralogix_supervisor_release "$version"; then
        printf '%s' "${OTEL_SUPERVISOR_RELEASES_BASE_URL}/download/cmd/opampsupervisor/${version}"
    else
        printf '%s' "${OTEL_COLLECTOR_RELEASES_BASE_URL}/download/cmd%2Fopampsupervisor%2Fv${version}"
    fi
}

get_version() {
    local version
    
    if [ -n "$VERSION" ]; then
        version="$VERSION"
    elif version=$(fetch_default_version); then
        :
    else
        fail "Version not specified and unable to fetch default version."
    fi
    
    if ! validate_version "$version"; then
        fail "Invalid version: $version"
    fi
    
    echo "$version"
}

detect_pkg_type() {
    if [ ! -r /etc/os-release ]; then
        fail "Cannot detect Linux distribution. /etc/os-release not found."
    fi
    
    . /etc/os-release
    local base="${ID_LIKE:-$ID}"
    local distro_id="${ID:-}"
    
    case "$base" in
        *debian*|*ubuntu*)
            echo "deb"
            ;;
        *rhel*|*fedora*|*centos*|*amzn*|*rocky*|*almalinux*|*ol*|*suse*)
            echo "rpm"
            ;;
        *)
            case "$distro_id" in
                *sles*|*opensuse*|*suse*|*ol*)
                    echo "rpm"
                    ;;
                *)
                    fail "Unsupported Linux distribution: $base ($distro_id). Only Debian/Ubuntu and RPM-based distros (RHEL, CentOS, Fedora, Amazon Linux, Rocky, AlmaLinux, Oracle Linux, SUSE) are supported."
                    ;;
            esac
            ;;
    esac
}

get_timestamp() {
    date '+%Y%m%d-%H%M%S'
}

verify_checksum() {
    local file="$1"
    local expected_checksum="$2"
    local actual_checksum
    
    if [ ! -f "$file" ]; then
        fail "File not found for checksum verification: $file"
    fi
    
    if command -v sha256sum >/dev/null 2>&1; then
        actual_checksum=$(sha256sum "$file" | awk '{print $1}')
    elif command -v shasum >/dev/null 2>&1; then
        actual_checksum=$(shasum -a 256 "$file" | awk '{print $1}')
    else
        warn "Neither sha256sum nor shasum found - skipping checksum verification"
        return 0
    fi
    
    if [ "$expected_checksum" != "$actual_checksum" ]; then
        fail "Checksum verification failed for $(basename "$file")
Expected: $expected_checksum
Actual:   $actual_checksum
The downloaded file may be corrupted or tampered with."
    fi
    
    log "Checksum verified: $(basename "$file")"
    return 0
}

get_otel_checksum() {
    local version="$1"
    local filename="$2"
    local checksums_url="${OTEL_COLLECTOR_RELEASES_BASE_URL}/download/v${version}/${OTEL_COLLECTOR_CHECKSUMS_FILE}"
    local checksum
    
    checksum=$(curl -fsSL "$checksums_url" 2>/dev/null | grep "  ${filename}$" | awk '{print $1}')
    echo "$checksum"
}

get_supervisor_checksum() {
    local version="$1"
    local filename="$2"
    local checksums_url
    checksums_url="$(get_supervisor_release_url_prefix "$version")/${OTEL_SUPERVISOR_CHECKSUMS_FILE}"
    local checksum
    
    checksum=$(curl -fsSL "$checksums_url" 2>/dev/null | grep "  ${filename}$" | awk '{print $1}')
    echo "$checksum"
}

download() {
    local url="$1"
    local dest="$2"
    local expected_checksum="${3:-}"
    
    log "Downloading: $url"
    if ! curl -fL --progress-bar --retry 3 --retry-delay 2 -o "$dest" "$url"; then
        fail "Failed to download: $url"
    fi
    
    if [ -n "$expected_checksum" ]; then
        verify_checksum "$dest" "$expected_checksum"
    fi
}

is_installed() {
    local os
    os=$(detect_os)
    
    case "$os" in
        linux)
            if [ -f "$BINARY_PATH_LINUX" ]; then
                return 0
            fi
            if [ -f "$SUPERVISOR_COLLECTOR_PATH" ] || $SUDO_CMD test -f "$MANAGED_COLLECTOR_PATH"; then
                return 0
            fi
            ;;
        darwin)
            if [ -f "$BINARY_PATH_DARWIN" ]; then
                return 0
            fi
            if [ -f "/Library/LaunchDaemons/com.coralogix.otelcol.plist" ]; then
                return 0
            fi
            if [ -f "${HOME}/Library/LaunchAgents/com.coralogix.otelcol.plist" ]; then
                return 0
            fi
            ;;
    esac
    return 1
}

get_empty_collector_config() {
    local reports_raw_config="${1:-false}"
    cat <<'EOF'
receivers:
  nop:

exporters:
  nop:

extensions:
  health_check:
    endpoint: 127.0.0.1:13133
EOF

    if [ "$reports_raw_config" = true ]; then
        cat <<'EOF'
  opamp:
    reports_raw_config: true
EOF
    fi

    cat <<'EOF'

service:
  extensions:
    - health_check
  telemetry:
    logs:
      encoding: json
  pipelines:
    traces:
      receivers: [nop]
      exporters: [nop]
    metrics:
      receivers: [nop]
      exporters: [nop]
    logs:
      receivers: [nop]
      exporters: [nop]
EOF
}

create_empty_config() {
    log "Creating empty baseline configuration"
    $SUDO_CMD mkdir -p "$CONFIG_DIR"
    
    get_empty_collector_config | $SUDO_CMD tee "$CONFIG_FILE" >/dev/null
    
    $SUDO_CMD chmod 644 "$CONFIG_FILE"
}

setup_discovery_env_file() {
    local env_file="${CONFIG_DIR}/discovery.env"
    
    if [ -f "$env_file" ]; then
        log "Discovery environment file already exists, preserving: $env_file"
        return 0
    fi
    
    # Check if credentials were provided via environment variables
    local has_creds=false
    if [ -n "${POSTGRES_PASSWORD:-}" ] || [ -n "${MYSQL_PASSWORD:-}" ] || \
       [ -n "${REDIS_PASSWORD:-}" ] || [ -n "${MONGODB_PASSWORD:-}" ] || \
       [ -n "${RABBITMQ_PASSWORD:-}" ] || [ -n "${ELASTICSEARCH_PASSWORD:-}" ]; then
        has_creds=true
    fi
    
    if [ "$has_creds" = true ]; then
        log "Creating discovery credentials file from environment variables"
        
        {
            echo "# Coralogix OpenTelemetry Collector - Service Discovery Credentials"
            echo "# Generated from environment variables during installation"
            echo ""
            
            # PostgreSQL
            if [ -n "${POSTGRES_USER:-}" ] || [ -n "${POSTGRES_PASSWORD:-}" ]; then
                echo "# PostgreSQL"
                [ -n "${POSTGRES_USER:-}" ] && echo "POSTGRES_USER=${POSTGRES_USER}"
                [ -n "${POSTGRES_PASSWORD:-}" ] && echo "POSTGRES_PASSWORD=${POSTGRES_PASSWORD}"
                [ -n "${POSTGRES_DB:-}" ] && echo "POSTGRES_DB=${POSTGRES_DB}" || echo "POSTGRES_DB=postgres"
                echo ""
            fi
            
            # MySQL
            if [ -n "${MYSQL_USER:-}" ] || [ -n "${MYSQL_PASSWORD:-}" ]; then
                echo "# MySQL"
                [ -n "${MYSQL_USER:-}" ] && echo "MYSQL_USER=${MYSQL_USER}"
                [ -n "${MYSQL_PASSWORD:-}" ] && echo "MYSQL_PASSWORD=${MYSQL_PASSWORD}"
                echo ""
            fi
            
            # Redis
            if [ -n "${REDIS_PASSWORD:-}" ]; then
                echo "# Redis"
                echo "REDIS_PASSWORD=${REDIS_PASSWORD}"
                echo ""
            fi
            
            # MongoDB
            if [ -n "${MONGODB_USER:-}" ] || [ -n "${MONGODB_PASSWORD:-}" ]; then
                echo "# MongoDB"
                [ -n "${MONGODB_USER:-}" ] && echo "MONGODB_USER=${MONGODB_USER}"
                [ -n "${MONGODB_PASSWORD:-}" ] && echo "MONGODB_PASSWORD=${MONGODB_PASSWORD}"
                echo ""
            fi
            
            # RabbitMQ
            if [ -n "${RABBITMQ_USER:-}" ] || [ -n "${RABBITMQ_PASSWORD:-}" ]; then
                echo "# RabbitMQ"
                [ -n "${RABBITMQ_USER:-}" ] && echo "RABBITMQ_USER=${RABBITMQ_USER}"
                [ -n "${RABBITMQ_PASSWORD:-}" ] && echo "RABBITMQ_PASSWORD=${RABBITMQ_PASSWORD}"
                echo ""
            fi
            
            # Elasticsearch
            if [ -n "${ELASTICSEARCH_USER:-}" ] || [ -n "${ELASTICSEARCH_PASSWORD:-}" ]; then
                echo "# Elasticsearch"
                [ -n "${ELASTICSEARCH_USER:-}" ] && echo "ELASTICSEARCH_USER=${ELASTICSEARCH_USER}"
                [ -n "${ELASTICSEARCH_PASSWORD:-}" ] && echo "ELASTICSEARCH_PASSWORD=${ELASTICSEARCH_PASSWORD}"
                echo ""
            fi
        } | $SUDO_CMD tee "$env_file" >/dev/null
    else
        log "Creating discovery credentials template: $env_file"
        
        $SUDO_CMD tee "$env_file" >/dev/null <<'ENV_EOF'
# Coralogix OpenTelemetry Collector - Service Discovery Credentials
#
# The collector's discovery feature (if enabled) will automatically detect
# services running on this host. For services requiring authentication,
# uncomment and set the credentials below.
#
# After editing, restart the collector:
#   sudo systemctl restart otelcol-contrib
#
# Services without authentication (NGINX, Apache, Memcached, Kafka)
# will start automatically without requiring credentials.
#
# You can also set these as environment variables before running the installer:
#   export POSTGRES_PASSWORD="your_password"
#   export MYSQL_PASSWORD="your_password"
#   bash coralogix-otel-collector.sh

# PostgreSQL
#POSTGRES_USER=postgres
#POSTGRES_PASSWORD=
#POSTGRES_DB=postgres

# MySQL
#MYSQL_USER=root
#MYSQL_PASSWORD=

# Redis
#REDIS_PASSWORD=

# MongoDB
#MONGODB_USER=admin
#MONGODB_PASSWORD=

# RabbitMQ
#RABBITMQ_USER=guest
#RABBITMQ_PASSWORD=guest

# Elasticsearch
#ELASTICSEARCH_USER=
#ELASTICSEARCH_PASSWORD=
ENV_EOF
    fi

    $SUDO_CMD chmod 600 "$env_file" || warn "Failed to set permissions on $env_file"
    
    if id "${SERVICE_NAME}" >/dev/null 2>&1; then
        $SUDO_CMD chown "${SERVICE_NAME}:${SERVICE_NAME}" "$env_file" 2>/dev/null || true
    fi
    
    return 0
}

config_has_discovery() {
    local config_file="$1"
    [ -f "$config_file" ] || return 1
    # Check for host_observer extension (required for discovery)
    # Check for receiver_creator (any instance name, e.g., receiver_creator, receiver_creator/discovery, receiver_creator/default)
    # The combination of both indicates discovery is enabled
    grep -q "host_observer" "$config_file" 2>/dev/null && \
    grep -q "receiver_creator" "$config_file" 2>/dev/null
}

config_has_process_metrics() {
    local config_file="$1"
    [ -f "$config_file" ] || return 1
    # Charts name the receiver `host_metrics`; older configs use `hostmetrics`.
    grep -Eq "host_?metrics" "$config_file" 2>/dev/null && \
    grep -q "process:" "$config_file" 2>/dev/null || \
    grep -q "process.*enabled.*true" "$config_file" 2>/dev/null
}

show_discovery_instructions() {
    local config_file="${1:-$CONFIG_FILE}"
    local is_supervisor="${2:-false}"
    
    # For supervisor mode, always show instructions (capabilities enabled by default, discovery can be added later)
    # For regular mode, only show if discovery is enabled
    if [ "$is_supervisor" != true ]; then
        if ! config_has_discovery "$config_file"; then
            return 0
        fi
    fi
    
    echo ""
    if [ "$is_supervisor" = true ]; then
        warn "Service discovery can be enabled via OpAMP server (Fleet Manager)"
        echo "  Capabilities are already enabled, so discovery will work automatically when added"
        echo "  Some services (PostgreSQL, MySQL, MongoDB, Redis) require credentials to collect metrics"
    else
        warn "Service discovery is enabled in your configuration"
        echo "  Some services (PostgreSQL, MySQL, MongoDB, Redis) require credentials to collect metrics"
        echo "  Authentication errors are EXPECTED until credentials are configured"
    fi
    echo ""
    
    if [ "$is_supervisor" = true ]; then
        echo "  To configure credentials: sudo nano /etc/opampsupervisor/opampsupervisor.conf"
        echo "  Then restart: sudo systemctl restart opampsupervisor"
    else
        echo "  To configure credentials: sudo nano ${CONFIG_DIR}/discovery.env"
        echo "  Or set environment variables before installation: export POSTGRES_PASSWORD=\"your_password\""
        echo "  Then restart: sudo systemctl restart ${SERVICE_NAME}"
    fi
    
    echo ""
    if [ "$is_supervisor" = true ]; then
        echo "  Check discovered services: journalctl -u opampsupervisor | grep 'starting receiver'"
        echo "  Check auth errors: journalctl -u opampsupervisor | grep -E '(password|authentication)'"
    else
        echo "  Check discovered services: journalctl -u ${SERVICE_NAME} | grep 'starting receiver'"
        echo "  Check auth errors: journalctl -u ${SERVICE_NAME} | grep -E '(password|authentication)'"
    fi
}

create_installation_summary() {
    local summary_file="$1"
    local mode="$2"
    local os="$3"
    shift 3
    local extra_info="$*"
    
    local install_date
    install_date=$(date '+%Y-%m-%d %H:%M:%S')
    
    {
        echo "═══════════════════════════════════════════════════════════"
        echo "  Coralogix OpenTelemetry Collector - Installation Summary"
        echo "═══════════════════════════════════════════════════════════"
        echo ""
        echo "Installation Date: $install_date"
        echo "Installation Mode: $mode"
        echo ""
        
        if [ "$mode" = "supervisor" ]; then
            echo "Supervisor Service: opampsupervisor"
            echo "Collector Binary: $SUPERVISOR_COLLECTOR_PATH"
            echo "Supervisor Config: /etc/opampsupervisor/config.yaml"
            echo "Collector Config: /etc/opampsupervisor/collector.yaml"
            echo "Effective Config: /var/lib/opampsupervisor/effective.yaml"
            echo "Credentials Config: /etc/opampsupervisor/opampsupervisor.conf"
            echo ""
            echo "$extra_info"
            echo ""
            if [ "$os" = "linux" ]; then
                echo "═══════════════════════════════════════════════════════════"
                echo "  Linux Capabilities"
                echo "═══════════════════════════════════════════════════════════"
                echo ""
                # Check if capabilities are actually set
                local caps_enabled=false
                local caps_check=(getcap "$SUPERVISOR_COLLECTOR_PATH")
                if [ "$SUPERVISOR_COLLECTOR_PATH" = "$MANAGED_COLLECTOR_PATH" ]; then
                    caps_check=(systemctl show -p AmbientCapabilities opampsupervisor)
                fi
                if "${caps_check[@]}" 2>/dev/null | grep -qi 'cap_sys_ptrace'; then
                    caps_enabled=true
                fi
                
                if [ "$caps_enabled" = true ]; then
                    echo "✓ Linux capabilities are ENABLED"
                else
                    echo "Linux capabilities status: Not detected (may require manual verification)"
                fi
                echo ""
                echo "Capabilities allow service discovery and process metrics to work"
                echo "automatically when added via OpAMP server, without requiring"
                echo "additional configuration or restarts."
                echo ""
                echo "Capabilities enabled:"
                echo "  - CAP_SYS_PTRACE (for process identification)"
                echo "  - CAP_DAC_READ_SEARCH (for reading process information)"
                echo ""
                echo "To verify capabilities:"
                echo "  ${caps_check[*]}"
                echo ""
                echo "To disable capabilities (not recommended):"
                echo "  Reinstall with: --disable-capabilities flag"
                echo ""
            fi
        else
            echo "Service: ${SERVICE_NAME}"
            echo "Binary: ${BINARY_PATH}"
            echo "Config: ${CONFIG_FILE}"
            if [ "$os" = "linux" ]; then
                echo "Discovery Credentials: ${CONFIG_DIR}/discovery.env"
            fi
            echo ""
            echo "$extra_info"
        fi
        
        echo ""
        echo "═══════════════════════════════════════════════════════════"
        echo "  Service Discovery Status"
        echo "═══════════════════════════════════════════════════════════"
        echo ""
        
        if [ "$mode" = "supervisor" ]; then
            # For supervisor mode, always show instructions (capabilities enabled by default, discovery can be added later)
            # Check if discovery is currently enabled (just for status message)
            local discovery_currently_enabled=false
            if [ -f "/var/lib/opampsupervisor/effective.yaml" ]; then
                if config_has_discovery "/var/lib/opampsupervisor/effective.yaml"; then
                    discovery_currently_enabled=true
                fi
            fi
            
            if [ "$discovery_currently_enabled" = true ]; then
                echo "✓ Service discovery is ENABLED (added via OpAMP server)"
            else
                echo "Service discovery is NOT enabled by default"
                echo ""
                echo "Discovery can be enabled later via OpAMP server (Fleet Manager)."
                echo "When enabled, it will work automatically without requiring"
                echo "additional configuration or restarts (capabilities are already set)."
            fi
            echo ""
            echo "═══════════════════════════════════════════════════════════"
            echo "  Configuring Discovery Credentials"
            echo "═══════════════════════════════════════════════════════════"
            echo ""
            echo "When service discovery is enabled (now or later), some services"
            echo "(PostgreSQL, MySQL, MongoDB, Redis) require credentials to collect metrics."
            echo ""
            echo "To configure credentials:"
            echo "  1. Edit: sudo nano /etc/opampsupervisor/opampsupervisor.conf"
            echo "  2. Add your credentials (e.g., POSTGRES_PASSWORD=your_password)"
            echo "  3. Restart: sudo systemctl restart opampsupervisor"
            echo ""
            echo "Available credential variables:"
            echo "  POSTGRES_USER=postgres"
            echo "  POSTGRES_PASSWORD=your_password"
            echo "  POSTGRES_DB=postgres"
            echo "  MYSQL_USER=root"
            echo "  MYSQL_PASSWORD=your_password"
            echo "  REDIS_PASSWORD=your_password"
            echo "  MONGODB_USER=admin"
            echo "  MONGODB_PASSWORD=your_password"
            echo "  RABBITMQ_USER=guest"
            echo "  RABBITMQ_PASSWORD=guest"
            echo "  ELASTICSEARCH_USER=elastic"
            echo "  ELASTICSEARCH_PASSWORD=your_password"
            echo ""
            echo "Check discovered services (after discovery is enabled):"
            echo "  journalctl -u opampsupervisor | grep 'starting receiver'"
            echo ""
            echo "Check authentication errors:"
            echo "  journalctl -u opampsupervisor | grep -E '(password|authentication)'"
        else
            # Regular mode - only show if discovery is enabled
            discovery_enabled=false
            if config_has_discovery "${CONFIG_FILE}"; then
                discovery_enabled=true
            fi
            
            if [ "$discovery_enabled" = true ]; then
            echo "✓ Service discovery is ENABLED"
            echo ""
            echo "Some services (PostgreSQL, MySQL, MongoDB, Redis) require"
            echo "credentials to collect metrics. Authentication errors are"
            echo "EXPECTED until credentials are configured."
            echo ""
            echo "To configure credentials:"
            if [ "$os" = "linux" ]; then
                echo "  1. Edit: sudo nano ${CONFIG_DIR}/discovery.env"
                echo "  2. Uncomment and set your credentials"
                echo "  3. Restart: sudo systemctl restart ${SERVICE_NAME}"
                echo ""
                echo "Or set environment variables before installation:"
                echo "  export POSTGRES_PASSWORD=\"your_password\""
                echo "  bash coralogix-otel-collector.sh"
                echo ""
                echo "Check discovered services:"
                echo "  journalctl -u ${SERVICE_NAME} | grep 'starting receiver'"
                echo ""
                echo "Check authentication errors:"
                echo "  journalctl -u ${SERVICE_NAME} | grep -E '(password|authentication)'"
            else
                # macOS
                if [ "${MACOS_INSTALL_TYPE:-daemon}" = "agent" ]; then
                    echo "  1. Edit: nano \${HOME}/.otelcol-contrib/discovery.env"
                    echo "  2. Uncomment and set your credentials"
                    echo "  3. Restart the service"
                    echo ""
                    echo "Or set environment variables before installation:"
                    echo "  export POSTGRES_PASSWORD=\"your_password\""
                    echo "  bash coralogix-otel-collector.sh"
                    echo ""
                    echo "Check discovered services:"
                    echo "  tail -f ${LOG_DIR}/otel-collector.log | grep 'starting receiver'"
                    echo ""
                    echo "Check authentication errors:"
                    echo "  tail -f ${LOG_DIR}/otel-collector.log | grep -E '(password|authentication)'"
                else
                    echo "  1. Edit: sudo nano /usr/local/etc/otelcol-contrib/discovery.env"
                    echo "  2. Uncomment and set your credentials"
                    echo "  3. Restart the service"
                    echo ""
                    echo "Or set environment variables before installation:"
                    echo "  export POSTGRES_PASSWORD=\"your_password\""
                    echo "  bash coralogix-otel-collector.sh"
                    echo ""
                    echo "Check discovered services:"
                    echo "  tail -f ${LOG_DIR}/otel-collector.log | grep 'starting receiver'"
                    echo ""
                    echo "Check authentication errors:"
                    echo "  tail -f ${LOG_DIR}/otel-collector.log | grep -E '(password|authentication)'"
                fi
            fi
        else
            echo "Service discovery is not enabled in your configuration"
        fi
        fi
        
        if [ "$DISABLE_CAPABILITIES_FLAG" = true ] && [ "$SUPERVISOR_MODE" = true ] && [ "$os" = "linux" ]; then
            echo ""
            echo "⚠️  WARNING: Linux capabilities are DISABLED in supervisor mode"
            echo "   Service discovery and process metrics from OpAMP configs may not work correctly"
        fi
        
        echo ""
        echo "═══════════════════════════════════════════════════════════"
        echo "  Useful Commands"
        echo "═══════════════════════════════════════════════════════════"
        echo ""
        
        if [ "$mode" = "supervisor" ]; then
            echo "Service Management:"
            echo "  systemctl status opampsupervisor"
            echo "  systemctl restart opampsupervisor"
            echo "  systemctl stop opampsupervisor"
            echo "  systemctl start opampsupervisor"
            echo ""
            echo "View Logs:"
            echo "  journalctl -u opampsupervisor -f"
            echo "  tail -f /var/log/opampsupervisor/opampsupervisor.log"
            echo ""
            echo "View Configurations:"
            echo "  cat /etc/opampsupervisor/config.yaml"
            echo "  cat /etc/opampsupervisor/collector.yaml"
            echo "  cat /var/lib/opampsupervisor/effective.yaml"
            echo "  cat /etc/opampsupervisor/opampsupervisor.conf"
        else
            if [ "$os" = "linux" ]; then
                echo "Service Management:"
                echo "  systemctl status ${SERVICE_NAME}"
                echo "  systemctl restart ${SERVICE_NAME}"
                echo "  systemctl stop ${SERVICE_NAME}"
                echo "  systemctl start ${SERVICE_NAME}"
                echo ""
                echo "View Logs:"
                echo "  journalctl -u ${SERVICE_NAME} -f"
                echo ""
                echo "View Configuration:"
                echo "  cat ${CONFIG_FILE}"
                # Check discovery status again (variable may not be set if we're in supervisor mode)
                if [ "$mode" != "supervisor" ] && config_has_discovery "${CONFIG_FILE}"; then
                    echo "  cat ${CONFIG_DIR}/discovery.env"
                fi
            else
                if [ "${MACOS_INSTALL_TYPE:-daemon}" = "agent" ]; then
                    echo "Service Management (LaunchAgent - user-level):"
                    echo "  launchctl list | grep otelcol"
                    echo "  launchctl bootout gui/\$(id -u) ${LAUNCHD_PLIST_AGENT}"
                    echo "  launchctl bootstrap gui/\$(id -u) ${LAUNCHD_PLIST_AGENT}"
                    echo ""
                    echo "View Logs:"
                    echo "  tail -f ${LOG_DIR}/otel-collector.log"
                else
                    echo "Service Management (LaunchDaemon - system-wide):"
                    echo "  sudo launchctl list | grep otelcol"
                    echo "  sudo launchctl bootout system ${LAUNCHD_PLIST_DAEMON}"
                    echo "  sudo launchctl bootstrap system ${LAUNCHD_PLIST_DAEMON}"
                    echo ""
                    echo "View Logs:"
                    echo "  tail -f ${LOG_DIR}/otel-collector.log"
                fi
                echo ""
                echo "View Configuration:"
                echo "  cat ${CONFIG_FILE}"
            fi
        fi
        
        echo ""
        echo "═══════════════════════════════════════════════════════════"
        echo ""
        echo "View this summary later:"
        echo "  cat $summary_file"
        echo ""
    } | $SUDO_CMD tee "$summary_file" >/dev/null
    
    $SUDO_CMD chmod 644 "$summary_file" || true
    
    if [ "$mode" = "supervisor" ]; then
        if id opampsupervisor >/dev/null 2>&1; then
            $SUDO_CMD chown opampsupervisor:opampsupervisor "$summary_file" 2>/dev/null || true
        fi
    else
        if id "${SERVICE_NAME}" >/dev/null 2>&1; then
            $SUDO_CMD chown "${SERVICE_NAME}:${SERVICE_NAME}" "$summary_file" 2>/dev/null || true
        fi
    fi
}

install_collector_linux() {
    local version="$1"
    local arch="$2"
    local pkg_type="$3"
    
    local pkg_name
    local pkg_url
    case "$pkg_type" in
        deb)
            pkg_name="${BINARY_NAME}_${version}_linux_${arch}.deb"
            ;;
        rpm)
            pkg_name="${BINARY_NAME}_${version}_linux_${arch}.rpm"
            ;;
        *)
            fail "Unsupported package type: $pkg_type"
            ;;
    esac
    
    pkg_url="${OTEL_COLLECTOR_RELEASES_BASE_URL}/download/v${version}/${pkg_name}"
    
    log "Downloading OpenTelemetry Collector ${version} (${pkg_type})..."
    local checksum
    checksum=$(get_otel_checksum "$version" "$pkg_name")
    if [ -n "$checksum" ]; then
        download "$pkg_url" "$pkg_name" "$checksum"
    else
        log "Checksum not available - downloading without verification"
        download "$pkg_url" "$pkg_name"
    fi
    
    log "Installing OpenTelemetry Collector package..."
    if [ "$pkg_type" = "deb" ]; then
        $SUDO_CMD dpkg -i "$pkg_name" || $SUDO_CMD apt-get install -f -y || fail "Failed to install deb package"
    else
        if command -v zypper >/dev/null 2>&1; then
            $SUDO_CMD zypper --non-interactive --no-gpg-checks install "$pkg_name" || fail "Failed to install package via zypper"
        elif command -v dnf >/dev/null 2>&1; then
            $SUDO_CMD dnf install -y "$pkg_name" || fail "Failed to install package via dnf"
        elif command -v yum >/dev/null 2>&1; then
            $SUDO_CMD yum install -y "$pkg_name" || fail "Failed to install package via yum"
        else
            $SUDO_CMD rpm -U --replacepkgs "$pkg_name" || fail "Failed to install/upgrade package via rpm. Please install dependencies manually."
        fi
    fi
    
    if [ ! -x "$BINARY_PATH_LINUX" ]; then
        fail "Binary not found at expected location after installation: $BINARY_PATH_LINUX"
    fi
    
    if ! "$BINARY_PATH_LINUX" --version >/dev/null 2>&1; then
        fail "Installation verification failed: The binary at $BINARY_PATH_LINUX exists but cannot be executed."
    fi
    
    if getent group systemd-journal >/dev/null 2>&1; then
        if id otelcol-contrib >/dev/null 2>&1; then
            log "Adding otelcol-contrib user to systemd-journal group for journald log access"
            $SUDO_CMD usermod -a -G systemd-journal otelcol-contrib || warn "Failed to add user to systemd-journal group"
        fi
    fi
    
    log "Collector installed successfully: $($BINARY_PATH_LINUX --version)"
}

configure_process_metrics_permissions() {
    local binary_path="$1"
    local reason="${2:-process metrics}"
    
    if ! command -v setcap >/dev/null 2>&1; then
        warn "setcap not found. $reason may not work correctly."
        warn "Install libcap2-bin (Debian/Ubuntu) or libcap (RHEL/CentOS) to enable $reason."
        return 1
    fi
    
    log "Configuring Linux capabilities..."
    
    # CAP_SYS_PTRACE: Required to read /proc/[pid]/io for other users' processes
    #                 Also required by host_observer to map network connections to PIDs
    # CAP_DAC_READ_SEARCH: Required to bypass file read permission checks
    #                      Also required by host_observer to read /proc/[pid]/cmdline
    # +ep: Effective and Permitted (not Inherited, for security)
    if $SUDO_CMD setcap cap_sys_ptrace,cap_dac_read_search=+ep "$binary_path" 2>/dev/null; then
        log "Linux capabilities configured successfully"
        warn "Capabilities enabled: grants CAP_SYS_PTRACE and CAP_DAC_READ_SEARCH for service discovery and process metrics"
        warn "Disable capabilities by disabling process metrics or service discovery in your configuration"
        return 0
    else
        warn "Failed to set Linux capabilities on $binary_path"
        if [ "$reason" = "process metrics" ]; then
            warn "Process metrics will only monitor processes owned by otelcol-contrib user"
            warn "To enable full process metrics, run: sudo setcap cap_sys_ptrace,cap_dac_read_search=+ep $binary_path"
        elif [ "$reason" = "service discovery" ]; then
            warn "Service discovery may not be able to identify processes (command/process_name fields may be empty)"
            warn "To enable service discovery, run: sudo setcap cap_sys_ptrace,cap_dac_read_search=+ep $binary_path"
        fi
        return 1
    fi
}

install_collector_darwin() {
    local version="$1"
    local arch="$2"
    
    local darwin_arch
    case "$arch" in
        amd64) darwin_arch="darwin_amd64" ;;
        arm64) darwin_arch="darwin_arm64" ;;
    esac
    
    local tar_name="${BINARY_NAME}_${version}_${darwin_arch}.tar.gz"
    local tar_url="${OTEL_COLLECTOR_RELEASES_BASE_URL}/download/v${version}/${tar_name}"
    
    local checksum
    checksum=$(get_otel_checksum "$version" "$tar_name")
    if [ -n "$checksum" ]; then
        download "$tar_url" "$tar_name" "$checksum"
    else
        log "Checksum not available - downloading without verification"
        download "$tar_url" "$tar_name"
    fi
    
    log "Extracting collector..."
    tar -xzf "$tar_name" || fail "Failed to extract $tar_name"
    
    if [ ! -x "./${BINARY_NAME}" ]; then
        fail "Binary ${BINARY_NAME} not found in archive"
    fi
    
    log "Installing binary to $BINARY_PATH_DARWIN"
    $SUDO_CMD install -m 0755 "./${BINARY_NAME}" "$BINARY_PATH_DARWIN" || fail "Failed to install binary to $BINARY_PATH_DARWIN"
    
    if ! "$BINARY_PATH_DARWIN" --version >/dev/null 2>&1; then
        fail "Installation verification failed: The binary at $BINARY_PATH_DARWIN exists but cannot be executed."
    fi
    
    log "Collector installed successfully: $($BINARY_PATH_DARWIN --version)"
}


create_launchd_service() {
    local install_type="${MACOS_INSTALL_TYPE:-daemon}"
    local plist_path="$LAUNCHD_PLIST"
    local plist_label="com.coralogix.otelcol"
    
    if [ "$install_type" = "agent" ]; then
        log "Creating user-level LaunchAgent"
        mkdir -p "$(dirname "$plist_path")"
    else
        log "Creating system-wide LaunchDaemon"
    fi
    
    local env_vars="        <key>CORALOGIX_PRIVATE_KEY</key>
        <string>${CORALOGIX_PRIVATE_KEY}</string>
        <key>OTEL_MEMORY_LIMIT_MIB</key>
        <string>${MEMORY_LIMIT_MIB}</string>
        <key>OTEL_LISTEN_INTERFACE</key>
        <string>${LISTEN_INTERFACE}</string>"
    
    if [ -n "${CORALOGIX_DOMAIN:-}" ]; then
        env_vars="${env_vars}
        <key>CORALOGIX_DOMAIN</key>
        <string>${CORALOGIX_DOMAIN}</string>"
    fi

    local temp_plist
    temp_plist="$(mktemp)"
    cat > "$temp_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${plist_label}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${BINARY_PATH}</string>
        <string>--config</string>
        <string>${CONFIG_FILE}</string>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
${env_vars}
    </dict>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>${LOG_DIR}/otel-collector.log</string>
    <key>StandardErrorPath</key>
    <string>${LOG_DIR}/otel-collector.log</string>
</dict>
</plist>
EOF
    
    # Install plist with correct permissions (644, owned by root:wheel for daemon)
    if [ "$install_type" = "agent" ]; then
        install -m 0644 "$temp_plist" "$plist_path"
    else
        $SUDO_CMD install -m 0644 "$temp_plist" "$plist_path"
    fi
    
    # Cleanup temp file
    rm -f "$temp_plist"
}

install_supervisor() {
    local supervisor_ver="$1"
    local collector_ver="$2"
    local arch="$3"
    local accepts_packages="$4"
    if [ "$(detect_os)" = "darwin" ]; then
        local name="opampsupervisor_${supervisor_ver}_darwin_${arch}"
        local checksum
        install_collector_darwin "$collector_ver" "$arch"
        checksum=$(get_supervisor_checksum "$supervisor_ver" "$name")
        download "$(get_supervisor_release_url_prefix "$supervisor_ver")/${name}" "$name" "$checksum"
        $SUDO_CMD install -m 0755 "$name" /usr/local/bin/opampsupervisor
        $SUDO_CMD mkdir -p /etc/opampsupervisor /var/lib/opampsupervisor /var/log/opampsupervisor
        configure_supervisor "$accepts_packages"
        return
    fi
    local pkg_type
    pkg_type=$(detect_pkg_type)
    
    log "Installing OpenTelemetry Collector binary (required for supervisor)..."
    local tar_name="otelcol-contrib_${collector_ver}_linux_${arch}.tar.gz"
    local tar_url="${OTEL_COLLECTOR_RELEASES_BASE_URL}/download/v${collector_ver}/${tar_name}"
    
    log "Downloading OpenTelemetry Collector ${collector_ver}..."
    local checksum
    checksum=$(get_otel_checksum "$collector_ver" "$tar_name")
    if [ -n "$checksum" ]; then
        download "$tar_url" "$tar_name" "$checksum"
    else
        log "Checksum not available - downloading without verification"
        download "$tar_url" "$tar_name"
    fi
    
    log "Extracting Collector..."
    tar -xzf "$tar_name" >/dev/null 2>&1 || fail "Extraction failed for $tar_name"

    log "Creating required directories for supervisor..."
    $SUDO_CMD mkdir -p /etc/opampsupervisor
    

    local pkg_name
    local pkg_url
    
    case "$pkg_type" in
        deb)
            pkg_name="opampsupervisor_${supervisor_ver}_linux_${arch}.deb"
            ;;
        rpm)
            pkg_name="opampsupervisor_${supervisor_ver}_linux_${arch}.rpm"
            ;;
        *)
            fail "Unsupported package type: $pkg_type"
            ;;
    esac
    
    pkg_url="$(get_supervisor_release_url_prefix "$supervisor_ver")/${pkg_name}"
    
    local supervisor_checksum
    supervisor_checksum=$(get_supervisor_checksum "$supervisor_ver" "$pkg_name")
    if [ -n "$supervisor_checksum" ]; then
        download "$pkg_url" "$pkg_name" "$supervisor_checksum"
    else
        log "Checksum not available - downloading without verification"
        download "$pkg_url" "$pkg_name"
    fi
    
    log "Installing OpAMP Supervisor ${supervisor_ver}..."
    if [ "$pkg_type" = "deb" ]; then
        $SUDO_CMD dpkg -i "$pkg_name" || $SUDO_CMD apt-get install -f -y || fail "Failed to install supervisor deb package"
    else
        if command -v zypper >/dev/null 2>&1; then
            $SUDO_CMD zypper --non-interactive --no-gpg-checks install "$pkg_name" || fail "Failed to install supervisor via zypper"
        elif command -v dnf >/dev/null 2>&1; then
            $SUDO_CMD dnf install -y "$pkg_name" || fail "Failed to install supervisor via dnf"
        elif command -v yum >/dev/null 2>&1; then
            $SUDO_CMD yum install -y "$pkg_name" || fail "Failed to install supervisor via yum"
        else
            $SUDO_CMD rpm -U --replacepkgs "$pkg_name" || fail "Failed to install/upgrade supervisor package via rpm. Please install dependencies manually."
        fi
    fi
    
    if getent group systemd-journal >/dev/null 2>&1; then
        if id opampsupervisor >/dev/null 2>&1; then
            log "Adding opampsupervisor user to systemd-journal group for journald log access"
            $SUDO_CMD usermod -a -G systemd-journal opampsupervisor || warn "Failed to add user to systemd-journal group"
        fi
    fi
    
    $SUDO_CMD systemctl stop opampsupervisor

    # The systemd service sets ownership of its state directory on startup.
    log "Installing Collector binary at $SUPERVISOR_COLLECTOR_PATH..."
    $SUDO_CMD install -D -T -m 0755 ./otelcol-contrib "$SUPERVISOR_COLLECTOR_PATH"

    if [ "$accepts_packages" = true ] && [ "$ENABLE_CAPABILITIES" = true ]; then
        # File capabilities are lost when the Supervisor replaces the Collector.
        $SUDO_CMD install -D -T -m 0644 /dev/stdin "$SUPERVISOR_CAPABILITIES_FILE" <<'EOF'
[Service]
AmbientCapabilities=CAP_SYS_PTRACE CAP_DAC_READ_SEARCH
EOF
    else
        $SUDO_CMD rm -f "$SUPERVISOR_CAPABILITIES_FILE"
        if [ "$ENABLE_CAPABILITIES" = true ]; then
            configure_process_metrics_permissions "$SUPERVISOR_COLLECTOR_PATH" "capabilities" || true
        fi
    fi

    configure_supervisor "$accepts_packages"
    $SUDO_CMD runuser -u opampsupervisor -- "$SUPERVISOR_COLLECTOR_PATH" --version >/dev/null 2>&1 ||
        fail "Could not run the installed Collector at $SUPERVISOR_COLLECTOR_PATH"
}

configure_supervisor() {
    log "Configuring OpAMP Supervisor..."
    local package_capability=""
    if [ "$1" = true ]; then
        package_capability=$'\n  accepts_packages: true'
    fi
    
    local domain="${CORALOGIX_DOMAIN}"
    
    local endpoint_url="https://ingress.${domain}/opamp/v1"

    $SUDO_CMD tee /etc/opampsupervisor/config.yaml >/dev/null <<EOF
server:
  endpoint: "${endpoint_url}"
  headers:
    Authorization: "Bearer \${env:CORALOGIX_PRIVATE_KEY}"
  tls:
    insecure_skip_verify: true

capabilities:
  reports_effective_config: true
  reports_own_metrics: true
  reports_own_logs: true
  reports_own_traces: true
  reports_health: true
  accepts_remote_config: true
  accepts_restart_command: true${package_capability}

agent:
  executable: $SUPERVISOR_COLLECTOR_PATH
  passthrough_logs: true
  config_apply_timeout: 30s
  description:
    non_identifying_attributes:
      service.name: "opentelemetry-collector"
      cx.agent.type: "standalone"
EOF

    local attribute key value
    if [ "${#OPAMP_ATTRIBUTES[@]}" -gt 0 ]; then
        for attribute in "${OPAMP_ATTRIBUTES[@]}"; do
            key="${attribute%%=*}"
            value="${attribute#*=}"
            printf '      %s: %s\n' "$(yaml_quote "$key")" "$(yaml_quote "$value")" | $SUDO_CMD tee -a /etc/opampsupervisor/config.yaml >/dev/null
        done
    fi

    $SUDO_CMD tee -a /etc/opampsupervisor/config.yaml >/dev/null <<EOF
  config_files:
    - /etc/opampsupervisor/collector.yaml
  args: []
  env:
    CORALOGIX_PRIVATE_KEY: "\${env:CORALOGIX_PRIVATE_KEY}"
    OTEL_MEMORY_LIMIT_MIB: "\${env:OTEL_MEMORY_LIMIT_MIB}"
    OTEL_LISTEN_INTERFACE: "\${env:OTEL_LISTEN_INTERFACE}"
    # Discovery credentials
    POSTGRES_USER: "\${env:POSTGRES_USER}"
    POSTGRES_PASSWORD: "\${env:POSTGRES_PASSWORD}"
    POSTGRES_DB: "\${env:POSTGRES_DB}"
    MYSQL_USER: "\${env:MYSQL_USER}"
    MYSQL_PASSWORD: "\${env:MYSQL_PASSWORD}"
    REDIS_PASSWORD: "\${env:REDIS_PASSWORD}"
    MONGODB_USER: "\${env:MONGODB_USER}"
    MONGODB_PASSWORD: "\${env:MONGODB_PASSWORD}"
    RABBITMQ_USER: "\${env:RABBITMQ_USER}"
    RABBITMQ_PASSWORD: "\${env:RABBITMQ_PASSWORD}"
    ELASTICSEARCH_USER: "\${env:ELASTICSEARCH_USER}"
    ELASTICSEARCH_PASSWORD: "\${env:ELASTICSEARCH_PASSWORD}"

storage:
  directory: /var/lib/opampsupervisor/

telemetry:
  logs:
    level: debug
    output_paths:
      - /var/log/opampsupervisor/opampsupervisor.log
EOF
    
    if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
        log "Using custom base config from: $SUPERVISOR_BASE_CONFIG_PATH"
        $SUDO_CMD cp "$SUPERVISOR_BASE_CONFIG_PATH" /etc/opampsupervisor/collector.yaml
        $SUDO_CMD chmod 644 /etc/opampsupervisor/collector.yaml
        log "Base config will be merged with remote configuration from Fleet Manager"
    else
        log "Using default empty base config"
        local reports_raw_config=false
        if version_at_least "$collector_ver" "0.161.0"; then
            reports_raw_config=true
        fi
        get_empty_collector_config "$reports_raw_config" | $SUDO_CMD tee /etc/opampsupervisor/collector.yaml >/dev/null
    fi

    if id opampsupervisor >/dev/null 2>&1; then
        log "Setting ownership for supervisor config directory..."
        $SUDO_CMD chown -R opampsupervisor:opampsupervisor /etc/opampsupervisor
        $SUDO_CMD chmod 755 /etc/opampsupervisor
    fi
    
    if [ -f /etc/opampsupervisor/opampsupervisor.conf ]; then
        $SUDO_CMD sed -i '/CORALOGIX_PRIVATE_KEY/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/OTEL_MEMORY_LIMIT_MIB/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/OTEL_LISTEN_INTERFACE/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/OPAMP_OPTIONS/d' /etc/opampsupervisor/opampsupervisor.conf
        # Clean up discovery credentials (will be re-added with defaults)
        $SUDO_CMD sed -i '/^POSTGRES_/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/^MYSQL_/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/^REDIS_PASSWORD/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/^MONGODB_/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/^RABBITMQ_/d' /etc/opampsupervisor/opampsupervisor.conf
        $SUDO_CMD sed -i '/^ELASTICSEARCH_/d' /etc/opampsupervisor/opampsupervisor.conf
    fi
    {
        echo "CORALOGIX_PRIVATE_KEY=${CORALOGIX_PRIVATE_KEY}"
        echo "OTEL_MEMORY_LIMIT_MIB=${MEMORY_LIMIT_MIB}"
        echo "OTEL_LISTEN_INTERFACE=${LISTEN_INTERFACE}"
        echo "OPAMP_OPTIONS=--config /etc/opampsupervisor/config.yaml"
        # Discovery credentials (use env vars if provided, otherwise empty/defaults)
        echo "POSTGRES_USER=${POSTGRES_USER:-}"
        echo "POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-}"
        echo "POSTGRES_DB=${POSTGRES_DB:-postgres}"
        echo "MYSQL_USER=${MYSQL_USER:-}"
        echo "MYSQL_PASSWORD=${MYSQL_PASSWORD:-}"
        echo "REDIS_PASSWORD=${REDIS_PASSWORD:-}"
        echo "MONGODB_USER=${MONGODB_USER:-}"
        echo "MONGODB_PASSWORD=${MONGODB_PASSWORD:-}"
        echo "RABBITMQ_USER=${RABBITMQ_USER:-guest}"
        echo "RABBITMQ_PASSWORD=${RABBITMQ_PASSWORD:-guest}"
        echo "ELASTICSEARCH_USER=${ELASTICSEARCH_USER:-}"
        echo "ELASTICSEARCH_PASSWORD=${ELASTICSEARCH_PASSWORD:-}"
    } | $SUDO_CMD tee -a /etc/opampsupervisor/opampsupervisor.conf >/dev/null

    if [ "$(detect_os)" = "darwin" ]; then
        local plist="$SUPERVISOR_LAUNCHD_PLIST"
        $SUDO_CMD tee "$plist" >/dev/null <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.coralogix.opampsupervisor</string>
<key>ProgramArguments</key><array><string>/usr/local/bin/opampsupervisor</string><string>--config</string><string>/etc/opampsupervisor/config.yaml</string></array>
<key>EnvironmentVariables</key><dict><key>CORALOGIX_PRIVATE_KEY</key><string>${CORALOGIX_PRIVATE_KEY}</string><key>OTEL_MEMORY_LIMIT_MIB</key><string>${MEMORY_LIMIT_MIB}</string><key>OTEL_LISTEN_INTERFACE</key><string>${LISTEN_INTERFACE}</string></dict>
<key>RunAtLoad</key><true/><key>KeepAlive</key><true/>
<key>StandardOutPath</key><string>/var/log/opampsupervisor/opampsupervisor.log</string><key>StandardErrorPath</key><string>/var/log/opampsupervisor/opampsupervisor.log</string>
</dict></plist>
EOF
        $SUDO_CMD chmod 644 "$plist"
        $SUDO_CMD launchctl bootout system "$plist" 2>/dev/null || true
        $SUDO_CMD launchctl bootstrap system "$plist"
        $SUDO_CMD launchctl print system/com.coralogix.opampsupervisor >/dev/null || fail "Supervisor LaunchDaemon did not start"
        log "Supervisor configured and started"
        return
    fi
    $SUDO_CMD systemctl daemon-reload
    $SUDO_CMD systemctl enable opampsupervisor
    $SUDO_CMD systemctl restart opampsupervisor
    
    log "Supervisor configured and started"
    
    verify_supervisor
}

add_opamp_attribute() {
    local attribute="$1"
    local key value existing

    [[ "$attribute" == *=* ]] || fail "--opamp-attribute must use KEY=VALUE"
    key="${attribute%%=*}"
    value="${attribute#*=}"
    [ -n "$key" ] && [ -n "$value" ] || fail "--opamp-attribute must use non-empty KEY=VALUE"
    [[ "$key" != *$'\n'* && "$key" != *$'\r'* && "$value" != *$'\n'* && "$value" != *$'\r'* ]] || fail "--opamp-attribute keys and values cannot contain newlines"
    case "$key" in service.name|cx.agent.type) fail "--opamp-attribute cannot override built-in attribute: $key" ;; esac
    if [ "${#OPAMP_ATTRIBUTES[@]}" -gt 0 ]; then
        for existing in "${OPAMP_ATTRIBUTES[@]}"; do
            [ "${existing%%=*}" != "$key" ] || fail "--opamp-attribute duplicate key: $key"
        done
    fi
    OPAMP_ATTRIBUTES+=("$attribute")
}

yaml_quote() {
    local value="$1"
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    value="${value//$'\t'/\\t}"
    printf '"%s"' "$value"
}

verify_supervisor() {
    local max_attempts=15
    local attempt=0
    
    log "Verifying supervisor installation..."
    
    while [ $attempt -lt $max_attempts ]; do
        if $SUDO_CMD systemctl is-active --quiet opampsupervisor.service 2>/dev/null; then
            log "Supervisor service is running"
            break
        fi
        sleep 1
        attempt=$((attempt + 1))
    done
    
    if [ $attempt -eq $max_attempts ]; then
        warn "Supervisor service may not be running. Check status with: sudo systemctl status opampsupervisor"
        return 1
    fi
    
    sleep 2
    
    attempt=0
    while [ $attempt -lt $max_attempts ]; do
        if pgrep -f "$SUPERVISOR_COLLECTOR_PATH.*effective.yaml" >/dev/null 2>&1; then
            log "Collector process is running (managed by supervisor)"
            break
        fi
        sleep 1
        attempt=$((attempt + 1))
    done
    
    if [ $attempt -eq $max_attempts ]; then
        warn "Collector process may not be running yet. Supervisor will restart it automatically."
    fi
    
    log "Supervisor verification complete"
}

verify_service() {
    local os="$1"
    local max_attempts=10
    local attempt=0
    
    log "Verifying service is running..."
    
    case "$os" in
        linux)
            while [ $attempt -lt $max_attempts ]; do
                if $SUDO_CMD systemctl is-active --quiet "${SERVICE_NAME}.service" 2>/dev/null; then
                    log "Service is running"
                    return 0
                fi
                sleep 1
                attempt=$((attempt + 1))
            done
            warn "Service may not be running. Check status with: sudo systemctl status ${SERVICE_NAME}"
            ;;
        darwin)
            while [ $attempt -lt $max_attempts ]; do
                if [ "${MACOS_INSTALL_TYPE:-daemon}" = "agent" ]; then
                    if launchctl list 2>/dev/null | grep -q "com.coralogix.otelcol"; then
                        log "Service is running"
                        return 0
                    fi
                else
                    if $SUDO_CMD launchctl list 2>/dev/null | grep -q "com.coralogix.otelcol"; then
                        log "Service is running"
                        return 0
                    fi
                fi
                sleep 1
                attempt=$((attempt + 1))
            done
            if [ "${MACOS_INSTALL_TYPE:-daemon}" = "agent" ]; then
                warn "Service may not be running. Check status with: launchctl list | grep otelcol"
            else
                warn "Service may not be running. Check status with: sudo launchctl list | grep otelcol"
            fi
            ;;
    esac
}

# Uninstall functions
is_supervisor_mode() {
    # Check if opampsupervisor package is installed (most reliable)
    if command -v dpkg >/dev/null 2>&1 && dpkg -s opampsupervisor >/dev/null 2>&1; then
        return 0
    fi
    if command -v rpm >/dev/null 2>&1 && rpm -q opampsupervisor >/dev/null 2>&1; then
        return 0
    fi
    # Fallback: check if supervisor service is active
    if command -v systemctl >/dev/null 2>&1 && systemctl is-active opampsupervisor.service >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

stop_service_linux() {
    if command -v systemctl >/dev/null 2>&1; then
        if is_supervisor_mode; then
            log "Stopping and disabling OpAMP Supervisor service..."
            $SUDO_CMD systemctl stop opampsupervisor.service 2>/dev/null || true
            $SUDO_CMD systemctl disable opampsupervisor.service 2>/dev/null || true
            $SUDO_CMD systemctl daemon-reload
        elif systemctl list-unit-files | grep -q "^${SERVICE_NAME}.service" 2>/dev/null; then
            log "Stopping and disabling service..."
            $SUDO_CMD systemctl stop "${SERVICE_NAME}.service" 2>/dev/null || true
            $SUDO_CMD systemctl disable "${SERVICE_NAME}.service" 2>/dev/null || true
            if [ -f "/etc/systemd/system/${SERVICE_NAME}.service.d/override.conf" ]; then
                log "Removing systemd override file"
                $SUDO_CMD rm -f "/etc/systemd/system/${SERVICE_NAME}.service.d/override.conf"
                $SUDO_CMD rmdir "/etc/systemd/system/${SERVICE_NAME}.service.d" 2>/dev/null || true
            fi
            $SUDO_CMD systemctl daemon-reload
        fi
    fi
}

detect_macos_install_type() {
    if [ -f "$LAUNCHD_PLIST_AGENT" ]; then
        echo "agent"
    elif [ -f "$LAUNCHD_PLIST_DAEMON" ]; then
        echo "daemon"
    else
        if launchctl list 2>/dev/null | grep -q "com.coralogix.otelcol"; then
            echo "agent"
        elif [ -n "$SUDO_CMD" ]; then
            if $SUDO_CMD launchctl print system 2>/dev/null | grep -q "com.coralogix.otelcol"; then
                echo "daemon"
            else
                echo "unknown"
            fi
        else
            if launchctl print system 2>/dev/null | grep -q "com.coralogix.otelcol"; then
                echo "daemon"
            else
                echo "unknown"
            fi
        fi
    fi
}

stop_service_darwin() {
    if [ -f "$SUPERVISOR_LAUNCHD_PLIST" ]; then
        log "Stopping Supervisor LaunchDaemon..."
        $SUDO_CMD launchctl bootout system "$SUPERVISOR_LAUNCHD_PLIST" 2>/dev/null || true
        $SUDO_CMD rm -f "$SUPERVISOR_LAUNCHD_PLIST" /usr/local/bin/opampsupervisor
        return
    fi
    # Stop LaunchAgent (user-level) using modern bootout
    if [ -f "$LAUNCHD_PLIST_AGENT" ]; then
        log "Stopping LaunchAgent..."
        launchctl bootout "gui/$(id -u)" "$LAUNCHD_PLIST_AGENT" 2>/dev/null || true
    fi
    
    # Stop LaunchDaemon (system-wide) using modern bootout
    if [ -f "$LAUNCHD_PLIST_DAEMON" ]; then
        log "Stopping LaunchDaemon..."
        $SUDO_CMD launchctl bootout system "$LAUNCHD_PLIST_DAEMON" 2>/dev/null || true
    fi
}

remove_package_linux() {
    local pkg_type="$1"
    
    case "$pkg_type" in
        deb)
            if $SUDO_CMD dpkg -s opampsupervisor >/dev/null 2>&1; then
                log "Removing OpAMP Supervisor package..."
                $SUDO_CMD dpkg -r opampsupervisor >/dev/null 2>&1 || warn "Failed to remove opampsupervisor package"
            fi
            ;;
        rpm)
            if $SUDO_CMD rpm -q opampsupervisor >/dev/null 2>&1; then
                log "Removing OpAMP Supervisor package..."
                $SUDO_CMD rpm -e opampsupervisor >/dev/null 2>&1 || warn "Failed to remove opampsupervisor package"
            fi
            ;;
    esac
    
    $SUDO_CMD rm -f "$SUPERVISOR_COLLECTOR_PATH" "$MANAGED_COLLECTOR_PATH"
    
    if [ -d "/etc/systemd/system/opampsupervisor.service.d" ]; then
        log "Removing supervisor systemd override directory"
        $SUDO_CMD rm -rf "/etc/systemd/system/opampsupervisor.service.d"
    fi
    
    if [ "$PURGE" = true ]; then
        if [ -d "/etc/opampsupervisor" ]; then
            log "Removing supervisor config: /etc/opampsupervisor"
            $SUDO_CMD rm -rf "/etc/opampsupervisor"
        fi
        if [ -d "/var/log/opampsupervisor" ]; then
            log "Removing supervisor logs: /var/log/opampsupervisor"
            $SUDO_CMD rm -rf "/var/log/opampsupervisor"
        fi
        if [ -d "/var/lib/opampsupervisor" ]; then
            log "Removing supervisor state: /var/lib/opampsupervisor"
            $SUDO_CMD rm -rf "/var/lib/opampsupervisor"
        fi
    fi
    
    case "$pkg_type" in
        deb)
            if $SUDO_CMD dpkg -s "${SERVICE_NAME}" >/dev/null 2>&1; then
                if [ "$PURGE" = true ]; then
                    log "Removing ${SERVICE_NAME} package and configuration (purge)..."
                    $SUDO_CMD apt-get purge -y "${SERVICE_NAME}" >/dev/null 2>&1 || warn "Failed to purge ${SERVICE_NAME} package"
                else
                    log "Removing ${SERVICE_NAME} package (keeping configuration)..."
                    $SUDO_CMD dpkg -r "${SERVICE_NAME}" >/dev/null 2>&1 || warn "Failed to remove ${SERVICE_NAME} package"
                fi
            else
                warn "${SERVICE_NAME} package not installed (dpkg)"
            fi
            ;;
        rpm)
            if $SUDO_CMD rpm -q "${SERVICE_NAME}" >/dev/null 2>&1; then
                log "Removing ${SERVICE_NAME} package..."
                if command -v zypper >/dev/null 2>&1; then
                    $SUDO_CMD zypper --non-interactive remove "${SERVICE_NAME}" >/dev/null 2>&1 || warn "Failed to remove ${SERVICE_NAME} package (zypper)"
                elif command -v dnf >/dev/null 2>&1; then
                    $SUDO_CMD dnf remove -y "${SERVICE_NAME}" >/dev/null 2>&1 || warn "Failed to remove ${SERVICE_NAME} package (dnf)"
                elif command -v yum >/dev/null 2>&1; then
                    $SUDO_CMD yum remove -y "${SERVICE_NAME}" >/dev/null 2>&1 || warn "Failed to remove ${SERVICE_NAME} package (yum)"
                else
                    $SUDO_CMD rpm -e "${SERVICE_NAME}" >/dev/null 2>&1 || warn "Failed to remove ${SERVICE_NAME} package (rpm)"
                fi
            else
                warn "${SERVICE_NAME} package not installed (rpm)"
            fi
            ;;
        *)
            if [ -f "$BINARY_PATH_LINUX" ]; then
                log "Removing binary directly: $BINARY_PATH_LINUX"
                $SUDO_CMD rm -f "$BINARY_PATH_LINUX"
            fi
            ;;
    esac
    
    if [ -f "/usr/local/bin/otelcol-contrib" ]; then
        log "Removing supervisor binary (leftover from supervisor mode): /usr/local/bin/otelcol-contrib"
        $SUDO_CMD rm -f "/usr/local/bin/otelcol-contrib"
    fi
}

remove_binary() {
    local os="$1"
    
    case "$os" in
        linux)
            return 0
            ;;
        darwin)
            if [ -f "$BINARY_PATH_DARWIN" ]; then
                log "Removing binary: $BINARY_PATH_DARWIN"
                $SUDO_CMD rm -f "$BINARY_PATH_DARWIN"
            else
                warn "Binary not found at: $BINARY_PATH_DARWIN"
            fi
            ;;
    esac
}

remove_launchd_plist() {
    if [ -f "$LAUNCHD_PLIST_AGENT" ]; then
        log "Removing LaunchAgent plist: $LAUNCHD_PLIST_AGENT"
        rm -f "$LAUNCHD_PLIST_AGENT"
    fi
    
    if [ -f "$LAUNCHD_PLIST_DAEMON" ]; then
        log "Removing LaunchDaemon plist: $LAUNCHD_PLIST_DAEMON"
        $SUDO_CMD rm -f "$LAUNCHD_PLIST_DAEMON"
    fi
}

purge_data() {
    if [ "$PURGE" = true ]; then
        log "Removing configuration and log directories..."
        
        if [ -d "$CONFIG_DIR" ]; then
            $SUDO_CMD rm -rf "$CONFIG_DIR"
            log "Removed: $CONFIG_DIR"
        fi
        
        if [ -d "$LOG_DIR" ]; then
            $SUDO_CMD rm -rf "$LOG_DIR"
            log "Removed: $LOG_DIR"
        fi
    else
        log "Configuration and logs preserved (use --purge to remove):"
        [ -d "$CONFIG_DIR" ] && log "  $CONFIG_DIR" || true
        [ -d "$LOG_DIR" ] && log "  $LOG_DIR" || true
    fi
}

uninstall_main() {
    local os
    
    log "Coralogix OpenTelemetry Collector Uninstaller"
    log "=============================================="
    
    check_root
    os=$(detect_os)
    log "Detected OS: $os"
    
    case "$os" in
        linux)
            local pkg_type
            remove_profiler_linux
            stop_service_linux
            pkg_type=$(detect_pkg_type)
            remove_package_linux "$pkg_type"
            ;;
        darwin)
            stop_service_darwin
            if [ ! -f "$SUPERVISOR_LAUNCHD_PLIST" ] && [ -f /usr/local/bin/opampsupervisor ]; then
                $SUDO_CMD rm -f /usr/local/bin/opampsupervisor
            fi
            remove_launchd_plist
            remove_binary "$os"
            ;;
    esac
    
    purge_data
    
    cat <<EOF

Uninstall complete!

$(if [ "$PURGE" = true ]; then
    echo "All files, configuration, and logs have been removed."
else
    echo "Binary and service have been removed."
    echo "Configuration and logs have been preserved."
fi)

To reinstall, run the installer script again.

EOF
}

check_profiling_host() {
    local minimum_kernel kernel

    [ "$(uname -s)" = "Linux" ] || fail "--enable-profiling is supported only on Linux"
    command -v systemctl >/dev/null 2>&1 || fail "--enable-profiling requires systemd"
    case "$(uname -m)" in
        x86_64) minimum_kernel="4.19" ;;
        aarch64) minimum_kernel="5.5" ;;
        *) fail "--enable-profiling does not support architecture $(uname -m)" ;;
    esac
    kernel=$(uname -r | cut -d- -f1)
    if ! version_at_least "$kernel" "$minimum_kernel"; then
        fail "--enable-profiling requires kernel ${minimum_kernel} or newer on $(uname -m), found ${kernel}"
    fi
}

config_has_profiles_pipeline() {
    # Matches the bare `profiles` pipeline and named ones such as `profiles/host`
    [ -f "$1" ] && grep -qE '^[[:space:]]*profiles(/[^:[:space:]]+)?:' "$1"
}

get_profiler_version() {
    local version="$PROFILER_VERSION"
    if [ -z "$version" ]; then
        version=$(curl -fsSL "$PROFILER_VERSION_URL" 2>/dev/null | tr -d '[:space:]' || echo "")
    fi
    [ -n "$version" ] || fail "Unable to fetch the eBPF profiler version. Use --profiler-version to specify."
    echo "${version#v}"
}

get_profiler_config() {
    # Receivers listening on 0.0.0.0 are reachable on localhost
    local otlp_host="$LISTEN_INTERFACE"
    [ "$otlp_host" = "0.0.0.0" ] && otlp_host="localhost"

    cat <<EOF
receivers:
  profiling:

processors:
  memory_limiter:
    check_interval: 5s
    limit_percentage: 80
    spike_limit_percentage: 25
  resourcedetection:
    detectors: [env, system, ec2, gcp, azure]
    timeout: 2s
    override: false
    system:
      hostname_sources: [os]
      resource_attributes:
        host.id:
          enabled: true

exporters:
  otlp_grpc/collector:
    endpoint: ${otlp_host}:4317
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
EOF
}

get_profiler_url() {
    echo "${OTEL_COLLECTOR_RELEASES_BASE_URL}/download/v${PROFILER_VERSION}/otelcol-ebpf-profiler_${PROFILER_VERSION}_linux_${1}.tar.gz"
}

install_profiler_linux() {
    local arch="$1"
    local version="$PROFILER_VERSION" url archive checksum

    url=$(get_profiler_url "$arch")
    archive=$(basename "$url")

    log "Installing eBPF profiler ${version}..."
    checksum=$(curl -fsSL "${url}.sha256" 2>/dev/null | awk '{print $1}' || echo "")
    if [ -n "$checksum" ]; then
        download "$url" "$archive" "$checksum"
    else
        log "Checksum not available - downloading without verification"
        download "$url" "$archive"
    fi
    tar -xzf "$archive" otelcol-ebpf-profiler || fail "Failed to extract $archive"
    $SUDO_CMD install -m 0755 otelcol-ebpf-profiler "$PROFILER_BINARY_PATH"

    $SUDO_CMD mkdir -p "$CONFIG_DIR"
    get_profiler_config | $SUDO_CMD tee "$PROFILER_CONFIG_FILE" >/dev/null
    $SUDO_CMD chmod 644 "$PROFILER_CONFIG_FILE"

    # ponytail: runs as root because eBPF needs CAP_SYS_ADMIN/BPF/PERFMON; narrow to capabilities if required
    $SUDO_CMD tee "$PROFILER_UNIT_FILE" >/dev/null <<EOF
[Unit]
Description=Coralogix OpenTelemetry eBPF Profiler
After=network-online.target ${SERVICE_NAME}.service
Wants=network-online.target

[Service]
ExecStart=${PROFILER_BINARY_PATH} --config ${PROFILER_CONFIG_FILE} ${PROFILES_FEATURE_GATE}
User=root
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

    $SUDO_CMD systemctl daemon-reload
    $SUDO_CMD systemctl enable "${PROFILER_SERVICE_NAME}.service"
    $SUDO_CMD systemctl restart "${PROFILER_SERVICE_NAME}.service"

    sleep 5
    if ! systemctl is-active --quiet "${PROFILER_SERVICE_NAME}.service"; then
        $SUDO_CMD journalctl -u "${PROFILER_SERVICE_NAME}" -n 20 --no-pager >&2 || true
        fail "The eBPF profiler is not running. See: journalctl -u ${PROFILER_SERVICE_NAME}"
    fi
    log "eBPF profiler installed: ${PROFILER_SERVICE_NAME}.service"
}

remove_profiler_linux() {
    [ -f "$PROFILER_UNIT_FILE" ] || [ -f "$PROFILER_BINARY_PATH" ] || return 0
    log "Removing eBPF profiler..."
    $SUDO_CMD systemctl stop "${PROFILER_SERVICE_NAME}.service" 2>/dev/null || true
    $SUDO_CMD systemctl disable "${PROFILER_SERVICE_NAME}.service" 2>/dev/null || true
    $SUDO_CMD rm -f "$PROFILER_UNIT_FILE" "$PROFILER_BINARY_PATH"
    $SUDO_CMD systemctl daemon-reload 2>/dev/null || true
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--version)
                VERSION="$2"
                shift 2
                ;;
            -c|--config)
                if [ "$SUPERVISOR_MODE" = true ]; then
                    fail "--config cannot be used with --supervisor. Supervisor mode uses default config and receives configuration from the OpAMP server."
                fi
                CUSTOM_CONFIG_PATH="$2"
                if [ "${CUSTOM_CONFIG_PATH#/}" = "$CUSTOM_CONFIG_PATH" ]; then
                    CUSTOM_CONFIG_PATH="${PWD}/${CUSTOM_CONFIG_PATH}"
                fi
                CUSTOM_CONFIG_PATH=$(cd "$(dirname "$CUSTOM_CONFIG_PATH")" 2>/dev/null && pwd)/$(basename "$CUSTOM_CONFIG_PATH") 2>/dev/null || CUSTOM_CONFIG_PATH="$2"
                shift 2
                ;;
            -s|--supervisor)
                if [ -n "$CUSTOM_CONFIG_PATH" ]; then
                    fail "--supervisor cannot be used with --config. Supervisor mode uses default config and receives configuration from the OpAMP server."
                fi
                SUPERVISOR_MODE=true
                shift
                ;;
            --memory-limit)
                MEMORY_LIMIT_MIB="$2"
                USER_SET_MEMORY_LIMIT=true
                shift 2
                ;;
            --listen-interface)
                LISTEN_INTERFACE="$2"
                USER_SET_LISTEN_INTERFACE=true
                shift 2
                ;;
            --disable-capabilities)
                DISABLE_CAPABILITIES_FLAG=true
                shift
                ;;
            --disable-package-upgrades)
                DISABLE_PACKAGE_UPGRADES=true
                shift
                ;;
            --supervisor-version)
                SUPERVISOR_VERSION_FLAG="$2"
                shift 2
                ;;
            --collector-version)
                COLLECTOR_VERSION_FLAG="$2"
                shift 2
                ;;
            --supervisor-base-config)
                SUPERVISOR_BASE_CONFIG_PATH="$2"
                if [ "${SUPERVISOR_BASE_CONFIG_PATH#/}" = "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
                    SUPERVISOR_BASE_CONFIG_PATH="${PWD}/${SUPERVISOR_BASE_CONFIG_PATH}"
                fi
                SUPERVISOR_BASE_CONFIG_PATH=$(cd "$(dirname "$SUPERVISOR_BASE_CONFIG_PATH")" 2>/dev/null && pwd)/$(basename "$SUPERVISOR_BASE_CONFIG_PATH") 2>/dev/null || SUPERVISOR_BASE_CONFIG_PATH="$2"
                shift 2
                ;;
            --opamp-attribute)
                [ $# -ge 2 ] || fail "--opamp-attribute requires KEY=VALUE"
                add_opamp_attribute "$2"
                shift 2
                ;;
            --enable-profiling)
                ENABLE_PROFILING=true
                shift
                ;;
            --profiler-version)
                [ $# -ge 2 ] || fail "--profiler-version requires a version"
                PROFILER_VERSION="$2"
                shift 2
                ;;
            --uninstall)
                UNINSTALL_MODE=true
                shift
                ;;
            --purge)
                PURGE=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

main() {
    local os
    local arch
    local version
    local workdir
    local timestamp
    
    if [ -t 0 ] && [ ! -f "$0" ]; then
        if ! command -v bash >/dev/null 2>&1; then
            fail "bash is required to run this script"
        fi
    fi
    
    log "Coralogix OpenTelemetry Collector Installer"
    log "============================================"
    
    parse_args "$@"
    
    if [ "$UNINSTALL_MODE" = true ]; then
        uninstall_main
        return 0
    fi
    
    if [ "$PURGE" = true ]; then
        fail "--purge must be used with --uninstall"
    fi
    
    if [ -z "${CORALOGIX_PRIVATE_KEY:-}" ]; then
        fail "CORALOGIX_PRIVATE_KEY is required."
    fi
    
    timestamp=$(get_timestamp)
    workdir="/tmp/${SERVICE_NAME}-install-${timestamp}-$$"
    mkdir -p "$workdir"
    trap "rm -rf '${workdir}'" EXIT INT TERM HUP
    cd "$workdir"
    
    os=$(detect_os)
    arch=$(detect_arch)
    
    case "$os" in
        linux)
            BINARY_PATH="$BINARY_PATH_LINUX"
            ;;
        darwin)
            BINARY_PATH="$BINARY_PATH_DARWIN"
            if [ "${CORALOGIX_MACOS_USER_AGENT:-}" = "true" ]; then
                MACOS_INSTALL_TYPE="agent"
                LAUNCHD_PLIST="$LAUNCHD_PLIST_AGENT"
                LOG_DIR="${HOME}/Library/Logs/otel-collector"
                log "macOS: Installing as user-level LaunchAgent (runs at login)"
            else
                MACOS_INSTALL_TYPE="daemon"
                LAUNCHD_PLIST="$LAUNCHD_PLIST_DAEMON"
                log "macOS: Installing as system-wide LaunchDaemon (runs at boot, requires root)"
            fi
            ;;
    esac
    
    log "Detected OS: $os"
    log "Detected architecture: $arch"
    
    if [ "$SUPERVISOR_MODE" = true ] && [ -n "$CUSTOM_CONFIG_PATH" ]; then
        fail "--config cannot be used with --supervisor. Supervisor mode uses default config and receives configuration from the OpAMP server."
    fi
    
    if [ "$SUPERVISOR_MODE" = true ]; then
        if [ -z "${CORALOGIX_DOMAIN:-}" ]; then
            fail "CORALOGIX_DOMAIN is required for supervisor mode"
        fi
    else
        # --supervisor-version and --collector-version only valid with --supervisor
        if [ -n "$SUPERVISOR_VERSION_FLAG" ]; then
            fail "--supervisor-version can only be used with -s/--supervisor"
        fi
        if [ "$DISABLE_PACKAGE_UPGRADES" = true ]; then
            fail "--disable-package-upgrades can only be used with -s/--supervisor"
        fi
        if [ -n "$COLLECTOR_VERSION_FLAG" ]; then
            fail "--collector-version can only be used with -s/--supervisor"
        fi
        if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
            fail "--supervisor-base-config can only be used with -s/--supervisor"
        fi
        if [ "${#OPAMP_ATTRIBUTES[@]}" -gt 0 ]; then
            fail "--opamp-attribute can only be used with -s/--supervisor"
        fi
    fi
    
    if [ -n "$CUSTOM_CONFIG_PATH" ] && [ ! -f "$CUSTOM_CONFIG_PATH" ]; then
        fail "Config file not found: $CUSTOM_CONFIG_PATH"
    fi

    if [ "$ENABLE_PROFILING" = true ]; then
        [ "$SUPERVISOR_MODE" != true ] || fail "--enable-profiling is not yet supported with --supervisor"
        check_profiling_host
        # Resolve and check the profiler release before installing anything
        PROFILER_VERSION=$(get_profiler_version)
        curl -fsIL -o /dev/null "$(get_profiler_url "$arch")" \
            || fail "eBPF profiler ${PROFILER_VERSION} not found for linux/${arch}. Check --profiler-version."
    elif [ -n "$PROFILER_VERSION" ]; then
        fail "--profiler-version can only be used with --enable-profiling"
    fi
    
    if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
        if [ ! -f "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
            fail "Supervisor base config file not found: $SUPERVISOR_BASE_CONFIG_PATH"
        fi
        
        if grep -vE '^\s*#' "$SUPERVISOR_BASE_CONFIG_PATH" | grep -qE '^\s*opamp:'; then
            fail "Supervisor base config cannot contain 'opamp' extension. The supervisor manages the OpAMP connection.
Remove the 'opamp' extension from your config file: $SUPERVISOR_BASE_CONFIG_PATH"
        fi
        
        log "Using custom base config for supervisor: $SUPERVISOR_BASE_CONFIG_PATH"
    fi
    
    check_root
    check_dependencies
    
    version=$(get_version)
    log "Installing version: $version"
    
    # Auto-detect if this is an upgrade or fresh install
    if is_installed; then
        log "Existing installation detected - will upgrade"
        
        # Prevent mode switching between regular and supervisor
        if command -v systemctl >/dev/null 2>&1; then
            if [ "$SUPERVISOR_MODE" != true ] && { [ -f "$SUPERVISOR_COLLECTOR_PATH" ] || $SUDO_CMD test -f "$MANAGED_COLLECTOR_PATH"; }; then
                fail "Cannot upgrade: Supervisor mode is installed. Please uninstall first, then install regular mode."
            fi
            
            if [ "$SUPERVISOR_MODE" = true ] && [ -f "$BINARY_PATH_LINUX" ]; then
                fail "Cannot upgrade: Regular mode is installed. Please uninstall first, then install supervisor mode."
            fi
        fi
        
        # Skip port checks on upgrade (service is already running)
    else
        log "No existing installation detected - fresh install"
        
        # Check ports only on fresh install
        check_ports
    fi
    
    if [ "$SUPERVISOR_MODE" = true ]; then
        # Auto-enable capabilities for supervisor mode (for discovery support)
        if [ "$DISABLE_CAPABILITIES_FLAG" != true ]; then
            ENABLE_CAPABILITIES=true
            if [ "$os" = "linux" ]; then
                warn "Linux capabilities enabled by default in supervisor mode for service discovery support"
                warn "This allows discovery to work automatically when added via OpAMP server"
                warn "Use --disable-capabilities to disable if not needed"
            fi
        fi
        
        # Compute supervisor and collector versions
        # Both default to VERSION (from --version or Helm chart)
        # --supervisor-version overrides supervisor version only
        # --collector-version overrides collector version only
        local supervisor_ver="${SUPERVISOR_VERSION_FLAG:-$version}"
        local collector_ver="${COLLECTOR_VERSION_FLAG:-$version}"
        
        if [ -n "$COLLECTOR_VERSION_FLAG" ] && [ "$collector_ver" != "$version" ]; then
            log "Validating collector version: $collector_ver"
            if ! validate_version "$collector_ver"; then
                fail "Invalid collector version: $collector_ver"
            fi
        fi
        
        log "Supervisor version: $supervisor_ver"
        log "Collector version: $collector_ver"
        
        local accepts_packages=false
        if [ "$DISABLE_PACKAGE_UPGRADES" != true ] && version_at_least "$supervisor_ver" "$OTEL_SUPERVISOR_PACKAGE_UPGRADES_MIN_VERSION"; then
            accepts_packages=true
            if [ "$os" = "linux" ]; then
                SUPERVISOR_COLLECTOR_PATH="$MANAGED_COLLECTOR_PATH"
            fi
        fi
        install_supervisor "$supervisor_ver" "$collector_ver" "$arch" "$accepts_packages"
        
        # Wait for effective config to be generated (with timeout)
        local max_wait=10
        local wait_count=0
        while [ $wait_count -lt $max_wait ]; do
            if [ -f "/var/lib/opampsupervisor/effective.yaml" ]; then
                log "Effective config generated"
                break
            fi
            sleep 0.5
            wait_count=$((wait_count + 1))
        done
        if [ $wait_count -eq $max_wait ]; then
            warn "Effective config not generated after $max_wait seconds"
        fi
        
        local base_config_note=""
        if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
            base_config_note="Custom Base Config:
  Source: $SUPERVISOR_BASE_CONFIG_PATH
  Installed: /etc/opampsupervisor/collector.yaml
  
The base config is merged with remote configuration from Fleet Manager.
The effective merged configuration is at: /var/lib/opampsupervisor/effective.yaml"
        fi
        
        # Create installation summary file
        create_installation_summary \
            "/etc/opampsupervisor/INSTALLATION_SUMMARY.txt" \
            "supervisor" \
            "$os" \
            "Supervisor Version: $supervisor_ver
Collector Version: $collector_ver

Note: The collector is managed by the supervisor. Configuration updates
will be received from the OpAMP server automatically.

$base_config_note"
        
        cat <<EOF

Installation complete with supervisor mode!

Supervisor Version: $supervisor_ver
Collector Version: $collector_ver
Supervisor Service: opampsupervisor
Collector Binary: $SUPERVISOR_COLLECTOR_PATH
Supervisor Config: /etc/opampsupervisor/config.yaml
Collector Config: /etc/opampsupervisor/collector.yaml
Effective Config: /var/lib/opampsupervisor/effective.yaml

EOF
        
        # Show discovery instructions if discovery is enabled
        show_discovery_instructions "" true
        
        cat <<EOF
Useful commands:
  Supervisor status:    systemctl status opampsupervisor
  Collector process:    ps aux | grep otelcol-contrib
  Supervisor logs:      journalctl -u opampsupervisor -f
  Supervisor log file:  tail -f /var/log/opampsupervisor/opampsupervisor.log
  View supervisor config: cat /etc/opampsupervisor/config.yaml
  View collector config: cat /etc/opampsupervisor/collector.yaml
  View effective config: cat /var/lib/opampsupervisor/effective.yaml
  Restart supervisor:    systemctl restart opampsupervisor
  Stop supervisor:       systemctl stop opampsupervisor
  Start supervisor:      systemctl start opampsupervisor

Note: The collector is managed by the supervisor. Configuration updates
will be received from the OpAMP server automatically.

Installation summary saved to: /etc/opampsupervisor/INSTALLATION_SUMMARY.txt
View it later with: cat /etc/opampsupervisor/INSTALLATION_SUMMARY.txt
EOF
        
        if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
            cat <<EOF

Custom Base Config:
  Source: $SUPERVISOR_BASE_CONFIG_PATH
  Installed: /etc/opampsupervisor/collector.yaml
  
The base config is merged with remote configuration from Fleet Manager.
The effective merged configuration is at: /var/lib/opampsupervisor/effective.yaml

EOF
        else
            echo ""
        fi
        
        return 0
    fi
    
    case "$os" in
        linux)
            local pkg_type
            pkg_type=$(detect_pkg_type)
            install_collector_linux "$version" "$arch" "$pkg_type"
            ;;
        darwin)
            install_collector_darwin "$version" "$arch"
            ;;
    esac
    
    if [ -n "$CUSTOM_CONFIG_PATH" ]; then
        log "Using custom config from: $CUSTOM_CONFIG_PATH"
        $SUDO_CMD mkdir -p "$CONFIG_DIR"
        $SUDO_CMD cp "$CUSTOM_CONFIG_PATH" "$CONFIG_FILE"
        $SUDO_CMD chmod 644 "$CONFIG_FILE"
    elif [ -f "$CONFIG_FILE" ]; then
        log "Using existing config at: $CONFIG_FILE"
    else
        create_empty_config
    fi
    
    # Validate that config references the env vars if user set them
    validate_config_env_vars "$CONFIG_FILE"
    
    # Auto-enable capabilities based on config (regular mode only)
    # Supervisor mode capabilities are handled earlier
    if [ "$os" = "linux" ] && [ "$SUPERVISOR_MODE" != true ]; then
        # Auto-enable if process metrics are enabled in config
        if config_has_process_metrics "$CONFIG_FILE"; then
            ENABLE_CAPABILITIES=true
        fi
        
        # Auto-enable if discovery is enabled in config
        if config_has_discovery "$CONFIG_FILE"; then
            ENABLE_CAPABILITIES=true
        fi
    fi
    
    # Create discovery environment file template (Linux only)
    if [ "$os" = "linux" ] && [ "$SUPERVISOR_MODE" != true ]; then
        setup_discovery_env_file || true
        
        # Set capabilities for discovery or process metrics (regular mode: based on config)
        if [ "$ENABLE_CAPABILITIES" = true ]; then
            if ! getcap "$BINARY_PATH_LINUX" 2>/dev/null | grep -q "cap_sys_ptrace\|cap_dac_read_search"; then
                if config_has_discovery "$CONFIG_FILE" || config_has_process_metrics "$CONFIG_FILE"; then
                    configure_process_metrics_permissions "$BINARY_PATH_LINUX" "capabilities" || true
                fi
            else
                log "Linux capabilities already configured"
            fi
        fi
    fi
    
    case "$os" in
        linux)
            $SUDO_CMD mkdir -p /var/lib/otelcol
            $SUDO_CMD chown otelcol-contrib:otelcol-contrib /var/lib/otelcol 2>/dev/null || true
            
            log "Configuring service environment variables"
            $SUDO_CMD mkdir -p "/etc/systemd/system/${SERVICE_NAME}.service.d"
            
            # Build environment lines
            local env_lines="Environment=\"OTELCOL_OPTIONS=--config ${CONFIG_FILE}\""
            env_lines="${env_lines}
Environment=\"CORALOGIX_PRIVATE_KEY=${CORALOGIX_PRIVATE_KEY}\""
            env_lines="${env_lines}
Environment=\"OTEL_MEMORY_LIMIT_MIB=${MEMORY_LIMIT_MIB}\""
            env_lines="${env_lines}
Environment=\"OTEL_LISTEN_INTERFACE=${LISTEN_INTERFACE}\""
            
            if [ -n "${CORALOGIX_DOMAIN:-}" ]; then
                env_lines="${env_lines}
Environment=\"CORALOGIX_DOMAIN=${CORALOGIX_DOMAIN}\""
            fi
            
            # Load discovery credentials file (optional - won't fail if missing)
            env_lines="${env_lines}
EnvironmentFile=-${CONFIG_DIR}/discovery.env"

            # The package's EnvironmentFile sets OTELCOL_OPTIONS and overrides Environment=,
            # so extra collector flags go in an EnvironmentFile loaded after it.
            if [ "$ENABLE_PROFILING" = true ] || config_has_profiles_pipeline "$CONFIG_FILE"; then
                if [ "$ENABLE_PROFILING" = true ] && ! config_has_profiles_pipeline "$CONFIG_FILE"; then
                    warn "--enable-profiling is set but the config has no profiles pipeline."
                    warn "Add a profiles pipeline with the otlp receiver, or the collector will drop the profiles."
                fi
                # Keep the options from the package's file, such as other feature gates
                local collector_options
                collector_options=$($SUDO_CMD sed -n 's/^OTELCOL_OPTIONS="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$PACKAGE_ENV_FILE" 2>/dev/null | tail -1)
                [ -n "$collector_options" ] || collector_options="--config ${CONFIG_FILE}"
                case "$collector_options" in
                    *service.profilesSupport*) ;;
                    *) collector_options="${collector_options} ${PROFILES_FEATURE_GATE}" ;;
                esac
                echo "OTELCOL_OPTIONS=\"${collector_options}\"" | $SUDO_CMD tee "$COLLECTOR_OPTIONS_ENV_FILE" >/dev/null
            else
                $SUDO_CMD rm -f "$COLLECTOR_OPTIONS_ENV_FILE"
            fi
            env_lines="${env_lines}
EnvironmentFile=-${COLLECTOR_OPTIONS_ENV_FILE}"

            # The package unit sets NoNewPrivileges=true, which ignores file capabilities (setcap),
            # so grant them as ambient capabilities, as the Supervisor drop-in does.
            if [ "$ENABLE_CAPABILITIES" = true ]; then
                env_lines="${env_lines}
AmbientCapabilities=CAP_SYS_PTRACE CAP_DAC_READ_SEARCH"
            fi
            
            $SUDO_CMD tee "/etc/systemd/system/${SERVICE_NAME}.service.d/override.conf" >/dev/null <<EOF
[Service]
${env_lines}
EOF
            
            $SUDO_CMD systemctl daemon-reload
            $SUDO_CMD systemctl enable "${SERVICE_NAME}.service"
            log "Starting service..."
            $SUDO_CMD systemctl restart "${SERVICE_NAME}.service"

            if [ "$ENABLE_PROFILING" = true ]; then
                install_profiler_linux "$arch"
            fi
            ;;
        darwin)
            if [ "$MACOS_INSTALL_TYPE" = "agent" ]; then
                mkdir -p "$LOG_DIR"
            else
                $SUDO_CMD mkdir -p "$LOG_DIR"
            fi
            create_launchd_service
            log "Starting service..."
            if [ "$MACOS_INSTALL_TYPE" = "agent" ]; then
                launchctl bootout "gui/$(id -u)" "$LAUNCHD_PLIST" 2>/dev/null || true
                launchctl bootstrap "gui/$(id -u)" "$LAUNCHD_PLIST"
            else
                $SUDO_CMD launchctl bootout system "$LAUNCHD_PLIST" 2>/dev/null || true
                $SUDO_CMD launchctl bootstrap system "$LAUNCHD_PLIST"
            fi
            ;;
    esac
    
    verify_service "$os"
    
    # Create installation summary file
    local summary_file="${CONFIG_DIR}/INSTALLATION_SUMMARY.txt"
    if [ "$os" = "darwin" ]; then
        # For macOS, use a user-accessible location
        if [ "${MACOS_INSTALL_TYPE:-daemon}" = "agent" ]; then
            summary_file="${HOME}/.otelcol-contrib/INSTALLATION_SUMMARY.txt"
            mkdir -p "${HOME}/.otelcol-contrib" 2>/dev/null || true
        else
            summary_file="/usr/local/etc/otelcol-contrib/INSTALLATION_SUMMARY.txt"
            $SUDO_CMD mkdir -p "/usr/local/etc/otelcol-contrib" 2>/dev/null || true
        fi
    fi
    
    create_installation_summary "$summary_file" "regular" "$os" ""
    
    cat <<EOF

Installation complete!

Service: ${SERVICE_NAME}
Binary: ${BINARY_PATH}
Config: ${CONFIG_FILE}

EOF

    # Show discovery instructions if discovery is enabled
    show_discovery_instructions "$CONFIG_FILE" false
    
    case "$os" in
        linux)
            cat <<EOF
Useful commands:
  Check status:  systemctl status ${SERVICE_NAME}
  View config:   cat ${CONFIG_FILE}
  View logs:     journalctl -u ${SERVICE_NAME} -f
  Restart:       systemctl restart ${SERVICE_NAME}
  Stop:          systemctl stop ${SERVICE_NAME}
  Start:         systemctl start ${SERVICE_NAME}
$(if [ "$ENABLE_PROFILING" = true ]; then
    echo "  Profiler:      systemctl status ${PROFILER_SERVICE_NAME}"
    echo "  Profiler logs: journalctl -u ${PROFILER_SERVICE_NAME} -f"
fi)

Installation summary saved to: ${summary_file}
View it later with: cat ${summary_file}

EOF
            ;;
        darwin)
            if [ "${MACOS_INSTALL_TYPE:-daemon}" = "agent" ]; then
                cat <<EOF
Useful commands (LaunchAgent - user-level):
  Check status:  launchctl list | grep otelcol
  View config:   cat ${CONFIG_FILE}
  View logs:     tail -f ${LOG_DIR}/otel-collector.log
  Stop:          launchctl bootout gui/\$(id -u) ${LAUNCHD_PLIST_AGENT}
  Start:         launchctl bootstrap gui/\$(id -u) ${LAUNCHD_PLIST_AGENT}
  Restart:       launchctl bootout gui/\$(id -u) ${LAUNCHD_PLIST_AGENT}; launchctl bootstrap gui/\$(id -u) ${LAUNCHD_PLIST_AGENT}

Installation summary saved to: ${summary_file}
View it later with: cat ${summary_file}

EOF
            else
                cat <<EOF
Useful commands (LaunchDaemon - system-wide):
  Check status:  sudo launchctl list | grep otelcol
  View config:   cat ${CONFIG_FILE}
  View logs:     tail -f ${LOG_DIR}/otel-collector.log
  Stop:          sudo launchctl bootout system ${LAUNCHD_PLIST_DAEMON}
  Start:         sudo launchctl bootstrap system ${LAUNCHD_PLIST_DAEMON}
  Restart:       sudo launchctl bootout system ${LAUNCHD_PLIST_DAEMON}; sudo launchctl bootstrap system ${LAUNCHD_PLIST_DAEMON}

Installation summary saved to: ${summary_file}
View it later with: cat ${summary_file}

EOF
            fi
            ;;
    esac
}

main "$@"
