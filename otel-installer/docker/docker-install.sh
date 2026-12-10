#!/bin/bash
# Coralogix OpenTelemetry Collector - Docker Installation Script
#
# One-line installation:
#   CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- -c /path/to/config.yaml
#
# Supervisor mode:
#   CORALOGIX_DOMAIN="your-domain" CORALOGIX_PRIVATE_KEY="your-key" bash -c "$(curl -sSL https://github.com/coralogix/telemetry-shippers/releases/latest/download/docker-install.sh)" -- --supervisor
#
# Environment Variables:
#   CORALOGIX_PRIVATE_KEY   Coralogix private key (required)
#   CORALOGIX_DOMAIN        Coralogix domain (required for supervisor mode)

set -euo pipefail


COLLECTOR_IMAGE="otel/opentelemetry-collector-contrib"
SUPERVISOR_IMAGE="cgx.jfrog.io/coralogix-docker-images/coralogix-otel-supervised-collector"
PROFILER_IMAGE="otel/opentelemetry-collector-ebpf-profiler"
SUPERVISED_PROFILER_IMAGE="cgx.jfrog.io/coralogix-docker-images/coralogix-otel-supervised-ebpf-profiler"

CONTAINER_NAME="coralogix-otel-collector"
PROFILER_CONTAINER_NAME="coralogix-ebpf-profiler"
PROFILES_FEATURE_GATE="--feature-gates=service.profilesSupport"
CONFIG_HOST_DIR="${HOME}/.coralogix-otel-collector"
CONFIG_CONTAINER_DIR="/etc/otelcol-contrib"

OTLP_GRPC_PORT="${OTLP_GRPC_PORT:-4317}"
OTLP_HTTP_PORT="${OTLP_HTTP_PORT:-4318}"
HEALTH_CHECK_PORT="${HEALTH_CHECK_PORT:-13133}"

VERSION=""
SUPERVISOR_VERSION=""
COLLECTOR_VERSION=""
SUPERVISOR_MODE=false
DISABLE_PACKAGE_UPGRADES=false
CUSTOM_CONFIG_PATH=""
SUPERVISOR_BASE_CONFIG_PATH=""
OPAMP_ATTRIBUTES=()
OPAMP_ENDPOINT_OVERRIDE=""
DETACHED=true
ENABLE_PROFILING=false
PROFILER_VERSION=""

MEMORY_LIMIT_MIB="${MEMORY_LIMIT_MIB:-512}"
USER_SET_MEMORY_LIMIT=false

CHART_YAML_URL="https://raw.githubusercontent.com/coralogix/opentelemetry-helm-charts/main/charts/opentelemetry-collector/Chart.yaml"
SUPERVISED_COLLECTOR_VERSION_URL="https://raw.githubusercontent.com/coralogix/telemetry-shippers/master/otel-supervised-collector/CURRENT_IMAGE_VERSION"
PROFILER_VERSIONS_URL="https://raw.githubusercontent.com/coralogix/telemetry-shippers/master/otel-supervised-ebpf-profiler"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
fail() { echo -e "${RED}[ERROR]${NC} $1" >&2; exit 1; }

fetch_default_version() {
    local chart_yaml
    local version
    
    chart_yaml=$(curl -fsSL "$CHART_YAML_URL" 2>/dev/null || echo "")
    
    if [ -z "$chart_yaml" ]; then
        warn "Unable to fetch Chart.yaml from $CHART_YAML_URL"
        echo ""
        echo "To proceed, please specify the version manually using the --version flag:"
        echo "  $0 --version 0.XXX.X"
        echo ""
        return 1
    fi
    
    version=$(echo "$chart_yaml" | grep -E "^appVersion:" | sed -E 's/^appVersion:[[:space:]]*//' | tr -d '[:space:]' || echo "")
    
    if [ -z "$version" ]; then
        warn "Could not parse appVersion from Chart.yaml"
        return 1
    fi
    
    echo "$version"
}

get_version() {
    local version=""
    
    if [ -n "$VERSION" ]; then
        version="$VERSION"
    elif version=$(fetch_default_version); then
        log "Using version from Helm chart: ${version}" >&2
    else
        fail "Version not specified and unable to fetch default version. Use --version to specify."
    fi
    
    echo "$version"
}

fetch_supervisor_image_version() {
    local script_dir version_file version

    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    version_file="${script_dir}/../../otel-supervised-collector/CURRENT_IMAGE_VERSION"

    if [ -f "$version_file" ]; then
        version=$(tr -d '[:space:]' < "$version_file")
        if [ -n "$version" ]; then
            echo "$version"
            return 0
        fi
    fi

    version=$(curl -fsSL "$SUPERVISED_COLLECTOR_VERSION_URL" 2>/dev/null | tr -d '[:space:]' || echo "")
    if [ -z "$version" ]; then
        warn "Unable to fetch supervisor image version from $SUPERVISED_COLLECTOR_VERSION_URL"
        echo ""
        echo "Specify the image version with --supervisor-version or --version."
        echo ""
        return 1
    fi

    echo "$version"
}

get_supervisor_image_version() {
    local version=""

    if [ -n "$SUPERVISOR_VERSION" ]; then
        version="$SUPERVISOR_VERSION"
    elif [ -n "$VERSION" ]; then
        version="$VERSION"
    elif version=$(fetch_supervisor_image_version); then
        log "Using supervisor image version: ${version}" >&2
    else
        fail "Supervisor image version not specified and unable to fetch default. Use --supervisor-version or --version."
    fi

    echo "$version"
}

fetch_profiler_version() {
    local version_file_name="$1" script_dir version

    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [ -f "${script_dir}/../../otel-supervised-ebpf-profiler/${version_file_name}" ]; then
        version=$(tr -d '[:space:]' < "${script_dir}/../../otel-supervised-ebpf-profiler/${version_file_name}")
    else
        version=$(curl -fsSL "${PROFILER_VERSIONS_URL}/${version_file_name}" 2>/dev/null | tr -d '[:space:]' || echo "")
    fi

    [ -n "$version" ] || return 1
    echo "$version"
}

get_profiler_image() {
    local image="$PROFILER_IMAGE" version_file_name="CURRENT_COLLECTOR_VERSION" version="$PROFILER_VERSION"

    if [ "$SUPERVISOR_MODE" = true ]; then
        image="$SUPERVISED_PROFILER_IMAGE"
        version_file_name="CURRENT_IMAGE_VERSION"
    fi
    if [ -z "$version" ] && ! version=$(fetch_profiler_version "$version_file_name"); then
        fail "Unable to fetch the eBPF profiler image version. Use --profiler-version to specify."
    fi

    echo "${image}:${version}"
}

usage() {
    cat <<EOF
Coralogix OpenTelemetry Collector - Docker Installation

Usage: $0 [OPTIONS]

Options:
    -v, --version <version>     Collector image version in local configuration mode (default: Helm chart appVersion)
    --collector-version <ver>   Collector image version (local configuration mode)
    --supervisor-version <ver>  Supervised collector image version (supervisor mode; default: CURRENT_IMAGE_VERSION)
    --opamp-endpoint <url>      OpAMP server endpoint override (supervisor mode; testing only - the private key is sent as Bearer to this endpoint)
    -c, --config <path>         Path to custom configuration file
    -s, --supervisor            Use supervisor mode (requires CORALOGIX_DOMAIN)
    --disable-package-upgrades  Disable Collector package upgrades in supervisor mode
    --memory-limit <MiB>        Total memory in MiB to allocate to the collector (default: 512)
                                Config must reference: \${env:OTEL_MEMORY_LIMIT_MIB}
                                (ignored in supervisor mode)
    --supervisor-base-config <path>  Path to base collector config for supervisor mode
                                      Merged with remote config from Fleet Manager
                                      (supervisor mode only)
    --opamp-attribute <key=value>    Add a Supervisor non-identifying agent attribute.
                                      Repeatable; cannot override service.name or cx.agent.type.
    --enable-profiling          Also run the eBPF profiler container (Linux only). It profiles all
                                processes on the host and sends profiles to the collector over OTLP.
                                In local configuration mode the config needs a profiles pipeline.
    --profiler-version <ver>    eBPF profiler image version (default: otel-supervised-ebpf-profiler/CURRENT_*)
    -f, --foreground           Run in foreground (default: detached)
    --uninstall                 Stop and remove the container
    -h, --help                  Show this help message

Environment Variables (Required):
    CORALOGIX_PRIVATE_KEY   Coralogix private key
    CORALOGIX_DOMAIN        Coralogix domain (required for supervisor mode)

Environment Variables (Optional):
    OTLP_GRPC_PORT          Host port for OTLP gRPC (default: 4317)
    OTLP_HTTP_PORT          Host port for OTLP HTTP (default: 4318)
    HEALTH_CHECK_PORT       Host port for health check (default: 13133)
    MEMORY_LIMIT_MIB        Memory limit in MiB (default: 512)
                            Config must reference: \${env:OTEL_MEMORY_LIMIT_MIB}
                            (can also be set via --memory-limit flag)

Examples:
    # Basic installation with custom config
    CORALOGIX_PRIVATE_KEY="your-key" $0 -c /path/to/config.yaml

    # Supervisor mode (config managed remotely)
    CORALOGIX_DOMAIN="us1.coralogix.com" CORALOGIX_PRIVATE_KEY="your-key" $0 -s

    # Supervisor mode with Fleet Management selector attributes
    CORALOGIX_DOMAIN="us1.coralogix.com" CORALOGIX_PRIVATE_KEY="your-key" $0 -s \\
        --opamp-attribute fleet.test.id=fleet-demo \\
        --opamp-attribute 'deployment.environment=staging blue'

    # With eBPF profiling (config must include a profiles pipeline)
    CORALOGIX_PRIVATE_KEY="your-key" $0 -c config.yaml --enable-profiling

    # Gateway mode with custom memory
    CORALOGIX_PRIVATE_KEY="your-key" $0 -c config.yaml --memory-limit 2048

    # Custom ports
    OTLP_GRPC_PORT=14317 OTLP_HTTP_PORT=14318 CORALOGIX_PRIVATE_KEY="your-key" $0 -c config.yaml

    # Install specific version
    CORALOGIX_PRIVATE_KEY="your-key" $0 -c config.yaml --version 0.140.1

    # Stop the container
    $0 --stop
EOF
    exit 0
}

add_opamp_attribute() {
    local attribute="$1"
    local key value existing

    if [[ "$attribute" != *=* ]]; then
        fail "--opamp-attribute must use KEY=VALUE"
    fi
    key="${attribute%%=*}"
    value="${attribute#*=}"
    if [ -z "$key" ] || [ -z "$value" ]; then
        fail "--opamp-attribute must use non-empty KEY=VALUE"
    fi
    if [[ "$key" == *$'\n'* || "$key" == *$'\r'* || "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
        fail "--opamp-attribute keys and values cannot contain newlines"
    fi
    case "$key" in
        service.name|cx.agent.type) fail "--opamp-attribute cannot override built-in attribute: $key" ;;
    esac
    for existing in ${OPAMP_ATTRIBUTES[@]+"${OPAMP_ATTRIBUTES[@]}"}; do
        if [ "${existing%%=*}" = "$key" ]; then
            fail "--opamp-attribute duplicate key: $key"
        fi
    done
    OPAMP_ATTRIBUTES+=("$attribute")
}

yaml_quote() {
    local value="$1"
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    value="${value//$'\t'/\\t}"
    printf '"%s"' "$value"
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--version)
                VERSION="$2"
                shift 2
                ;;
            --collector-version)
                COLLECTOR_VERSION="$2"
                shift 2
                ;;
            --supervisor-version)
                SUPERVISOR_VERSION="$2"
                shift 2
                ;;
            --opamp-endpoint)
                OPAMP_ENDPOINT_OVERRIDE="$2"
                shift 2
                ;;
            -c|--config)
                if [ "$SUPERVISOR_MODE" = true ]; then
                    fail "--config cannot be used with --supervisor. Supervisor mode uses default config and receives configuration from the OpAMP server."
                fi
                if [ -f "$2" ]; then
                CUSTOM_CONFIG_PATH="$(realpath "$2")"
                else
                    fail "Config file not found: $2"
                fi
                shift 2
                ;;
            -s|--supervisor)
                if [ -n "$CUSTOM_CONFIG_PATH" ]; then
                    fail "--supervisor cannot be used with --config. Supervisor mode uses default config and receives configuration from the OpAMP server."
                fi
                SUPERVISOR_MODE=true
                shift
                ;;
            --disable-package-upgrades)
                DISABLE_PACKAGE_UPGRADES=true
                shift
                ;;
            --memory-limit)
                MEMORY_LIMIT_MIB="$2"
                USER_SET_MEMORY_LIMIT=true
                shift 2
                ;;
            -f|--foreground)
                DETACHED=false
                shift
                ;;
            --supervisor-base-config)
                if [ -f "$2" ]; then
                SUPERVISOR_BASE_CONFIG_PATH="$(realpath "$2")"
                else
                    fail "Supervisor base config file not found: $2"
                fi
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
            --stop|--uninstall)
                stop_container
                exit 0
                ;;
            -h|--help)
                usage
                ;;
            --)
                shift
                ;;
            *)
                fail "Unknown option: $1. Use --help for usage."
                ;;
        esac
    done
}

check_docker() {
    if ! command -v docker >/dev/null 2>&1; then
        fail "Docker is not installed. Please install Docker first."
    fi
    
    if ! docker info >/dev/null 2>&1; then
        fail "Docker daemon is not running or you don't have permission to access it."
    fi
}

validate_config_env_vars() {
    local config_file="$1"
    
    if [ "$SUPERVISOR_MODE" = true ]; then
        if [ "$USER_SET_MEMORY_LIMIT" = true ]; then
            warn "Note: --memory-limit is ignored in supervisor mode"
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
}

check_port() {
    local port="$1"
    local name="$2"
    
    if docker ps -q --filter "name=^${CONTAINER_NAME}$" | grep -q .; then
        return 0
    fi
    
    if command -v lsof >/dev/null 2>&1; then
        if lsof -i ":${port}" >/dev/null 2>&1; then
            fail "Port ${port} (${name}) is already in use. Set ${name}_PORT environment variable to use a different port."
        fi
    elif command -v netstat >/dev/null 2>&1; then
        if netstat -tuln 2>/dev/null | grep -q ":${port} "; then
            fail "Port ${port} (${name}) is already in use. Set ${name}_PORT environment variable to use a different port."
        fi
    elif command -v ss >/dev/null 2>&1; then
        if ss -tuln 2>/dev/null | grep -q ":${port} "; then
            fail "Port ${port} (${name}) is already in use. Set ${name}_PORT environment variable to use a different port."
        fi
    fi
}

check_ports() {
    check_port "$OTLP_GRPC_PORT" "OTLP_GRPC"
    check_port "$OTLP_HTTP_PORT" "OTLP_HTTP"
    check_port "$HEALTH_CHECK_PORT" "HEALTH_CHECK"
}

stop_container() {
    log "Stopping container: ${CONTAINER_NAME}"
    docker stop "${CONTAINER_NAME}" 2>/dev/null || true
    docker rm "${CONTAINER_NAME}" 2>/dev/null || true
    docker rm -f "${PROFILER_CONTAINER_NAME}" >/dev/null 2>&1 || true
    log "Container stopped and removed"
}

get_default_config() {
    local reports_raw_config="${1:-false}"
    local profiling="${2:-false}"
    cat <<'EOF'
receivers:
  nop:
EOF

    if [ "$profiling" = true ]; then
        cat <<'EOF'
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
EOF
    fi

    cat <<'EOF'

exporters:
  nop:
EOF

    if [ "$profiling" = true ]; then
        cat <<EOF
  coralogix:
    domain: $(yaml_quote "$CORALOGIX_DOMAIN")
    private_key: \${env:CORALOGIX_PRIVATE_KEY}
    application_name: "docker"
    subsystem_name: "ebpf-profiler"
    profiles:
      headers:
        x-coralogix-ingress: otlp/v1.10.0
EOF
    fi

    cat <<'EOF'

extensions:
  health_check:
    endpoint: 0.0.0.0:13133
EOF

    if [ "$reports_raw_config" = true ]; then
        cat <<'EOF'
  opamp:
    reports_raw_config: true
EOF
    fi

    cat <<'EOF'

processors:
  memory_limiter:
    check_interval: 5s
    limit_mib: ${env:OTEL_MEMORY_LIMIT_MIB:-512}

service:
  extensions: [health_check]
  pipelines:
    traces:
      receivers: [nop]
      processors: [memory_limiter]
      exporters: [nop]
    metrics:
      receivers: [nop]
      processors: [memory_limiter]
      exporters: [nop]
    logs:
      receivers: [nop]
      processors: [memory_limiter]
      exporters: [nop]
EOF

    if [ "$profiling" = true ]; then
        cat <<'EOF'
    profiles:
      receivers: [otlp]
      processors: [memory_limiter]
      exporters: [coralogix]
EOF
    fi
}

version_at_least() {
    local version minimum
    version=${1#v}
    minimum=${2#v}

    awk -v version="$version" -v minimum="$minimum" '
        BEGIN {
            split(version, version_parts, ".")
            split(minimum, minimum_parts, ".")
            for (i = 1; i <= 3; i++) {
                version_component = version_parts[i] + 0
                minimum_component = minimum_parts[i] + 0
                if (version_component > minimum_component) exit 0
                if (version_component < minimum_component) exit 1
            }
            exit 0
        }
    '
}

get_collector_image_version() {
    local image="$1" output
    output=$(docker run --rm --entrypoint /otelcol-contrib "$image" --version 2>/dev/null) || return 1
    printf '%s\n' "$output" | sed -nE 's/.*version ([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' | head -n 1
}

create_config_dir() {
    mkdir -p "$CONFIG_HOST_DIR"
    
    if [ -n "$CUSTOM_CONFIG_PATH" ]; then
        if [ ! -f "$CUSTOM_CONFIG_PATH" ]; then
            fail "Config file not found: $CUSTOM_CONFIG_PATH"
        fi
        cp "$CUSTOM_CONFIG_PATH" "${CONFIG_HOST_DIR}/config.yaml"
        log "Config copied to: ${CONFIG_HOST_DIR}/config.yaml"
    elif [ ! -f "${CONFIG_HOST_DIR}/config.yaml" ]; then
        get_default_config > "${CONFIG_HOST_DIR}/config.yaml"
        log "Created default config at: ${CONFIG_HOST_DIR}/config.yaml"
    else
        log "Using existing config at: ${CONFIG_HOST_DIR}/config.yaml"
    fi
}

run_regular_mode() {
    local default_version
    default_version=$(get_version)
    local image_tag="${COLLECTOR_VERSION:-${default_version}}"
    local image="${COLLECTOR_IMAGE}:${image_tag}"
    
    log "Pulling image: ${image}"
    docker pull "$image"
    
    # Create persistent config directory
    create_config_dir
    
    log "Starting collector container..."
    
    local docker_args=(
        --name "${CONTAINER_NAME}"
        --restart unless-stopped
        -e "CORALOGIX_PRIVATE_KEY=${CORALOGIX_PRIVATE_KEY}"
        -e "OTEL_MEMORY_LIMIT_MIB=${MEMORY_LIMIT_MIB}"
        -v "${CONFIG_HOST_DIR}/config.yaml:${CONFIG_CONTAINER_DIR}/config.yaml:ro"
        -p "${OTLP_GRPC_PORT}:4317"
        -p "${OTLP_HTTP_PORT}:4318"
        -p "${HEALTH_CHECK_PORT}:13133"
    )
    
    if [ -n "${CORALOGIX_DOMAIN:-}" ]; then
        docker_args+=(-e "CORALOGIX_DOMAIN=${CORALOGIX_DOMAIN}")
    fi
    
    if [ "$DETACHED" = true ]; then
        docker_args+=(-d)
    fi
    
    # Remove existing container if present
    docker rm -f "${CONTAINER_NAME}" 2>/dev/null || true
    
    local collector_args=()
    if [ "$ENABLE_PROFILING" = true ] || config_has_profiles_pipeline "${CONFIG_HOST_DIR}/config.yaml"; then
        collector_args=(--config "${CONFIG_CONTAINER_DIR}/config.yaml" "$PROFILES_FEATURE_GATE")
    fi

    docker run "${docker_args[@]}" "$image" ${collector_args[@]+"${collector_args[@]}"}

    if [ "$DETACHED" = true ]; then
        log "Container started successfully"
        print_summary
    fi
}

get_supervisor_config() {
    local domain="$1"
    local collector_path="$2"
    local agent_type="${4:-docker}"
    local agent_args="[]"
    local package_capability=""
    if [ "$3" = true ]; then
        package_capability=$'\n  accepts_packages: true'
    fi
    if [ -n "${5:-}" ]; then
        agent_args="[$(yaml_quote "$5")]"
    fi
    # --opamp-endpoint lets CI tests point the supervisor at a fake OpAMP
    # server; production default remains the Coralogix ingress. The private
    # key is sent as Bearer to this endpoint.
    local opamp_endpoint="https://ingress.${domain}/opamp/v1"
    if [ -n "$OPAMP_ENDPOINT_OVERRIDE" ]; then
        opamp_endpoint="${OPAMP_ENDPOINT_OVERRIDE}"
    fi
    cat <<EOF
server:
  endpoint: $(yaml_quote "$opamp_endpoint")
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
  executable: ${collector_path}
  passthrough_logs: true
  config_apply_timeout: 30s

  description:
    non_identifying_attributes:
      service.name: "opentelemetry-collector"
      cx.agent.type: $(yaml_quote "$agent_type")
EOF

    local attribute key value
    for attribute in ${OPAMP_ATTRIBUTES[@]+"${OPAMP_ATTRIBUTES[@]}"}; do
        key="${attribute%%=*}"
        value="${attribute#*=}"
        printf '      %s: %s\n' "$(yaml_quote "$key")" "$(yaml_quote "$value")"
    done

    cat <<EOF

  config_files:
    - /etc/otelcol-contrib/config.yaml

  args: ${agent_args}

  env:
    CORALOGIX_PRIVATE_KEY: "\${env:CORALOGIX_PRIVATE_KEY}"
    OTEL_MEMORY_LIMIT_MIB: "\${env:OTEL_MEMORY_LIMIT_MIB}"

storage:
  directory: /etc/otelcol-contrib/supervisor-data/

telemetry:
  logs:
    level: info
EOF
}

prepare_supervisor_collector() (
    local image="$1" data_mount="$2" collector_path="$3"
    if docker run --rm -v "${data_mount}:ro" --entrypoint "$collector_path" "$image" --version >/dev/null 2>&1; then
        return
    fi

    # Copy between containers so the Docker archive requests do not block each other.
    local source_container seed_container
    source_container=$(docker create "$image")
    trap 'docker rm "$source_container" ${seed_container:+"$seed_container"} >/dev/null' EXIT
    seed_container=$(docker create -v "$data_mount" "$image")
    docker cp "$source_container:/otelcol-contrib" - | docker cp - "$seed_container:${collector_path%/*}"
)

run_supervisor_mode() {
    local image_tag
    image_tag=$(get_supervisor_image_version)
    local image="${SUPERVISOR_IMAGE}:${image_tag}"
    
    log "Pulling image: ${image}"
    docker pull "$image"

    local accepts_packages=false collector_path=/otelcol-contrib data_mount=""
    if [ "$DISABLE_PACKAGE_UPGRADES" = false ] && version_at_least "$image_tag" "0.16.0"; then
        accepts_packages=true
        collector_path="${CONFIG_CONTAINER_DIR}/supervisor-data/otelcol-contrib"
        data_mount="${CONTAINER_NAME}-supervisor-data-${image_tag}:${collector_path%/*}"
    fi

    local reports_raw_config=false collector_version
    if collector_version=$(get_collector_image_version "$image") && [ -n "$collector_version" ]; then
        log "Collector version in Supervisor image: ${collector_version}"
        if version_at_least "$collector_version" "0.161.0"; then
            reports_raw_config=true
        fi
    else
        warn "Unable to detect Collector version in Supervisor image; raw config reporting will remain disabled"
    fi
    
    # Create persistent config directory
    mkdir -p "$CONFIG_HOST_DIR"
    
    # Create collector config
    if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
        cp "$SUPERVISOR_BASE_CONFIG_PATH" "${CONFIG_HOST_DIR}/config.yaml"
        log "Using custom base config: $SUPERVISOR_BASE_CONFIG_PATH"
    else
        get_default_config "$reports_raw_config" "$ENABLE_PROFILING" > "${CONFIG_HOST_DIR}/config.yaml"
        log "Using default base config"
    fi
    log "Collector config at: ${CONFIG_HOST_DIR}/config.yaml"
    
    # Create supervisor config
    local collector_feature_gate=""
    if [ "$ENABLE_PROFILING" = true ] || config_has_profiles_pipeline "${CONFIG_HOST_DIR}/config.yaml"; then
        collector_feature_gate="$PROFILES_FEATURE_GATE"
    fi
    get_supervisor_config "${CORALOGIX_DOMAIN}" "$collector_path" "$accepts_packages" docker "$collector_feature_gate" > "${CONFIG_HOST_DIR}/supervisor.yaml"
    log "Supervisor config at: ${CONFIG_HOST_DIR}/supervisor.yaml"
    
    log "Starting supervisor container..."
    
    local docker_args=(
        --name "${CONTAINER_NAME}"
        --restart unless-stopped
        -e "CORALOGIX_PRIVATE_KEY=${CORALOGIX_PRIVATE_KEY}"
        -e "OTEL_MEMORY_LIMIT_MIB=${MEMORY_LIMIT_MIB}"
        -v "${CONFIG_HOST_DIR}/supervisor.yaml:${CONFIG_CONTAINER_DIR}/supervisor.yaml:ro"
        -v "${CONFIG_HOST_DIR}/config.yaml:${CONFIG_CONTAINER_DIR}/config.yaml:ro"
        -p "${OTLP_GRPC_PORT}:4317"
        -p "${OTLP_HTTP_PORT}:4318"
        -p "${HEALTH_CHECK_PORT}:13133"
    )
    
    if [ "$DETACHED" = true ]; then
        docker_args+=(-d)
    fi
    
    # Remove existing container if present
    docker rm -f "${CONTAINER_NAME}" 2>/dev/null || true

    if [ "$accepts_packages" = true ]; then
        prepare_supervisor_collector "$image" "$data_mount" "$collector_path"
        docker_args+=(-v "$data_mount")
    fi

    docker run "${docker_args[@]}" "$image" --config ${CONFIG_CONTAINER_DIR}/supervisor.yaml
    
    if [ "$DETACHED" = true ]; then
        log "Supervisor container started successfully"
        print_summary
    fi
}

check_profiling_host() {
    local minimum_kernel kernel

    [ "$(uname -s)" = "Linux" ] || fail "--enable-profiling is supported only on Linux hosts"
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

warn_missing_profiles_pipeline() {
    local config_file="$1"

    if [ -f "$config_file" ] && ! config_has_profiles_pipeline "$config_file"; then
        warn "--enable-profiling is set but the config has no profiles pipeline."
        warn "Add a profiles pipeline with the otlp receiver, or the collector will drop the profiles."
    fi
}

get_profiler_config() {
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
    endpoint: localhost:${OTLP_GRPC_PORT}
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

run_profiler() {
    local image
    image=$(get_profiler_image)

    log "Pulling image: ${image}"
    docker pull "$image"

    mkdir -p "$CONFIG_HOST_DIR"
    get_profiler_config > "${CONFIG_HOST_DIR}/profiler-config.yaml"
    log "Profiler config at: ${CONFIG_HOST_DIR}/profiler-config.yaml"

    local docker_args=(
        -d
        --name "${PROFILER_CONTAINER_NAME}"
        --restart unless-stopped
        --privileged
        --pid host
        --network host
        --uts host
        --user 0
        -e "CORALOGIX_PRIVATE_KEY=${CORALOGIX_PRIVATE_KEY}"
        -e "OTEL_MEMORY_LIMIT_MIB=${MEMORY_LIMIT_MIB}"
        -v "${CONFIG_HOST_DIR}/profiler-config.yaml:${CONFIG_CONTAINER_DIR}/config.yaml:ro"
        -v /sys/kernel/debug:/sys/kernel/debug
        -v /sys/kernel/tracing:/sys/kernel/tracing
    )
    if [ -f /etc/machine-id ]; then
        docker_args+=(-v /etc/machine-id:/etc/machine-id:ro)
    fi

    local profiler_args=(--config "${CONFIG_CONTAINER_DIR}/config.yaml" "$PROFILES_FEATURE_GATE")
    if [ "$SUPERVISOR_MODE" = true ]; then
        get_supervisor_config "${CORALOGIX_DOMAIN}" /otelcol-ebpf-profiler false ebpf-profiler "$PROFILES_FEATURE_GATE" > "${CONFIG_HOST_DIR}/profiler-supervisor.yaml"
        log "Profiler supervisor config at: ${CONFIG_HOST_DIR}/profiler-supervisor.yaml"
        docker_args+=(
            -v "${CONFIG_HOST_DIR}/profiler-supervisor.yaml:${CONFIG_CONTAINER_DIR}/supervisor.yaml:ro"
            -v "${PROFILER_CONTAINER_NAME}-supervisor-data:${CONFIG_CONTAINER_DIR}/supervisor-data"
        )
        profiler_args=(--config "${CONFIG_CONTAINER_DIR}/supervisor.yaml")
    fi

    log "Starting eBPF profiler container..."
    docker rm -f "${PROFILER_CONTAINER_NAME}" 2>/dev/null || true
    docker run "${docker_args[@]}" "$image" "${profiler_args[@]}"

    sleep 5
    if [ "$(docker inspect -f '{{.State.Running}}' "${PROFILER_CONTAINER_NAME}" 2>/dev/null)" != "true" ]; then
        docker logs --tail 20 "${PROFILER_CONTAINER_NAME}" >&2 || true
        fail "The eBPF profiler container stopped. See: docker logs ${PROFILER_CONTAINER_NAME}"
    fi
    log "eBPF profiler container started successfully"
}

print_summary() {
    cat <<EOF

============================================
Installation Complete!
============================================

Container: ${CONTAINER_NAME}
Config Dir: ${CONFIG_HOST_DIR}

Useful Commands:
    # View logs
    docker logs -f ${CONTAINER_NAME}

    # Check status
    docker ps | grep ${CONTAINER_NAME}

    # Health check
    curl -s http://localhost:${HEALTH_CHECK_PORT}/health | jq .

    # Stop container
    docker stop ${CONTAINER_NAME}

    # Remove container
    docker rm ${CONTAINER_NAME}

    # Restart container
    docker restart ${CONTAINER_NAME}

Exposed Ports:
    ${OTLP_GRPC_PORT}  - OTLP gRPC receiver
    ${OTLP_HTTP_PORT}  - OTLP HTTP receiver
    ${HEALTH_CHECK_PORT} - Health check endpoint

EOF

    if [ "$SUPERVISOR_MODE" = true ]; then
        echo "Mode: Supervisor (Fleet Management enabled)"
        echo "Domain: ${CORALOGIX_DOMAIN}"
    else
        echo "Mode: Regular"
        echo "Config: ${CONFIG_HOST_DIR}/config.yaml"
    fi
    if [ "$ENABLE_PROFILING" = true ]; then
        echo "eBPF profiler container: ${PROFILER_CONTAINER_NAME} (docker logs -f ${PROFILER_CONTAINER_NAME})"
    fi
    echo ""
}

main() {
    log "Coralogix OpenTelemetry Collector - Docker Installer"
    log "===================================================="
    
    parse_args "$@"

    if [ "$SUPERVISOR_MODE" = false ] && [ "${#OPAMP_ATTRIBUTES[@]}" -gt 0 ]; then
        fail "--opamp-attribute can only be used with -s/--supervisor"
    fi
    
    if [ "$ENABLE_PROFILING" = false ] && [ -n "$PROFILER_VERSION" ]; then
        fail "--profiler-version can only be used with --enable-profiling"
    fi

    if [ -z "${CORALOGIX_PRIVATE_KEY:-}" ]; then
        fail "CORALOGIX_PRIVATE_KEY is required"
    fi
    
    if [ "$SUPERVISOR_MODE" = true ]; then
        if [ -z "${CORALOGIX_DOMAIN:-}" ]; then
            fail "CORALOGIX_DOMAIN is required for supervisor mode"
        fi
        if [ -n "$CUSTOM_CONFIG_PATH" ]; then
            fail "--config cannot be used with --supervisor. Supervisor mode uses default config and receives configuration from the OpAMP server."
        fi
        if [ -n "$COLLECTOR_VERSION" ]; then
            warn "--collector-version is ignored in supervisor mode (collector is bundled in supervisor image)"
        fi
    else
        if [ -n "$SUPERVISOR_VERSION" ]; then
            fail "--supervisor-version can only be used with -s/--supervisor"
        fi
        if [ "$DISABLE_PACKAGE_UPGRADES" = true ]; then
            fail "--disable-package-upgrades can only be used with -s/--supervisor"
        fi
        if [ -n "$OPAMP_ENDPOINT_OVERRIDE" ]; then
            fail "--opamp-endpoint can only be used with -s/--supervisor"
        fi
        if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
            fail "--supervisor-base-config can only be used with -s/--supervisor"
        fi
        if [ -z "$CUSTOM_CONFIG_PATH" ]; then
            warn "No config provided. Using placeholder config (nop receivers/exporters)."
            warn "Use -c to provide your own config file for actual data collection."
        fi
    fi
    
    # Validate supervisor-base-config
    if [ -n "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
        if [ ! -f "$SUPERVISOR_BASE_CONFIG_PATH" ]; then
            fail "Supervisor base config file not found: $SUPERVISOR_BASE_CONFIG_PATH"
        fi
        # Check for opamp extension
        if grep -vE '^\s*#' "$SUPERVISOR_BASE_CONFIG_PATH" | grep -qE '^\s*opamp:'; then
            fail "Supervisor base config cannot contain 'opamp' extension. The supervisor manages the OpAMP connection.
Remove the 'opamp' extension from your config file: $SUPERVISOR_BASE_CONFIG_PATH"
        fi
    fi
    
    # Validate config references env vars if user set them
    if [ -n "$CUSTOM_CONFIG_PATH" ]; then
        validate_config_env_vars "$CUSTOM_CONFIG_PATH"
    elif [ "$SUPERVISOR_MODE" = false ] && [ -f "${CONFIG_HOST_DIR}/config.yaml" ]; then
        validate_config_env_vars "${CONFIG_HOST_DIR}/config.yaml"
    fi
    
    if [ "$ENABLE_PROFILING" = true ]; then
        check_profiling_host
        if [ "$SUPERVISOR_MODE" = false ]; then
            warn_missing_profiles_pipeline "${CUSTOM_CONFIG_PATH:-${CONFIG_HOST_DIR}/config.yaml}"
        fi
    fi

    check_docker
    check_ports

    if [ "$ENABLE_PROFILING" = true ]; then
        run_profiler
    elif docker inspect "${PROFILER_CONTAINER_NAME}" >/dev/null 2>&1; then
        log "Profiling disabled, removing existing profiler container: ${PROFILER_CONTAINER_NAME}"
        docker rm -f "${PROFILER_CONTAINER_NAME}" >/dev/null
    fi

    if [ "$SUPERVISOR_MODE" = true ]; then
        run_supervisor_mode
    else
        run_regular_mode
    fi
}

main "$@"
