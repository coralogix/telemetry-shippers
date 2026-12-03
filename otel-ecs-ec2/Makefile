SHELL := /bin/bash

# Configuration
RELEASE ?= ecs-ec2-example
CHART_PATH ?= .
VALUES_FILE ?= $(CHART_PATH)/values.yaml
OUTPUT_DIR ?= $(CHART_PATH)/examples
OTEL_CONFIG_FILE ?= $(OUTPUT_DIR)/otel-config.yaml
OTEL_CONFIG_EBPF_FILE ?= $(OUTPUT_DIR)/otel-config-ebpf.yaml
MANIFEST_FILE ?= $(OUTPUT_DIR)/manifest.yaml
MANIFEST_EBPF_FILE ?= $(OUTPUT_DIR)/manifest-ebpf.yaml
OBI_CONFIG_FILE ?= $(CHART_PATH)/obi/obi-config.yaml
EBPF_ENABLE_SET ?= --set opentelemetry-ebpf-profiler.enabled=true
OBI_ENABLE_SET ?= --set opentelemetry-ebpf-instrumentation.enabled=true
# Domain override: only passed to helm when explicitly set (make CORALOGIX_DOMAIN=...).
# Unset, the domain comes from the values file — a user's custom global.domain is preserved.
CORALOGIX_DOMAIN ?=
ifneq ($(strip $(CORALOGIX_DOMAIN)),)
DOMAIN_SET = --set global.domain=$(CORALOGIX_DOMAIN)
else
DOMAIN_SET =
endif

HELM ?= helm
YQ ?= yq

.PHONY: all otel-config otel-config-ebpf manifest manifest-ebpf obi-config

all: otel-config otel-config-ebpf manifest manifest-ebpf obi-config

# Render only the OpenTelemetry config (no Kubernetes wrapper)
otel-config:
	@command -v $(HELM) >/dev/null 2>&1 || { echo "Error: helm not found in PATH" >&2; exit 1; }
	@command -v $(YQ) >/dev/null 2>&1 || { echo "Error: yq not found in PATH" >&2; exit 1; }
	@mkdir -p $(OUTPUT_DIR)
	@$(HELM) dependency build $(CHART_PATH) >/dev/null
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(DOMAIN_SET) \
		| $(YQ) eval -r 'select(.kind == "ConfigMap") | .metadata.name'
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(DOMAIN_SET) \
		| $(YQ) eval -r 'select(.kind == "ConfigMap") | .data.relay' - > $(OTEL_CONFIG_FILE)
	@echo "Wrote $(OTEL_CONFIG_FILE)"

# Render full Helm manifest (all Kubernetes resources)
manifest:
	@command -v $(HELM) >/dev/null 2>&1 || { echo "Error: helm not found in PATH" >&2; exit 1; }
	@mkdir -p $(OUTPUT_DIR)
	@$(HELM) dependency build $(CHART_PATH) >/dev/null
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(DOMAIN_SET) > $(MANIFEST_FILE)
	@echo "Wrote $(MANIFEST_FILE)"

# Render OpenTelemetry config with eBPF profiler enabled via --set
otel-config-ebpf:
	@command -v $(HELM) >/dev/null 2>&1 || { echo "Error: helm not found in PATH" >&2; exit 1; }
	@command -v $(YQ) >/dev/null 2>&1 || { echo "Error: yq not found in PATH" >&2; exit 1; }
	@mkdir -p $(OUTPUT_DIR)
	@$(HELM) dependency build $(CHART_PATH) >/dev/null
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(DOMAIN_SET) $(EBPF_ENABLE_SET) \
		| $(YQ) eval -r 'select(.kind == "ConfigMap") | .metadata.name'
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(DOMAIN_SET) $(EBPF_ENABLE_SET) \
		| $(YQ) eval -r 'select(.kind == "ConfigMap") | .data.relay' - > $(OTEL_CONFIG_EBPF_FILE)
	@echo "Wrote $(OTEL_CONFIG_EBPF_FILE)"

# Render only the OBI (OpenTelemetry eBPF Instrumentation) config file that the
# OBI sidecar reads, from the opentelemetry-ebpf-instrumentation subchart. Enabled
# via --set opentelemetry-ebpf-instrumentation.enabled=true so the default
# otel-config / manifest renders are unaffected.
obi-config:
	@command -v $(HELM) >/dev/null 2>&1 || { echo "Error: helm not found in PATH" >&2; exit 1; }
	@command -v $(YQ) >/dev/null 2>&1 || { echo "Error: yq not found in PATH" >&2; exit 1; }
	@mkdir -p $(dir $(OBI_CONFIG_FILE))
	@$(HELM) dependency build $(CHART_PATH) >/dev/null
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(OBI_ENABLE_SET) \
		| $(YQ) eval -N 'select(.kind == "ConfigMap" and (.data | has("ebpf-instrument-config.yml"))) | .data["ebpf-instrument-config.yml"]' - \
		| $(YQ) eval -N 'with(.filter; select(length == 0) | del(.))' - \
		> $(OBI_CONFIG_FILE)
	@echo "Wrote $(OBI_CONFIG_FILE)"

# Render full Helm manifest with eBPF profiler enabled via --set
manifest-ebpf:
	@command -v $(HELM) >/dev/null 2>&1 || { echo "Error: helm not found in PATH" >&2; exit 1; }
	@mkdir -p $(OUTPUT_DIR)
	@$(HELM) dependency build $(CHART_PATH) >/dev/null
	@$(HELM) template $(RELEASE) $(CHART_PATH) -f $(VALUES_FILE) $(DOMAIN_SET) $(EBPF_ENABLE_SET) > $(MANIFEST_EBPF_FILE)
	@echo "Wrote $(MANIFEST_EBPF_FILE)"
