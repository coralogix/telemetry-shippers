# Changelog

## OpenTelemetry-Integration

### v0.0.418 / 2026-12-28

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.11

#### Changes from opentelemetry-collector 0.145.11:
- [Feat] `presets.kubernetesResources`: collect Karpenter NodePools (`nodepools`, group `karpenter.sh`) and EC2NodeClasses (`ec2nodeclasses`, group `karpenter.k8s.aws`) by default, and add the matching ClusterRole rules. Set `presets.kubernetesResources.karpenter.enabled` to `false` to opt out. `spec.userData` and all annotations are removed from EC2NodeClasses, since user data can hold secrets and tools such as `kubectl apply` copy it into annotations. Clusters without Karpenter skip both kinds. Restart the collector if Karpenter is installed later.

### v0.0.417 / 2026-12-28

- [Breaking] Remove the deprecated `coralogix-ebpf-profiler` subchart. Setting `coralogix-ebpf-profiler.enabled: true` fails the install; use `opentelemetry-ebpf-profiler` instead. See UPGRADING.md.

### v0.0.416 / 2026-12-28

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.10

#### Changes from opentelemetry-collector 0.145.10:
- [Feat] Add `queryPlans.runningLimit` to `presets.dbMonitoring.postgresql[]`: the maximum number of running statements to plan on each collection, in each selected database. The default stays 10.

#### Changes from opentelemetry-collector 0.145.9:
- [Feat] Add `presets.otlpReceiver.invalidUTF8` with policies `none` (default), `sanitize` and `reject`. Collector 0.166.0 or later can replace malformed UTF-8 with U+FFFD and forward the full request or reject affected items and report partial success.

### v0.0.415 / 2026-12-21

- [Feature] Support Node.js auto-instrumentation with the CRD-free webhook and the `instrumentation.opentelemetry.io/inject-nodejs` pod annotation.

### v0.0.414 / 2026-12-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.8

#### Changes from opentelemetry-collector 0.145.8:
- [Fix] Preserve custom health check endpoint ports when selecting the distribution-specific listen address. Configure probe ports to match custom health check ports.

#### Changes from opentelemetry-collector 0.145.7:
- [Fix] `presets.spanMetrics` and `presets.spanMetricsMulti`: copy `db.system.name` into `db.system` before the span metrics connectors, so spans that follow the current database semantic conventions get `db_system` on `calls_total` and `duration_ms_*`, as they already do on the `db_*` span metrics.

### v0.0.413 / 2026-12-21

- [Chore] Bump the coralogix-operator subchart from 2.27.0 to 2.28.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.28.0)).

### v0.0.412 / 2026-12-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.6

#### Changes from opentelemetry-collector 0.145.6:
- [Fix] `config/db-monitoring/postgresql-explain.sql`: the plan functions read `pg_stat_statements` from the schema its extension is installed in, so they work when `schemas` leaves out that schema or the extension has its own schema. Before, they failed on every call with `relation "pg_stat_statements" does not exist`. The script grants `owner` `USAGE` on that schema when `owner` lacks it. If the extension is missing, the script stops with an error before it creates anything. Run the script again to update installed functions.

### v0.0.411 / 2026-12-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.5

#### Changes from opentelemetry-collector 0.145.5:
- [Fix] Enable raw configuration reporting through the OpAMP Supervisor in both minimal and full Collector configurations.

### v0.0.410 / 2026-12-18

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.165.0 (operator chart `0.131.0` -> `0.132.0`).

### v0.0.409 / 2026-12-17

- [Chore] Bump the coralogix-operator subchart from 2.26.0 to 2.27.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.27.0)).

### v0.0.408 / 2026-12-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.4

#### Changes from opentelemetry-collector 0.145.4:
- [Docs] Include the client host in the recommended PostgreSQL log prefix and document how to enable successful login logs.

#### Changes from opentelemetry-collector 0.145.3:
- [Feat] `presets.dbMonitoring.postgresql[].instanceId` also accepts a structured identity that enables exactly one of `aws` (from `arn`, `endpoint`, or `attributes`) or `kubernetes` (cluster, namespace, and a StatefulSet, Deployment, or DaemonSet name, with fallbacks to the chart's cluster name and the host's service DNS name). The preset derives `cx.db.instance.id` and the matching resource attributes, so targets no longer need to repeat them in `resourceAttributes`. String values keep working unchanged.
- [Fix] `presets.logsCollection.postgresql`: build `cx.db.instance.id` from any owning workload (StatefulSet, Deployment, or DaemonSet) instead of StatefulSets only.

### v0.0.407 / 2026-12-17

- [Chore] Bump the coralogix-operator subchart from 2.25.0 to 2.26.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.26.0)).

### v0.0.406 / 2026-12-16

- [Chore] Update Windows collector image to v0.167.0.

### v0.0.405 / 2026-12-16

- [Fix] Configure IPv6 endpoints for the gateway when using `ipv6-values.yaml`.

### v0.0.404 / 2026-12-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.2

#### Changes from opentelemetry-collector 0.145.2:
- [Feat] Add `presets.logsCollection.postgresql.enabled` to recombine multiline PostgreSQL server logs and route opted-in pods' stderr with the `cx.source.integration.type: db-logs` resource attribute.

### v0.0.403 / 2026-12-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.1

#### Changes from opentelemetry-collector 0.145.1:
- [Breaking] Remove `presets.dbMonitoring.postgresql[].rdsLogs` and the RDS CloudWatch auto-explain pipeline. Configure RDS log collection through the separate CloudWatch integration. Its handling of auto-explain plans has not been verified. PostgreSQL/RDS metrics, activity, query events, SQL-based estimated plans, catalog, and AWS IAM authentication remain supported.
- [Change] Route database activity and statement records with the `cx.source.integration.type` resource attribute and the standard Coralogix exporter. Catalog records continue to use metadata routing and preserve any existing integration type without adding one. Remove the database integration header; remove any manually configured copies when upgrading.

#### Changes from opentelemetry-collector 0.145.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.167.0.
- [Feat] Upgrade Supervisor-based images to v0.22.0.

### v0.0.402 / 2026-12-15

- [Chore] Bump the coralogix-operator subchart from 2.24.1 to 2.25.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.25.0)).

### v0.0.401 / 2026-12-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.4

#### Changes from opentelemetry-collector 0.144.4:
- [Change] `presets.dbMonitoring.postgresql`: each target now has small ingest pipelines that tag the target and forward to one shared pipeline per kind (metrics, queries, activity, plans, catalog) through `forward` connectors: `forward/db_monitoring_postgresql` carries metrics and query logs, and `forward/db_monitoring_postgresql_<kind>` carries activity, plans and catalog. The shared processors (semconv, prepare, redaction, cleanup) run once for all targets instead of once per target. RDS plans keep their own pipeline.
- [Change] `presets.dbMonitoring.postgresql`: the activity query now skips the excluded users (`excludeUsers`, or the collector login, `otel`, `rdsadmin` and `otel_catalog` by default) in SQL. Sessions with no user, such as autovacuum workers, are kept. The `own_queries` filter processor now only runs on query samples, top queries and RDS logs, and plans no longer go through it.
- [Feat] `presets.dbMonitoring.postgresql[].queryPlans`: add `topFunction` and `runningFunction` to call plan functions installed under other names. They take lowercase `schema.function` names and default to `otel.explain_top` and `otel.explain_running`. The plan queries now quote the schema and function names.
- [Feat] Add the `db-monitoring-receivers` example. It sets `collectionInterval`, `initialDelay`, and `timeout` for every PostgreSQL receiver, and overrides native receiver options through `config`.
- [Breaking] `presets.dbMonitoring`: fail at render time in `daemonset` mode. Every node would query the same databases, and the daemonset config dropped all DB monitoring pipelines. Use `deployment` or `statefulset` mode.

### v0.0.400 / 2026-12-14

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.3

#### Changes from opentelemetry-collector 0.144.3:
- [Breaking] `presets.dbMonitoring`: remove MySQL support. `presets.dbMonitoring.mysql` is no longer accepted; only PostgreSQL targets are supported. The separate `presets.mysql` preset is unchanged.

### v0.0.399 / 2026-12-11

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.2

#### Changes from opentelemetry-collector 0.144.2:
- [Feat] Add opt-in `presets.clusterMetrics.containerStatusReason.enabled` to collect `k8s.container.status.reason`. It is disabled by default and emits nine reason series per container.

#### Changes from opentelemetry-collector 0.144.1:
- [Change] `presets.dbMonitoring.postgresql[].queryPlans`: collect PostgreSQL estimated plans through the `otel.explain_top` and `otel.explain_running` functions, shipped in `config/db-monitoring/postgresql-explain.sql` (PostgreSQL 16 or later). The functions plan as the table owner, so the monitoring role needs only `pg_monitor`. The script grants `pg_read_all_stats` to the table owner. The functions skip statements of the collector login and of every role it can switch to, and skip statements on locked tables. Like the receiver, they repair `EXTRACT($1 FROM x)` and typed literals such as `interval $1` before planning. Quoted values in plans are masked. Set `schemas` when installing to plan statements that use unqualified names outside `public`. Plans are not linked to traces, because `pg_stat_statements` keeps only the first execution's text. Plans are `db.server.query_plan` events with `db.plan.source` set to `statements` or `activity`, sent through the slow queries exporter. The collector calls a function only when it is installed and the login can run it, so a missing function gives no plans and no errors. On by default: plans appear once a DBA installs the functions.
- [Change] `presets.dbMonitoring`: for `auth.aws_iam` targets with an RDS endpoint, add `cloud.region` and `aws.rds.db_instance_identifier` (instance endpoints) or `aws.rds.db_cluster_identifier` (cluster writer and reader endpoints) to all of the target's telemetry, parsed from the endpoint. `resourceAttributes` override them.
- [Breaking] Stop the PostgreSQL receiver's own EXPLAIN for top queries and remove `topQueries.planCacheTTL` for PostgreSQL targets.

### v0.0.398 / 2026-12-11

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.165.0 (operator chart `0.129.1` -> `0.131.0`,java `2.32.0` -> `2.34.0`,python `0.66b1` -> `0.66b3`,dotnet `1.17.0` -> `1.20.0`).

### v0.0.397 / 2026-12-10

- [Breaking] Deprecate the legacy `coralogix-ebpf-profiler` subchart; it will be removed in a future release. Profiler 0.0.16 cannot export to the bundled collector, which rejects its profiles with `proto: wrong wireType = 2 for field LinkIndex`. Enabling it now fails the install with migration steps to `opentelemetry-ebpf-profiler` (see UPGRADING.md).
- [Change] `values-ebpf-profiler.yaml` now enables `opentelemetry-ebpf-profiler` instead of the legacy profiler, and `ipv6-values.yaml` drops the legacy profiler overrides.

### v0.0.396 / 2026-12-08

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.0

#### Changes from opentelemetry-collector 0.144.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.166.0.

### v0.0.395 / 2026-12-04

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.14

#### Changes from opentelemetry-collector 0.143.14:
- [Change] Enable query samples, top queries with estimated plans, and catalog snapshots by default for PostgreSQL and MySQL. PostgreSQL also enables activity snapshots and shows idle sessions for one collection interval after they become idle. Server logs are opt-in.
- [Feat] Default the cloud provider and platform for RDS and Aurora on PostgreSQL and MySQL. With IAM auth, discover the AWS instance ID and engine for instance catalog records, with fallbacks in `resourceAttributes`. Link instance and schema records using the same region and the direct endpoint ID or `instanceId`.
- [Feat] Report client connections with `database`, `user`, and `state` labels in `db.server.connection.count` for PostgreSQL and MySQL. Tag DB monitoring exports with `cx-source-integration-type=infra-monitoring-db`.
- [Feat] Reject shared DB monitoring exporters at render time when they can tag other telemetry with the DB monitoring header.

### v0.0.394 / 2026-12-03

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.13

#### Changes from opentelemetry-collector 0.143.13:
- [Feat] `presets.profilesAnnotationFilter`: select which workloads are profiled by Kubernetes Pod annotation. Enabling it keeps only the Pods annotated `profiling.coralogix.com/enabled: "true"`; `mode: exclude` instead drops the Pods annotated `"false"`. Every condition is scoped to the eBPF profiler's instrumentation scope, so profiles from SDK profilers on the same pipeline are never filtered.
- [Fix] Resolve merge with main (batching move to exporter queues, k8sControlPlaneMetrics semconv) and regenerate examples for `0.143.13`.

### v0.0.393 / 2026-12-03

- [Chore] Bump the coralogix-operator subchart from 2.24.0 to 2.24.1 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.24.1)).

### v0.0.392 / 2026-12-02

- [Chore] Bump the coralogix-operator subchart from 2.20.0 to 2.24.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.24.0)).

### v0.0.391 / 2026-12-02

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.12

#### Changes from opentelemetry-collector 0.143.12:
- [Feat] Add `presets.k8sControlPlaneMetrics.semconv` (default `true`), which maps raw Prometheus labels on control-plane metrics (`namespace`, `pod`, `uid`, `container`, `persistentvolumeclaim`, `node`) to OpenTelemetry semantic conventions (`k8s.namespace.name`, `k8s.pod.name`, `k8s.pod.uid`, `k8s.container.name`, `k8s.persistentvolumeclaim.name`, `k8s.node.name`) through a new `transform/control_plane_metrics` processor, matching the `kubeletPrometheusMetrics` preset. Set `semconv: false` to keep the raw Prometheus label names.

### v0.0.390 / 2026-12-02

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.11

#### Changes from opentelemetry-collector 0.143.11:
- [Change] Move preset-managed batching from the `batch` processor to exporter queues. The load-balancing and OTLP presets expose queue settings and default to byte-based batching with a 2 MiB cap. See the [batch preset migration guide](./UPGRADING.md#migrate-from-the-batch-preset).

### v0.0.389 / 2026-11-26

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.10

#### Changes from opentelemetry-collector 0.143.10:
- [Feat] Add MySQL targets to the DB monitoring preset for engine metrics, table health, and catalog snapshots.
- [Feat] Add MySQL top queries, samples, optional estimated-plan events, and self-hosted server logs.
- [Fix] Preserve the MySQL hash that links query events to separate execution plans.
- [Feat] Support AWS IAM for native MySQL receivers and separate password credentials for MySQL SQL receivers.

### v0.0.388 / 2026-11-25

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.9
- [Change] Move each PostgreSQL target's `password` to `auth.password` when upgrading the `dbMonitoring` preset.

#### Changes from opentelemetry-collector 0.143.9:
- [Feat] Add per-receiver monitoring interval configuration to the DB monitoring preset.
- [Feat] Configure password or AWS IAM authentication once per PostgreSQL target.
- [Feat] Add configurable query user exclusions.
- [Feat] Send query samples, top queries, and plans to the `postgresql-slow-queries` subsystem.
- [Feat] Add opt-in CloudWatch collection of PostgreSQL `auto_explain` plans per RDS or Aurora target.
- [Change] Collect up to 200 PostgreSQL top queries every 60 seconds by default.
- [Feat] Add PostgreSQL activity snapshots every 10 seconds by default.
- [Fix] Report the configured collection interval on PostgreSQL catalog events.
- [Fix] Exclude the `rdsadmin` database on RDS and Aurora targets.

#### Changes from opentelemetry-collector 0.143.8:
- [Feat] Add `presets.k8sControlPlaneMetrics`, a sibling of `kubernetesApiServerMetrics`, that scrapes the self-managed Kubernetes control plane from a `hostNetwork` daemonset: kube-controller-manager, kube-scheduler, kube-proxy, DNS (CoreDNS, plus the NodeLocal DNSCache addon with `dns.nodeLocal.enabled`) and, opt-in, etcd (plain http on `127.0.0.1:2381`, or mTLS on `:2379` with a client certificate from an existing Secret via `etcd.secret`; the chart never creates Secrets). The receivers are static, literal template blocks under a dedicated `k8s_observer/control_plane` and `receiver_creator/control_plane` scoped to the agent's node. The values surface is `enabled`, `scrapeInterval`, per-component `enabled` and the etcd `port`/`skipVerify`/`secret` keys; targets, ports and label rules are overridden by deep-merging the receivers through `config`. The preset fails at render time (also when `configMap.create` is false) unless `mode: daemonset`, at least one component is enabled and, for loopback targets, `hostNetwork: true`; `dns.nodeLocal.enabled` without `dns.enabled` and incomplete etcd `secret` settings are rejected too. The ClusterRole grants the `/metrics` nonResourceURL only when `controllerManager` or `scheduler` is enabled, the only components that authorize through delegated SubjectAccessReview. No metric filtering: every metric a component exposes is shipped. `NOTES.txt` warns that controller-manager, scheduler and etcd stay silent on EKS, GKE and AKS, that dns needs `dns.enabled: false` on GKE, that GKE Autopilot cannot run the preset, and that the preset stays silent on standalone, macos, ecs, eks/fargate and `isWindows`. On OpenShift the preset finds nothing; API server coverage is `kubernetesApiServerMetrics`. The etcd mTLS docs warn that the kubeadm `healthcheck-client` certificate is cluster-admin equivalent. Adds a `daemonset-control-plane-metrics` example and a `ci/preset-k8scontrolplanemetrics-values.yaml` test values file.
- [Fix] The `ClusterRoleBinding` is now also rendered when only `presets.prometheusAnnotationDiscovery` or `presets.pprofReceiver.pull` is enabled, matching the `ClusterRole`.
- [Fix] The daemonset template no longer renders whitespace-only lines for empty pod annotations, pod labels and the pod spec header (rendered example manifests only).

#### Changes from opentelemetry-collector 0.143.7:
- [Feat] Add `rewriteDeprecatedComponentNames` (default `true`), which automatically rewrites deprecated component names in the generated config: `k8sattributes` -> `k8s_attributes` processors, `filelog` -> `file_log` and `hostmetrics` -> `host_metrics` receivers, `otlp` -> `otlp_grpc` and `otlphttp` -> `otlp_http` exporters, and `k8snode` -> `k8s_api` resourcedetection detectors (including the `k8snode:` config block and pipeline references across all signal pipelines). Deprecation warnings in the helm notes flag every deprecated name found in your `values.yaml` so it can be updated before the auto-rewrite is removed in a future release (chart-managed preset output is rewritten silently; nothing to update there). Each new name has its own minimum Collector version (`otlp_grpc`/`otlp_http` v0.144.0, `k8s_attributes` v0.146.0, `file_log` v0.149.0, `host_metrics` v0.151.0, `k8s_api` v0.154.0); set the value to `false` when using Collector images older than v0.154.0. Config you set under a new name now takes precedence over content merged from a deprecated name (including preset output), and null bodies on deprecated keys no longer fail the render.

#### Changes from opentelemetry-collector 0.143.7:
- [Feat] Add `rewriteDeprecatedComponentNames` (default `true`), which automatically rewrites deprecated component names in the generated config: `k8sattributes` -> `k8s_attributes` processors, `filelog` -> `file_log` and `hostmetrics` -> `host_metrics` receivers, `otlp` -> `otlp_grpc` and `otlphttp` -> `otlp_http` exporters, and `k8snode` -> `k8s_api` resourcedetection detectors (including the `k8snode:` config block and pipeline references across all signal pipelines). Deprecation warnings in the helm notes flag every deprecated name found in your `values.yaml` so it can be updated before the auto-rewrite is removed in a future release (chart-managed preset output is rewritten silently; nothing to update there). Each new name has its own minimum Collector version (`otlp_grpc`/`otlp_http` v0.144.0, `k8s_attributes` v0.146.0, `file_log` v0.149.0, `host_metrics` v0.151.0, `k8s_api` v0.154.0); set the value to `false` when using Collector images older than v0.154.0. Config you set under a new name now takes precedence over content merged from a deprecated name (including preset output), and null bodies on deprecated keys no longer fail the render.

### v0.0.387 / 2026-11-24

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.6

#### Changes from opentelemetry-collector 0.143.6:
- [Feat] Add PostgreSQL multixact age to database health metrics and server start time to catalog events. Include table options in schema snapshots and report zero variants for empty databases.

### v0.0.386 / 2026-11-23

- [Fix] Make `opentelemetry-ebpf-profiler` work on IPv6-only clusters: `ipv6-values.yaml` now sets `networkMode: ipv6` and brackets the OTLP exporter endpoint (`[${env:K8S_NODE_IP}]:4317`).

### v0.0.385 / 2026-11-20

- [Feat] Add the optional `opentelemetry-db-monitoring` Deployment for PostgreSQL metrics, query events, and catalog collection. Use one replica, `Recreate` updates, Secret-backed credentials, and no OTLP listener or Service. Add an example and a live PostgreSQL E2E test.
- [Chore] Bump chart dependency to opentelemetry-collector 0.143.5.

#### Changes from opentelemetry-collector 0.143.5:
- [Feat] Add the opt-in `dbMonitoring` preset for named PostgreSQL targets. Collect performance, health, and table metrics, with optional query samples, top queries, and catalog events. Support password environment variables, TLS, and database resource attributes. Collect schemas through direct database connections without `dblink`. Support dedicated DB collectors with OTLP disabled and include a single-replica example with `Recreate` updates.

### v0.0.384 / 2026-11-18

- [Chore] Bump the coralogix-operator subchart from 2.19.0 to 2.20.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.20.0)).

### v0.0.383 / 2026-11-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.4

#### Changes from opentelemetry-collector 0.143.4:
- [Fix] Collect active and rotated Kubernetes container logs on Linux and Windows, preserving file-path metadata for timestamped rotations. Exclude compressed and temporary files and respect `presets.logsCollection.includeCollectorLogs` for active and rotated collector logs.

#### Changes from opentelemetry-collector 0.143.3:
- [Fix] Grant the target allocator ClusterRole `watch` on secrets when `targetAllocator.prometheusCR.enabled` is true, so it can watch secrets referenced by ServiceMonitor, PodMonitor and Probe auth settings without RBAC errors.

### v0.0.382 / 2026-11-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.2

#### Changes from opentelemetry-collector 0.143.2:
- [Feat] Add `presets.fleetManagement.supervisor.collectorUpgrades`, enabled by default, to enable the `AcceptsPackages` and `ReportsPackageStatuses` OpAMP capabilities in the Supervisor.

### v0.0.381 / 2026-11-18

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.162.0 (operator chart `0.129.0` -> `0.129.1`).

### v0.0.380 / 2026-11-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.1

#### Changes from opentelemetry-collector 0.143.1:
- [Fix] Bump the supervised image to 0.20.0 with Supervisor 0.165.1 to apply package and configuration updates together.

### v0.0.379 / 2026-11-11

- [Chore] Bump the coralogix-operator subchart from 2.18.0 to 2.19.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.19.0)).

### v0.0.378 / 2026-11-11

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.0

#### Changes from opentelemetry-collector 0.143.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.165.0.

### v0.0.377 / 2026-11-06

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.3

#### Changes from opentelemetry-collector 0.142.3:
- [Feat] Add `cx.provider.name` to the non-identifying attributes reported by the Collector and Supervisor when the provider is configured or inferred from the distribution.

### v0.0.376 / 2026-11-05

- [Chore] Bump the coralogix-operator subchart from 2.17.0 to 2.18.0 ([release notes](https://github.com/coralogix/coralogix-operator/releases/tag/v2.18.0)).

### v0.0.375 / 2026-11-05

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.30

#### Changes from opentelemetry-ebpf-instrumentation 0.1.30:
- [Change] Bump OBI image to v1.0.0, OBI's first stable release. It includes the changes of the v0.15.2 release; the chart's configuration renders unchanged (Config v1 stays supported but frozen)
- [Change] Note for upgraders: span names follow semantic conventions, which also changes the span-name label of span-derived metrics (`presets.spanMetrics` on the collector) and may break dashboards, alerts and processors keyed on them. gRPC span names and `rpc.method` drop the leading slash (unreadable paths use `grpc` / `_OTHER`, the raw path moves to `rpc.method_original`); database spans without an operation are named after their target or system; GenAI spans use `{operation} {model}` (Anthropic `message` becomes `chat`); GraphQL server names drop `GraphQL`; AWS S3/SQS names use `S3.` / `SQS.` prefixes
- [Change] Note for upgraders: `server.address` on HTTP client spans and `http.client.*` metrics drops the `Host` header's port (`server.port` and `url.full` keep it), and Kubernetes Service hosts with ports resolve to the service, which can change peer and service-graph names
- [Change] Note for upgraders: new default metric attributes split existing series: `db.collection.name` on database duration metrics, `server.port` on RPC client duration, `error.type` on failed RPC server duration, and `messaging.operation.type` / subscription name on messaging duration metrics. Elasticsearch/OpenSearch index names may increase cardinality; exclude `db.collection.name` through `config.data.attributes.select` if needed
- [Change] Note for upgraders: GraphQL, MCP and JSON-RPC server spans no longer carry HTTP method/status/route, URL, body-size and user-agent attributes; AWS SNS spans drop `rpc.system.name` and `rpc.method`; MQTT SUBSCRIBE spans report the filter as `messaging.destination.subscription.name`
- [Feature] The image captures manual spans from the Go Auto SDK embedded in the OTel Go trace API, adds `url.template` on HTTP client spans, `db.operation.parameter.<key>` on Elasticsearch spans, .NET CPU and heap runtime metrics, broader .NET route harvesting, AWS Route53 endpoint name resolution and ring-buffer write/failure internal metrics
- [Fix] The image stops injecting trace context into sockets misclassified as HTTP/2, keeps distinct metric label tuples from colliding, fixes duplicate `target.info` counts when a process moves to an existing service, and sends JSON for OTLP traces when the protocol is `http/json`

### v0.0.374 / 2026-11-05

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.162.0 (operator chart `0.128.0` -> `0.129.0`).

### v0.0.373 / 2026-11-03

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.2

#### Changes from opentelemetry-collector 0.142.2:
- [Feat] Add opt-in `presets.spanMetrics.messagingDimensions.enabled` (disabled by default) to add `messaging.system`, `messaging.destination.name`, `messaging.operation.type` and `messaging.consumer.group.name` as dimensions on `calls_total` and `duration_ms_*`. `presets.spanMetricsMulti.messagingDimensions.enabled` overrides it for the multi preset and falls back to the `spanMetrics` setting when unset.
- [Feat] Keep `service.namespace` and `deployment.environment.type` (alongside `service.name`, `k8s.cluster.name`, `host.name`, `deployment.environment.name`) on the resource for compact and DB compact span metrics. On spans feeding span metrics, `service.namespace` falls back to `k8s.namespace.name` when unset.
- [Feat] Set a unified `cx.cluster.name` resource attribute on spans feeding span metrics (`spanMetrics` and `spanMetricsMulti`), taken from the first available of `k8s.cluster.name`, `aws.ecs.cluster.name`, `aws.ecs.cluster.arn`, then `presets.metadata.clusterName` / `global.clusterName`. Existing `cx.cluster.name` values are kept. It is kept on compact and DB compact span metrics alongside `k8s.cluster.name`.
- [Feat] Add `global.deploymentEnvironmentType` / `presets.resourceDetection.deploymentEnvironmentType` to set the `deployment.environment.type` resource attribute through `OTEL_RESOURCE_ATTRIBUTES`.
- [Feat] Add opt-in `presets.spanMetrics.tenant` (`enabled`, `sourceAttributes`). When enabled, `cx.tenant.name` is copied on spans from the first non-empty source attribute (span before resource) and added as a dimension to span, DB, compact and DB compact span metrics. Disabled by default.

### v0.0.372 / 2026-11-02

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.1

#### Changes from opentelemetry-collector 0.142.1:
- [Feat] `presets.semconv` now backfills `rpc.grpc.status_code` (int) from the string gRPC status in `rpc.response.status_code` or `rpc.status_code` for gRPC spans, so APM error tracking works with newer RPC semantic conventions.

### v0.0.371 / 2026-10-29

- [Chore] Bump `coralogix-operator` subchart from `2.1.0` to `2.17.0` (operator [v2.17.0](https://github.com/coralogix/coralogix-operator/releases/tag/v2.17.0)). The subchart stays disabled by default (`coralogix-operator.enabled: false`). New CRDs and RBAC rules ship with it: `AlertSet`, `TCORumPolicies`, `QuotaAllocationRuleSet`, `ConfigurationGroup`, `AIEvaluation` and `AICustomEvaluation`. There is also an optional FIPS image (`coralogix-operator.coralogixOperator.image.fips: true`). See the [operator docs](https://github.com/coralogix/coralogix-operator#readme) and the [full changelog](https://github.com/coralogix/coralogix-operator/compare/v2.1.0...v2.17.0).
  - Potentially breaking for users who enable the operator:
    - `TCOLogsPolicies` / `TCOTracesPolicies` targets must now set `priority` ([#549](https://github.com/coralogix/coralogix-operator/pull/549)), and policy-level `priority` is mutually exclusive with `targets`.
    - `Alert` resources that set a notification group on a phantom alert are now rejected ([#539](https://github.com/coralogix/coralogix-operator/pull/539)).
    - `Group` members are resolved through the Users OpenAPI instead of SCIM ([#588](https://github.com/coralogix/coralogix-operator/pull/588)). The operator API key needs permission to read users.
    - The operator no longer uses gRPC and talks to the Coralogix REST APIs only ([#548](https://github.com/coralogix/coralogix-operator/pull/548)). Egress rules that only allowed the gRPC endpoints must allow the REST API endpoints instead.
    - The `90d` SLO `timeFrame` is deprecated ([#511](https://github.com/coralogix/coralogix-operator/pull/511)).

### v0.0.370 / 2026-10-29

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.162.0 (operator chart `0.127.1` -> `0.128.0`).

### v0.0.369 / 2026-10-28

- [Fix] Remove the duplicate lowercase `apachehttpd` image pin from the autoinstrumentation webhook config. Since OpenTelemetry Operator v0.160.0 ([#5619](https://github.com/open-telemetry/opentelemetry-operator/pull/5619)) `--config-file` honors the Instrumentation json tags, so `apacheHttpd` and the `OTEL_NODE_IP` `valueFrom` env are loaded as written.
- [Chore] Remove the `OTEL_NODE_IP` (`status.hostIP`) entry from the autoinstrumentation webhook `env`. The operator already sets `OTEL_NODE_IP` on every instrumented container and on the Apache/nginx attach init container, so `http://$(OTEL_NODE_IP):4317` keeps resolving to the node's agent.

### v0.0.368 / 2026-10-28

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.162.0 (operator chart `0.127.0` -> `0.127.1`).

### v0.0.367 / 2026-10-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.0

#### Changes from opentelemetry-collector 0.142.0:

- [Feat] Bump the OpenTelemetry Collector image to v0.164.0.

### v0.0.366 / 2026-10-27

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.29

#### Changes from opentelemetry-ebpf-instrumentation 0.1.29:
- [Feature] Add a `presets.networkMetrics` preset, exporting node-wide network metrics between Kubernetes workloads: network flow bytes (`obi.network.flow.bytes`), bytes crossing availability zones (`obi.network.inter.zone.bytes`), and the TCP round-trip time, failed and successful connections and retransmits (`obi.stat.tcp.rtt`, `obi.stat.tcp.failed.connections`, `obi.stat.tcp.successful.connections`, `obi.stat.tcp.retransmits`). It is disabled by default and works with either `preset`; enabling it adds the `network`, `network_inter_zone`, `stats_tcp_rtt`, `stats_tcp_failed_connections`, `stats_tcp_successful_connections` and `stats_tcp_retransmits` metrics features, runs the DaemonSet with `hostNetwork` and mounts tracefs. Each metric is reported at the workload level (source/destination owner name, owner type and namespace, plus the cluster name), with the `direction` of network flows, the zones of inter-zone bytes, the `reason` and `network.tcp.handshake.role` of failed connections, and the `network.tcp.handshake.role` of successful connections. IP addresses, ports and Pod names, including the `src.address` / `dst.address` that OBI reports on stat metrics by default, are left out to bound cardinality; a `config.data.attributes.select` section already set for one of these metrics is left untouched. `stats_tcp_io` is not part of the preset, since it fires on every TCP send and receive

### v0.0.365 / 2026-10-27

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.162.0 (operator chart `0.126.2` -> `0.127.0`).

### v0.0.364 / 2026-10-26

- [Fix] Remove misleading `hostNetwork` / `dnsPolicy` keys from the Windows values files (`values-windows.yaml`, `values-windows-tailsampling.yaml`). The Windows agent DaemonSet template renders `hostNetwork` only when `isWindows` is false and the Windows values set `isWindows: true`, so `hostNetwork: true` never rendered for Windows; `dnsPolicy: "ClusterFirstWithHostNet"` did render, but on a non-host-network pod it behaves identically to the default `ClusterFirst`. Removing it changes the rendered Windows DaemonSet and triggers a rolling restart of the Windows agent pods on upgrade, with no DNS behavior change.

### v0.0.363 / 2026-10-26

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.161.0 (operator chart `0.126.1` -> `0.126.2`).

### v0.0.362 / 2026-10-22

- [Chore] Bump chart dependency to opentelemetry-collector 0.141.0

#### Changes from opentelemetry-collector 0.141.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.163.2.

### v0.0.361 / 2026-10-20

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.161.0 (operator chart `0.126.0` -> `0.126.1`).

### v0.0.360 / 2026-10-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.140.0

#### Changes from opentelemetry-collector 0.140.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.162.0.

### v0.0.359 / 2026-10-15

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.161.0 (operator chart `0.124.1` -> `0.126.0`,java `2.31.1` -> `2.32.0`,python `0.66b0` -> `0.66b1`).

### v0.0.358 / 2026-10-13

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.28

#### Changes from opentelemetry-ebpf-instrumentation 0.1.28:
- [Change] Bump OBI image to v0.14.0
- [Feature] The image splits the `application` metrics feature into `application_red` (the HTTP/gRPC/database/messaging duration histograms) and `application_sizes` (the four `http.*.body.size` histograms); `application` keeps enabling both. `metrics.features: [application_red]` now exports the latency histograms without the body sizes, which previously required a collector filter
- [Change] Note for upgraders: the `stats` feature now includes the new `obi.stat.tcp.successful.connections` counter, so installs with `stats.enabled: true` export an additional metric
- [Change] Note for upgraders: OBI attaches uprobes and kprobes without `CAP_SYS_ADMIN`, falling back to tracefs when PMU access is blocked by security policy. Library-level Go context propagation still requires `CAP_SYS_ADMIN`; unprivileged installs (`privileged: false`) that need it must keep it in `extraCapabilities`
- [Change] Note for upgraders: the pinned `traces_ctx_v1` map is no longer populated by default, so external trace-to-profile correlation (e.g. with the eBPF profiler) requires `config.data.ebpf.populate_trace_context: true`. The log enricher (`presets.logEnricher`) enables it automatically
- [Change] Note for upgraders: `service.peer.name`, `http.request.body.size`, `http.response.body.size` and `obi.http.response.observed` are now opt-in span attributes. The chart's default `config.data.attributes.select.traces.include: ['*']` keeps selecting them; installs that override that selection must include them explicitly, e.g. `service.peer.name` for service-graph generation
- [Change] Note for upgraders: with `metrics.features` including `application` or `application_red`, HTTP duration and body-size metrics now carry `error.type` on failed requests, which recreates the existing series in Prometheus. The `application_host` feature and its `traces_host_info` metric are removed
- [Feature] The image adds GPU metrics, broader .NET runtime metrics, Node.js active-resource metrics and runtime metrics for stripped Go and Python binaries, HTTP route harvesting for Django, FastAPI, Flask, Rails, .NET, Symfony, Laravel and Slim, AWS SNS spans, MCP metrics, generic Python asyncio server support, `messaging.consumer.group.name` on Kafka consumer spans and metrics, and improved HTTP/2 and gRPC trace-context propagation

#### Changes from opentelemetry-ebpf-instrumentation 0.1.27:
- [Feature] Add a first-class `metrics.features` value, rendered as the top-level `metrics.features` in OBI's configuration (the modern key, applying to every metrics exporter — not the deprecated per-exporter `otel_metrics_export.features`). It defaults to `[]`, and the `stats.enabled` / `presets.runtimeMetrics` toggles append their features (`stats`, `application_runtime`) on top of it, so a default install exports `metrics.features: [application_runtime]`
- [Change] **OBI application metrics are now disabled by default.** OBI's own default `application` feature (the HTTP/gRPC/database/messaging RED metrics plus the four `http.*.body.size` histograms) duplicates the information the collector's `presets.spanMetrics` preset derives from the very same OBI traces — different metric names and units, but the same requests measured and paid for twice. Traces and context propagation are unaffected; features gate the metrics exporters only. To keep exporting OBI's application metrics, set `metrics.features: [application]`. Installs that customized features through the `config.data.otel_metrics_export.features` passthrough (the only way before this version) are not affected: that deprecated key, when present, wins over `metrics.features` — mirroring OBI's own precedence — and renders exactly as before; migrate it to `metrics.features`
- [Fix] The `stats.enabled` / `presets.runtimeMetrics` feature-merging now honors a `config.data.metrics.features` passthrough (OBI's modern key) as its base list and appends to that key; previously the merged list was always written to the deprecated `otel_metrics_export.features`, which OBI lets override the modern key, silently discarding such a passthrough. Configurations using the deprecated passthrough render exactly as before

### v0.0.357 / 2026-10-13

- [Chore] Bump operator chart and autoinstrumentation images to match OpenTelemetry Operator v0.160.0 (operator chart `0.122.0` -> `0.124.1`,python `0.65b0` -> `0.66b0`,dotnet `1.16.0` -> `1.17.0`).

### v0.0.356 / 2026-10-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.7
- [Docs] Document `presets.spanMetrics.dbMetrics.histogramBuckets` for separate DB span metric histogram buckets.

#### Changes from opentelemetry-collector 0.139.7:
- [Feat] Add optional `presets.spanMetrics.dbMetrics.histogramBuckets` (and `presets.spanMetricsMulti.dbMetrics.histogramBuckets`) to set separate histogram buckets for DB span metrics (`spanmetrics/db` and `spanmetrics/db_compact`). When empty (default), DB span metrics keep using the shared span metrics buckets, so existing behavior is unchanged.

### v0.0.355 / 2026-10-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.6
- [Feat] Add the `kubeletPrometheusMetrics` preset to the agent values, disabled by default, to scrape the kubelet `/metrics` endpoint.

#### Changes from opentelemetry-collector 0.139.6:
- [Feat] Add the `kubeletPrometheusMetrics` preset to scrape the kubelet `/metrics` endpoint on the local node. By default a curated allowlist of kubelet health metrics is kept; set `scrapeAll: true` to keep all kubelet metrics. Kubelet labels are mapped to OpenTelemetry semantic conventions (`namespace` → `k8s.namespace.name`, `pod` → `k8s.pod.name`, `uid` → `k8s.pod.uid`, `container` → `k8s.container.name`, `persistentvolumeclaim` → `k8s.persistentvolumeclaim.name`, `node` → `k8s.node.name`) ; set `semconv: false` to keep raw Prometheus labels. `k8s.node.name` is always set on the resource. The preset is disabled by default.

### v0.0.354 / 2026-10-06

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.5
- [Feat] Enable the `dbSemConv` preset by default on the standard, Windows, and EKS Fargate Kubernetes agents to backfill missing database namespace, collection, and operation attributes before span export and DB metric generation.

#### Changes from opentelemetry-collector 0.139.5:
- [Feat] Add the standalone `dbSemConv` preset with independent `dbNamespace`, `dbCollection`, and `dbOperation` switches. Backfill missing database attributes on source spans before export and DB metric generation, preserving existing values and database-specific handling for Redis indexes, SQL Server instances, Elasticsearch clusters, DynamoDB single-table lists, and Cosmos DB containers. This integration enables the preset by default for the standard, Windows, and EKS Fargate Kubernetes agents; all three DB transformations are enabled by default. The existing `semconv` preset remains independent.

#### Changes from opentelemetry-collector 0.139.4:
- [Feat] Add GCP/GKE support for Infra Explore by enabling the `gcp` detector in the host entity events pipeline when provider is GCP. On GKE this populates `host.type` (machine type) via the Compute API when the runtime identity has `compute.instances.get` (covered by `roles/compute.viewer`).

### v0.0.353 / 2026-10-01

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.3

#### Changes from opentelemetry-collector 0.139.3:
- [Fix] Omit the external HTTP OpAMP server from the minimal Collector config used with Supervisor mode. Supervisor supplies the child Collector's local OpAMP server connection; keeping the external server here caused both `ws` and `http` to be configured.

#### Changes from opentelemetry-collector 0.139.2:
- [Feat] Enable raw configuration reporting by default in direct Fleet Management OpAMP extensions and in the minimal Collector config used by Supervisor mode.

### v0.0.352 / 2026-09-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.1

#### Changes from opentelemetry-collector 0.139.1:
- [Fix] Parse macOS `/var/log/system.log` multiline entries with `regex_parser` in the `macosSystemLogs` preset. `syslog_parser` rejected filelog-grouped stack-trace continuations.

### v0.0.351 / 2026-09-24

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.0

#### Changes from opentelemetry-collector 0.139.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.161.0.
- [Feat] Upgrade Supervisor-based images to v0.15.0.
- [Fix] Keep `presets.ebpfProfiler.offCpuThreshold` accepted for compatibility with existing values files. It currently has no effect because the released profiler image does not include the required `offcpu` extension ([collector-releases#1678](https://github.com/open-telemetry/opentelemetry-collector-releases/issues/1678)). Once the extension is included in a released image, this setting will render its corresponding off-CPU configuration.

#### Changes from opentelemetry-collector 0.138.3:
- [Feat] Enable Fleet Management restart commands by default for Supervisor-managed Collectors, and add the opt-in `presets.fleetManagement.acceptsRestartCommand` setting for direct Collector connections.

### v0.0.350 / 2026-09-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.138.2

#### Changes from opentelemetry-collector 0.138.2:
- [Feat] Add an opt-in `hardenedMode` preset. On Linux, it replaces the `hostMetrics` preset's full host root mount with specific read-only mounts for `/dev`, `/proc`, `/run/udev/data`, and `/sys`. It disables the filesystem scraper by default to avoid reporting the container filesystem as the host root. Other host filesystems can be enabled through `extraVolumes`, `extraVolumeMounts`, and explicit scraper configuration. Existing behavior remains the default.

### v0.0.349 / 2026-09-15

- [Fix] Pin the Apache HTTPD auto-instrumentation image as `apachehttpd` so no-CRD webhook config actually injects the attach init image (`yaml.v2` ignores `apacheHttpd`).

### v0.0.348 / 2026-09-11

- [Chore] Bump autoinstrumentation images already published on GHCR (java `2.30.0` -> `2.31.1`, python `0.64b0` -> `0.65b0`). .NET `1.16.0` and Apache/nginx `1.0.4` are unchanged.

### v0.0.347 / 2026-09-08

- [Chore] Bump chart dependency to opentelemetry-collector 0.138.1

#### Changes from opentelemetry-collector 0.138.1:
- [Feat] Map `initContainers` values into the generated `OpenTelemetryCollector` CR so init containers are honored when `collectorCRD.generate=true`.

### v0.0.346 / 2026-09-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.138.0

#### Changes from opentelemetry-collector 0.138.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.160.0.
- [Feat] Upgrade Supervisor-based images to v0.14.0.
- [Fix] Remove the unsupported `k8sattributes.extract.deployment_name_from_replicaset` option to prevent Collector startup failures.

### v0.0.345 / 2026-09-06

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.26

#### Changes from opentelemetry-ebpf-instrumentation 0.1.26:
- [Change] Bump OBI image to v0.13.0
- [Fix] Note for upgraders: v0.13.0 fixes a group of memory-safety bugs in the socket-layer context propagation. The header injector no longer acts on a leftover message buffer, which could write a `traceparent` into the middle of a TLS stream and reset the instrumented connection; message-buffer reads are bounded by the mapped data window, so a failed pull no longer copies adjacent kernel memory into span payloads, and sends of 8 KiB or more are captured again. Installs running `presets.contextPropagation` should take this image
- [Change] Note for upgraders: `service.name` and `service.namespace` are no longer default metric attributes. They remain resource attributes, so the OTLP metrics this chart exports still carry the service identity and the Coralogix pipeline is unaffected. Prometheus scrapers lose the `service_name` / `service_namespace` labels on application metric series; restore them with `config.data.attributes.extra_group_attributes.app: [service.name, service.namespace]`, or join through `target_info`
- [Change] Note for upgraders: Go runtime metric probes now require the `application_runtime` feature. The `presets.runtimeMetrics` preset already adds it, so a default install keeps Go runtime metrics; installs that configure `metrics.features` by hand must include it
- [Change] Note for upgraders: `error.type` values are unified across spans and metrics, and TCP client/server roles are classified by the local port, which corrects previously swapped roles for same-namespace clients
- [Feature] The image adds runtime metrics for Python, the JVM and Node.js, Aerospike server spans, Go 1.27 support, `db.response.status_code`, `db.namespace` and `server.port` on database duration metrics, `messaging.operation.name` on messaging spans, and IPv6 reverse DNS

### v0.0.344 / 2026-08-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.137.0

#### Changes from opentelemetry-collector 0.137.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.159.0.
- [Fix] Preserve the pre-v0.157.0 per-logical-CPU host metrics behavior by including the `cpu` attribute by default. Set `presets.hostMetrics.cpuAttributes: [state]` to use the new aggregated behavior without the `cpu` attribute.

#### Changes from opentelemetry-collector 0.136.7:
- [Fix] `presets.clusterMetrics.customMetrics`: stop enabling the `k8s.container.status.reason` metric on the `k8s_cluster` receiver.

#### Changes from opentelemetry-collector 0.136.6:
- [Feat] `presets.clusterMetrics.customMetrics`: enable the `k8s.container.status.reason` metric on the `k8s_cluster` receiver. Container state is reported on two independent axes — `waiting` (`CrashLoopBackOff`, `CreateContainerConfigError`, `ImagePullBackOff`) and `terminated` (`Error`, `OOMKilled`, `Completed`) — and only the terminated axis was previously collected, via the `k8s.container.status.last_terminated_reason` resource attribute. Nothing in the emitted data could therefore contradict `k8s.pod.phase`, which reports `Running` for a crash-looping pod by construction: the `Failed` phase requires that no container will be restarted, and `restartPolicy: Always` is mandatory for Deployment/StatefulSet/DaemonSet pods. The existing `k8s.pod.status_reason` metric does not close the gap either — it covers only pod-level terminal reasons (`Evicted`, `NodeAffinity`, `NodeLost`, `Shutdown`, `UnexpectedAdmissionError`). Consumers can now read the live container-level reason directly. Note that the metric is one-hot encoded: every container emits a series for each possible reason at all times, valued `1` for the current reason and `0` for the others, so cardinality is a fixed multiple of container count.

### v0.0.343 / 2026-08-26

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.25

#### Changes from opentelemetry-ebpf-instrumentation 0.1.25:
- [Feature] Enable peer name resolution by default with `name_resolver.sources: [k8s, rdns]`: peer/host IPs resolve to names from the Kubernetes informer metadata and from the DNS answers OBI already captures. Both sources are in-memory and generate no lookups; the active `dns` source stays disabled since it issues blocking PTR queries from the span pipeline

### v0.0.342 / 2026-08-25

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.24

#### Changes from opentelemetry-ebpf-instrumentation 0.1.24:
- [Feature] Add a `presets.runtimeMetrics` preset, exporting application runtime metrics (Go memory limits, completed GC cycles, GOMAXPROCS and GOGC; HotSpot JVM heap used/committed/limit; Node.js event loop). It is enabled by default for every language OBI supports, adding the `application_runtime` metrics feature. `presets.runtimeMetrics.languages` narrows it to a list of detected languages, named as OBI names them, by giving every `discovery.instrument` selector a language-scoped copy carrying the feature, so it never widens the set of instrumented processes; a selector that already sets `languages` is left untouched. Note that Node.js runtime metrics are collected by injecting a JavaScript agent into every discovered Node.js process through the Node.js inspector, and that agent writes progress lines to the process' own stdout: `languages: [go, java]` leaves Node.js processes alone, and `nodejs.enabled: false` turns the injector off entirely
- [Change] The `runtimeMetrics.go.enabled` / `runtimeMetrics.jvm.enabled` values are replaced by `presets.runtimeMetrics`, and runtime metrics are now exported by default. `runtimeMetrics.jvm.samplingInterval` moves to `presets.runtimeMetrics.jvm.samplingInterval`. The previous per-language split was cosmetic: both flags mapped to the single `application_runtime` feature, and the `jvm_runtime_metrics.enabled` key the chart rendered does not exist in the OBI configuration
- [Feature] Add a `presets.logEnricher` preset, injecting the active trace context into the logs written by the instrumented processes. It is disabled by default; enabling it enriches the workloads selected by `config.data.discovery.instrument`, and `presets.logEnricher.plainText.enabled: false` keeps the enrichment to JSON logs only, leaving plain-text output untouched
- [Fix] Enabling `stats` no longer drops application metrics. The chart appended `stats` to an empty feature list, rendering `features: [stats]`, which replaced the OBI default of `[application]`

### v0.0.341 / 2026-08-25

- [Fix] Guard the documented `spanMetrics.transformStatements` `db.namespace` fallbacks on `db.system != nil`. The `server.address`, `network.peer.name` and `net.peer.name` fallbacks also matched plain HTTP and gRPC client spans, giving every outgoing call a `db.namespace` equal to its peer host, both as a `duration_ms_*` / `calls_total` label and on the span itself

### v0.0.340 / 2026-08-24

- [Feat] Bump `opentelemetry-autoinstrumentation` (OpenTelemetry Operator) to chart 0.122.0 / operator 0.158.0.
- [Feat] Add Apache HTTPD and nginx auto-instrumentation defaults that export to the node-local agent via `http://$(OTEL_NODE_IP):4317`.
- [Chore] Bump auto-instrumentation images: Java `2.28.1` → `2.30.0`, Python `0.63b1` → `0.64b0`, .NET `1.15.0` → `1.16.0`, and add Apache HTTPD/nginx `1.0.4`.

### v0.0.339 / 2026-08-23

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.23

#### Changes from opentelemetry-ebpf-instrumentation 0.1.23:
- [Change] Bump OBI image to v0.12.2
- [Fix] `runtimeMetrics.jvm.enabled` now adds the `application_runtime` metrics feature instead of `application_jvm`. The `application_jvm` alias was removed in OBI v0.11.0, so on the new image the previous value produced an unknown feature
- [Change] Note for upgraders: plain-text log enrichment is enabled by default in OBI v0.11.0 and later for every service the log enricher selects, appending space-separated `trace_id=` / `span_id=` fields to non-JSON writes. The chart does not enable the log enricher, so a default install is unaffected; installs that turn it on through `config` can restore the previous behavior with `ebpf.log_enricher.plain_text.enabled: false`
- [Change] Note for upgraders: server-side Redis and Memcached measurements now report `db.server.operation.duration` instead of `db.client.operation.duration`

### v0.0.338 / 2026-08-20

- [Chore] Bump chart dependency to opentelemetry-ebpf-instrumentation 0.1.22

#### Changes from opentelemetry-ebpf-instrumentation 0.1.22:
- [Feature] Add a `presets.annotationFilter` preset, restricting the instrumented workloads by Kubernetes Pod annotation. Enabling it instruments only the Pods annotated `obi.coralogix.com/enabled: "true"`; `mode: exclude` instead skips the Pods annotated `obi.coralogix.com/enabled: "false"`

#### Changes from opentelemetry-ebpf-instrumentation 0.1.21:
- [Fix] Scope the attribute `select` to the `traces` section and include all attributes, instead of adding `gen_ai.*` under `'*'`. The previous `'*'` selector applied to metrics too and, being a non-empty include, replaced the default metric/span attribute set — dropping defaults such as `url.query` from spans. Spans now carry all optional attributes (GenAI payloads included) while metric attributes stay at their defaults.

#### Changes from opentelemetry-ebpf-instrumentation 0.1.20:
- [Fix] Only configure `prometheus_export` when `service.enabled` is set. OBI expires Prometheus metric children only while serving a scrape, so the previous default (endpoint configured, with no Service and no ServiceMonitor) retained every series for the lifetime of the process. The container port follows the same condition.

#### Changes from opentelemetry-ebpf-instrumentation 0.1.19:
- [Fix] ServiceMonitor now honours `serviceMonitor.metrics.endpoint`; the template read `serviceMonitor.endpoint`, so the scrape settings were silently dropped
- [Fix] Mount `/sys/kernel/tracing` whenever context propagation is enabled, not only when `stats.enabled` — the default deployment mounted no tracefs at all
- [Fix] Grant `NET_ADMIN` and mount `/sys/fs/cgroup` for the `network` preset, not only when context propagation is enabled
- [Fix] Container ports no longer render empty or duplicated when `prometheus_export.port` / `internal_metrics.prometheus.port` are unset or equal to the service target ports. The Service, ServiceMonitor and DaemonSet now resolve the effective metrics / internal-metrics ports the same way before comparing them, which also fixes the internal-metrics port being dropped whenever neither `targetPort` override was set
- [Change] The `cgroup` and `tracefs` hostPath volumes now declare `type: Directory`; on a node where the path does not exist the Pod stays `Pending` with a clear event instead of starting with a silently empty mount
- [Feature] Render `podAnnotations` through `tpl`, so they can reference release values
- [Chore] Exclude `tests/` and `examples/` from the packaged chart, and document the `annotations`, `initContainers`, `service.nodePort`, `service.externalIPs`, `service.externalTrafficPolicy` and `service.internalMetrics.nodePort` values the templates already support

### v0.0.337 / 2026-08-18

- [Feat] Set default resource requests and a memory limit for the eBPF instrumentation (OBI) DaemonSet (requests 100m CPU / 512Mi, limit 2Gi) and requests for its k8s cache Deployment (10m CPU / 64Mi). Previously both ran in BestEffort QoS with no bound on memory growth. Values derived from measured per-node usage; no CPU limit is set, as throttling OBI's ring buffer drain drops events.

### v0.0.336 / 2026-08-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.5

#### Changes from opentelemetry-collector 0.136.5:
- [Feat] Add optional `priorityClass.preemptionPolicy` support, allowing created PriorityClasses to use either Kubernetes preemption behavior: `PreemptLowerPriority` or `Never` when explicitly configured.

#### Changes from opentelemetry-collector 0.136.4:
- [Fix] `presets.ebpfProfiler`: stop rendering `tracers` on the `profiling` receiver. The option was removed from the receiver in profiler v0.156.0 ([open-telemetry/opentelemetry-ebpf-profiler#1436](https://github.com/open-telemetry/opentelemetry-ebpf-profiler/pull/1436)), so every profiler pod on appVersion 0.156.0 crash-looped with `'config.Config' has invalid keys: tracers`. The key was rendered unconditionally, so it could not be removed via values either.
- [Feat] `presets.ebpfProfiler.interpreters`: pass per-interpreter configuration through to the receiver, replacing `tracers`. All unwinders stay enabled by default; set e.g. `interpreters.php.disabled: true` to turn one off.
- [Fix] `validate-configs.sh` now validates configs that use the `profiling` receiver against the `otelcol-ebpf-profiler` distribution instead of ignoring them as "unknown type: profiling" under `otelcol-contrib`. This class of breakage was invisible to CI before.

### v0.0.335 / 2026-08-10

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.4

#### Changes from opentelemetry-collector 0.136.4:
- [Fix] `presets.ebpfProfiler`: stop rendering `tracers` on the `profiling` receiver. The option was removed from the receiver in profiler v0.156.0 ([open-telemetry/opentelemetry-ebpf-profiler#1436](https://github.com/open-telemetry/opentelemetry-ebpf-profiler/pull/1436)), so every profiler pod on appVersion 0.156.0 crash-looped with `'config.Config' has invalid keys: tracers`. The key was rendered unconditionally, so it could not be removed via values either.
- [Feat] `presets.ebpfProfiler.interpreters`: pass per-interpreter configuration through to the receiver, replacing `tracers`. All unwinders stay enabled by default; set e.g. `interpreters.php.disabled: true` to turn one off.
- [Fix] `validate-configs.sh` now validates configs that use the `profiling` receiver against the `otelcol-ebpf-profiler` distribution instead of ignoring them as "unknown type: profiling" under `otelcol-contrib`. This class of breakage was invisible to CI before.

### v0.0.334 / 2026-08-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.3

#### Changes from opentelemetry-collector 0.136.3:
- [Fix] Remove trailing whitespace from Helm 4 rendered manifests.

#### Changes from opentelemetry-collector 0.136.2:
- [Feat] Report allocatable pods when the `clusterMetrics` preset is enabled.

#### Changes from opentelemetry-collector 0.136.1:
- [Fix] `presets.spanMetrics.dbMetrics`: recognise the current semantic convention `db.system.name` in addition to the deprecated `db.system`. `filter/db_spanmetrics` previously dropped every span whose `db.system` was unset, which discarded **all** database spans produced by eBPF instrumentation (OBI emits only `db.system.name`), so no `db_calls_total` / `db_duration_ms_*` were ever generated and the Database Catalog stayed empty. The filter now keeps a span when either attribute is present, and `transform/db` — which runs after the filter and is now always wired when `dbMetrics` is enabled — normalises `db.system` from `db.system.name` before any user-supplied `dbMetrics.transformStatements`. The same fix is applied to the compact DB pipeline and to the equivalent `spanMetricsMulti` pipelines.

### v0.0.333 / 2026-08-05

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.0

#### Changes from opentelemetry-collector 0.136.0:

- [Feat] Bump the OpenTelemetry Collector image to v0.156.0.

### v0.0.332 / 2026-07-29

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.5

#### Changes from opentelemetry-collector 0.135.5:
- [Feat] Add `presets.pprofReceiver` preset wrapping the upstream contrib `pprofreceiver` (alpha). Three independent modes: `pull` (annotation-based discovery via `receiver_creator` + `k8s_observer`, scraping `/debug/pprof/*` endpoints on pods opted in with `pprof.coralogix.com/scrape: "true"`), `push` (HTTP server accepting `POST /v1/pprof`, port auto-published on the chart-managed Service), and `self` (in-process self-profiling of the collector). Requires `presets.profilesCollection.enabled = true`.
- [Feat] Apply `presets.profilesCollection` in deployment/statefulset modes as well as daemonset, so the profiles pipeline (and the new pprofReceiver preset) work in cluster-collector deployments. Previously profilesCollection only took effect in daemonset mode.
- [Feat] Add `k8s.pod.uid` as a third `pod_association` source on `k8sattributes/profiles` so pull-mode pprof profiles (where there is no inbound connection IP) can still be enriched with Kubernetes metadata.

### v0.0.331 / 2026-07-24

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.4

#### Changes from opentelemetry-collector 0.135.4:
- [Feat] Default spanMetrics and spanMetricsMulti `seriesExpiration` to `5m` so stale per-dimension series expire and free aggregation slots after a transient cardinality spike.

### v0.0.330 / 2026-07-23

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.3

#### Changes from opentelemetry-collector 0.135.3:
- [Feat] Add `graphql.operation.type` (query/mutation/subscription) as a span-metrics dimension so GraphQL traffic can be aggregated by operation type.

### v0.0.329 / 2026-07-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.2

#### Changes from opentelemetry-collector 0.135.2:
- [Fix] The `semconv` preset now maps the legacy `http.status_code` attribute to `http.response.status_code` so span metrics carry the status code for spans using the old HTTP semantic convention.

### v0.0.328 / 2026-07-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.1

#### Changes from opentelemetry-collector 0.135.1:
- [Feat] Upgrade Supervisor-based images to v0.11.0.

### v0.0.327 / 2026-07-13

- [Chore] Bump OpenTelemetry Operator chart dependency to 0.119.0
- [Feat] Add SDK-only injection support for applications with manual instrumentation

### v0.0.326 / 2026-07-08

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.0

#### Changes from opentelemetry-collector 0.135.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.155.0.
- [Feat] Upgrade Supervisor-based images to v0.10.0.
- [Fix] Restore legacy memory limiter metric names in the rendered collector pipeline for backward compatibility.

### v0.0.325 / 2026-07-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.4

#### Changes from opentelemetry-collector 0.134.4:
- [Fix] Run Windows collectors with the logs collection preset as `NT AUTHORITY\SYSTEM` by default so they can read pod log files.

### v0.0.324 / 2026-07-07

- [Chore] Bump OBI version to 0.10.0.
- [Chore] Updates default `contextPropagation.mode` from "http,tcp" to "headers,tcp"
- [Chore] Fixes typo in default config: `payload_extraction.http.genai.rerank`
- [Chore] Adds `runtimeMetrics.go.enabled` and `runtimeMetrics.jvm.enabled` options (both default `false`) to opt in to the new Go and JVM application runtime metrics
- [Chore] Adds `health_check.port` (default `0`/disabled) to the default OBI config to surface the new pipeline health-check endpoint
- [Chore] Updates `stats.enabled: true` now also adds the "stats" metrics feature to `otel_metrics_export.features`; previously it only mounted tracefs, so stat probes loaded as no-op stubs and no stats metrics were ever exported
- [Chore] Migrates default discovery config from deprecated `services`/`exclude_services` to `instrument`/`exclude_instrument` with glob syntax
- [Chore] Fixes default `k8s_namespace` pattern from `.` (matches any single character) to `".*"` (matches any namespace)

### v0.0.323 / 2026-07-01

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.3

#### Changes from opentelemetry-collector 0.134.3:
- [Fix] The `profilesK8sAttributes` preset now is enabled by default.

### v0.0.322 / 2026-07-01

- [Feat] Add stat metrics option to OBI config, defaults false.

### v0.0.321 / 2026-06-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.2

#### Changes from opentelemetry-collector 0.134.2:
- [Feat] Add per-object startup delays for Kubernetes resource catalog periodic collection to spread initial pull requests.

### v0.0.320 / 2026-06-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.1
- [Feat] Add optional `opentelemetry-autoinstrumentation` support for Java, Python, and .NET workload auto-instrumentation.

#### Changes from opentelemetry-collector 0.134.1:
- [Fix] Use the ECS Coralogix distribution header for all ECS signals and centralize the header mapping in a shared template helper.

### v0.0.319 / 2026-06-23

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.0

#### Changes from opentelemetry-collector 0.134.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.154.0.
- [Feat] Upgrade Supervisor-based images to v0.9.0.

### v0.0.318 / 2026-06-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.133.0

### v0.0.317 / 2026-06-08

- [Feat] Bump the OpenTelemetry Collector image to v0.152.1.

#### Changes from opentelemetry-collector 0.131.9:
- [Breaking] Fix `spanMetricsMulti` to apply the same extra dimensions (including `errorTracking` fallback from `presets.spanMetrics`) to all spanmetrics connectors, and skip auto-added status code dimensions when they are already listed in `extraDimensions`.
- [Breaking] Fix `spanmetrics/default` and routed `spanmetrics/<index>` connectors to match single `spanMetrics` compatibility defaults by setting `add_resource_attributes: true` and `histogram.unit: ms`, required for APM span metrics.

### v0.0.316 / 2026-06-04

- [Fix] Default `tolerations` to `[]` for the centralized `cluster-collector`, `gateway`, and `receiver` Deployments so they only schedule on healthy, untainted nodes instead of tolerating all taints via the previous blanket `operator: Exists`. The agent DaemonSet keeps `operator: Exists` for full node-level telemetry coverage.

### v0.0.315 / 2026-05-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.8

#### Changes from opentelemetry-collector 0.131.8:
- [Fix] Wrap the chart-managed `health_check` extension endpoint in IPv6 bracket notation when `networkMode: ipv6` is used, aligning it with the other IPv6-safe listener endpoints and allowing the collector to start and pass health probes on IPv6-only clusters.

### v0.0.314 / 2026-05-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.7

#### Changes from opentelemetry-collector 0.131.7:
- [Feat] Add optional `transformStatements`, `spanNameReplacePattern`, `dbMetrics`, and `compactMetrics` to the `spanMetricsMulti` preset, matching the single `spanMetrics` preset capabilities. All are opt-in (`dbMetrics` / `compactMetrics` default to off; dimension helpers preserve prior `spanMetricsMulti` behavior unless explicitly configured).

### v0.0.313 / 2026-05-19

- [Chore] Bump OBI version to 0.9.0.
- [Chore] Update OBI configurations with GenAI + jsonrpc + kafka instrumentation

### v0.0.312 / 2026-05-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.6

#### Changes from opentelemetry-collector 0.131.6:
- [Fix] Rewrite chart-owned OTTL statements to use explicit context-prefixed paths, removing collector startup rewrite warnings across transform/filter presets.
- [Fix] Update example-only OTTL snippets to use explicit span attribute paths and regenerate rendered examples.

### v0.0.311 / 2026-05-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.5

#### Changes from opentelemetry-collector 0.131.5:
- [Fix] Switch the `kubernetesAttributes` preset to `k8sattributes.extract.deployment_name_from_replicaset: true`, keeping `k8s.deployment.name` extraction while removing the extra `transform/k8s_attributes` workaround processor.

### v0.0.310 / 2026-05-14

- [Breaking] Enable database sanitization for spans by default when span metrics are generated. See the [About span metrics](https://github.com/coralogix/telemetry-shippers/blob/master/otel-integration/k8s-helm/README.md#about-span-metrics) documentation for details.

### v0.0.309 / 2026-05-14

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.4

#### Changes from opentelemetry-collector 0.131.4:
- [Feat] Unify versioning of all Supervisor-based images and control it from `presets.fleetManagement.supervisor.imageVersion`. Top-level `image.tag` overrides has priority over this.
- [Feat] Upgrade image used by the Supervisor preset to the latest Coralogix Supervised Collector images, v0.6.0.
- [Feat] Add optional `presets.fleetManagement.supervisor.objstoreConfig` support to create and mount a Thanos Objstore ConfigMap, which will be used by the Supervisor.

### v0.0.308 / 2026-05-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.3

#### Changes from opentelemetry-collector 0.131.3:
- [Breaking] Enable byte-sized batching for the Coralogix exporter sending queue by default. The collector can now consume more memory. See the [Coralogix exporter sending queue and batching](https://github.com/coralogix/telemetry-shippers/blob/master/otel-integration/k8s-helm/README.md#coralogix-exporter-sending-queue-and-batching) documentation for details.

### v0.0.307 / 2026-05-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.2

#### Changes from opentelemetry-collector 0.131.2:
- [Feat] Enable `presets.coralogixExporter.keepalive` preset for Coralogix exporter by default.

#### Changes from opentelemetry-collector 0.131.1:
- [Feat] Support forwarding eBPF profiler profiles to a node-local agent with the `otlpExporter` preset, keeping Kubernetes attributes and profile service-name mapping on the standard agent collector.
- [Feat] Add the `x-coralogix-ingress: otlp/v1.10.0` header to Coralogix profile exports.
- [Fix] Match profile Kubernetes attributes by `container.id` before falling back to connection-based pod association.
- [Fix] Scope profile Kubernetes RBAC to the presets that configure `k8sattributes/profiles` and keep OTLP ports controlled by values.

#### Changes from opentelemetry-collector 0.131.0:
- [Feat] Bump OpenTelemetry Collector image to v0.151.0.

### v0.0.306 / 2026-05-11

- [Chore] Update Windows collector image to v0.151.0.
- [Chore] Update target allocator image to v0.150.0.

### v0.0.305 / 2026-05-04

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.1
- [Breaking] eBPF profiler profiles are now sent through the node-local agent `profilesCollection` pipeline for Kubernetes enrichment and Coralogix export. Previously, the profiler sent profiles directly to Coralogix, so installations that customize the profiler or agent profile pipeline should update their configuration to route profiles through the agent.
- [Fix] Keep the eBPF profiler resource detection preset disabled; forwarded profiles are enriched by the node-local agent instead.

#### Changes from opentelemetry-collector 0.131.1:
- [Feat] Support forwarding eBPF profiler profiles to the node-local agent with the `otlpExporter` preset.
- [Feat] Add the `x-coralogix-ingress: otlp/v1.10.0` header to Coralogix profile exports.
- [Fix] Split profile Kubernetes pod association so `container.id` matching is attempted before falling back to connection metadata.
- [Fix] Scope profile Kubernetes RBAC to the presets that configure `k8sattributes/profiles` and keep OTLP ports controlled by values.

### v0.0.304 / 2026-04-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.0

#### Changes from opentelemetry-collector 0.131.0:
- [Feat] Bump OpenTelemetry Collector image to v0.151.0.

### v0.0.303 / 2026-04-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.18

#### Changes from opentelemetry-collector 0.130.18:
- [Fix] Exclude `BOOKMARK` and `ERROR` watch event types from the `k8sobjects/resource_catalog` watch receivers used by the Kubernetes resource catalog presets, reducing non-actionable watch stream noise while preserving normal watch recovery behavior.

### v0.0.302 / 2026-04-29

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.17

#### Changes from opentelemetry-collector 0.130.17:
- [Fix] Convert `supervisor.collector` wrapped collector logs into first-class log records when `presets.logsCollection.includeCollectorLogs` is enabled, preserving the nested collector severity, body, component attributes, and resource attributes instead of leaving them embedded in the outer `msg` string.

### v0.0.301 / 2026-04-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.16

#### Changes from opentelemetry-collector 0.130.16:
- [Feat] Use `connection` pod association for profiling k8sattributes processor

#### Changes from opentelemetry-collector 0.130.15:
- [Fix] Use `syslog_parser` for macOS system log parsing logic.

### v0.0.300 / 2026-04-22

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.14

#### Changes from opentelemetry-collector 0.130.14:
- [Fix] Ensure Coralogix exporter batcher from resource catalog pipeline uses the correct sizer.

#### Changes from opentelemetry-collector 0.130.13:
- [Fix] On-prem Kubernetes (`provider: on-prem` with a K8s distribution) now defaults `resourcedetection/resource_catalog` detectors to `[k8snode]` and `resourcedetection/env` detectors to `[env, k8snode, system]`, restoring the Coralogix Infra Catalog node/pod relationships that broke after the provider-aware change in v0.129.2.

### v0.0.299 / 2026-04-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.12

#### Changes from opentelemetry-collector 0.130.12:
- [Feat] Add optional `presets.coralogixExporter.keepalive` support so the chart only renders shared Coralogix exporter gRPC keepalive settings when explicitly configured.

#### Changes from opentelemetry-collector 0.130.11:
- [Fix] Use the dedicated supervised eBPF profiler image and managed collector executable when `presets.ebpfProfiler` and `presets.fleetManagement.supervisor` are both enabled.

### v0.0.298 / 2026-04-14

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.11

#### Changes from opentelemetry-collector 0.130.11:
- [Fix] Use the dedicated supervised eBPF profiler image and managed collector executable when `presets.ebpfProfiler` and `presets.fleetManagement.supervisor` are both enabled.

### v0.0.297 / 2026-04-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.10

#### Changes from opentelemetry-collector 0.130.9:
- [Fix] Enable byte-sized Coralogix resource catalog exporter queue batching by default.
- [Fix] Bump queue size from 50mib to 200mib in batch queue for resource catalog exporter.

### v0.0.296 / 2026-04-10

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.8

#### Changes from opentelemetry-collector 0.130.8:
- [Fix] Add `IsMap()` guards to `transform/kube-events` processor to prevent `INVALID_ARGUMENT` when a Kubernetes event log body is a plain string

### v0.0.295 / 2026-04-09

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.7

#### Changes from opentelemetry-collector 0.130.7:
- [Feat] Add support for fallback configuration for the Supervisor.

### v0.0.294 / 2026-04-09

- [Change] Bump OBI image to v0.7.1

### v0.0.293 / 2026-04-08

- [Change] Remove unused ports on `opentelemetry-ebpf-profiler` since OTLP receiver is not enabled.

### v0.0.292 / 2026-04-05

- [Change] Bump OBI image to v0.7.0

### v0.0.291 / 2026-04-01

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.6

#### Changes from opentelemetry-collector 0.130.6:
- [Feat] Add target allocator `allocationFallbackStrategy`, `probeSelector`, and `probeNamespaceSelector` chart values for Prometheus CR rendering.

### v0.0.290 / 2026-03-31

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.5

#### Changes from opentelemetry-collector 0.130.5:
- [Feat] For `distribution` `standalone` and `macos`, prepend `cx.application.name` and `cx.subsystem.name` to Coralogix exporter `application_name_attributes` and `subsystem_name_attributes` (before `service.namespace` / `service.name`) so presets such as `filelogMulti` and `prometheusMulti` drive Application/Subsystem when set.

### v0.0.289 / 2026-03-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.4

#### Changes from opentelemetry-collector 0.130.4:
- [Feat] Use Coralogix' custom Supervised Collector image when `presets.fleetManagement.supervisor` is enabled. For now this custom image includes fallback configuration support (local file and S3).

### v0.0.288 / 2026-03-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.3

#### Changes from opentelemetry-collector 0.130.3:
- [Fix] Preserve `telemetry.sdk.*` resource attributes on traces when `reduceResourceAttributes` is enabled in provider-based mode, while continuing to remove them for logs and metrics.

### v0.0.287 / 2026-03-13

- [Chore] Update Windows image to v0.147.0

### v0.0.286 / 2026-03-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.2

#### Changes from opentelemetry-collector 0.130.2:
- [Fix] Pass `command.extraArgs` to the managed Collector through the supervisor `agent.args` configuration instead of appending them to the `opampsupervisor` container command.

### v0.0.285 / 2026-03-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.1

#### Changes from opentelemetry-collector 0.130.1:
- [Feat] Add optional `presets.ebpfProfiler.samplesPerSecond` support that maps to `receivers.profiling.samples_per_second` only when set.

### v0.0.284 / 2026-03-12

- [Chore] Update Target Allocator image to v0.146.0

### v0.0.283 / 2026-03-09

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.0
- [Breaking] The resource attribute `cloud.platform` for Azure VMs changed from `azure_vm` to `azure.vm` and for Azure AKS changed from `azure_aks` to `azure.aks`. Any dashboards, alerts, or other places where these values are used will need to be updated.

#### Changes from opentelemetry-collector 0.130.0:
- [Feat] Bump OpenTelemetry Collector image to v0.147.0.

### v0.0.282 / 2026-03-09

- [Change] Bump OBI image to v0.6.0

### v0.0.281 / 2026-02-26

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.9

#### Changes from opentelemetry-collector 0.129.9:
- [Fix] Ensure `service.profilesSupport` is auto-injected for direct collector runs whenever `profilesCollection` or `ebpfProfiler` presets are enabled, including when fleet management is enabled without supervisor mode, while still avoiding duplicate gates when already provided in `command.extraArgs` or injected by supervisor.

### v0.0.280 / 2026-02-25

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.8

#### Changes from opentelemetry-collector 0.129.8:
- [Fix] Ensure `service.profilesSupport` is automatically enabled for both `profilesCollection` and `ebpfProfiler` presets in both direct collector and supervisor modes, while avoiding duplicate feature-gate arguments when already set via `command.extraArgs`.

#### Changes from opentelemetry-collector 0.129.7:
- [Feat] Extend `ecsAttributesContainerLogs` with `profilesServiceName.enabled` to map profiles `service.name` from ECS resource attributes with fallback order `aws.ecs.task.definition.family` then `aws.ecs.container.name`, wiring the transform only into existing profiles pipelines.

### v0.0.279 / 2026-02-25

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.6

#### Changes from opentelemetry-collector 0.129.6:
- [Fix] AWS resource detection for Deployments/StatefulSets. On EKS clusters where `HttpPutResponseHopLimit=1`, IMDS is not accessible from container pods, causing the EC2/EKS detectors to fail. Deployments/StatefulSets now use the `env` detector with `cloud.provider` and `cloud.platform` attributes injected via `OTEL_RESOURCE_ATTRIBUTES`.
- [Feat] Add top-level `provider` value (aws, gcp, azure, on-prem). When set, overrides inference from distribution. Enables self-managed K8s deployments with distribution="" and explicit provider. Self-managed on AWS uses EC2 detector only (no EKS) for DaemonSets.

#### Changes from opentelemetry-collector 0.129.5:
- [Fix] Use `aws.ecs.cluster.name` instead of `aws.ecs.cluster` for ECS distribution `application_name_attributes` to match the attribute name used by the `awsecscontainermetricsd` receiver.

### v0.0.278 / 2026-02-24

- [Fix] Add default `CORALOGIX_PRIVATE_KEY` secret mapping for `opentelemetry-ebpf-profiler`.

### v0.0.277 / 2026-02-23

- [Chore] Bump coralogix-operator to 2.1.0

### v0.0.276 / 2026-02-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.5

#### Changes from opentelemetry-collector 0.129.5:

#### v0.129.5
- [Fix] Use `aws.ecs.cluster.name` instead of `aws.ecs.cluster` for ECS distribution `application_name_attributes` to match the attribute name used by the `awsecscontainermetricsd` receiver.

### v0.0.275 / 2026-02-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.4

#### Changes from opentelemetry-collector 0.129.4:
- [Fix] Increase the `presets.loadBalancing.k8s.timeout` default to `1m` so Kubernetes resolver users get a longer resolver timeout by default.

### v0.0.274 / 2026-02-10

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.2

### v0.0.273 / 2026-02-06
- [CHORE] Update Windows image to v0.145.0.

### v0.0.272 / 2026-02-06
- [CHORE] Update Target Allocator image to v0.144.0.
- [Feat] Add target allocator e2e test that validates ServiceMonitor metrics ingestion.

### v0.0.271 / 2026-02-05
- [Chore] Bump chart dependency to opentelemetry-collector 0.129.0 (collector image v0.145.0).
- [Fix] Multiline stacktrace parsing fix (via upstream collector update).

### v0.0.270 / 2026-02-04
- [Fix] Use `collection_interval` for prometheus annotation discovery preset receivers (via base chart update).

### v0.0.269 / 2026-02-03
- [Feat] Add an option to disable the collector metrics Prometheus receiver and transform while keeping telemetry readers enabled.
- [Feat] Add prometheus annotation discovery preset for cluster-collector with receiver_creator support for pod and service rules.
- [Change] Enable `collectorMetrics` for the eBPF profiler with `disablePrometheusReceiver: true` by default.
- [Chore] Bump chart dependency to opentelemetry-collector 0.128.18

### v0.0.268 / 2026-01-22
- [Fix] Use the configured `from` field for profiles k8sattributes service annotations.
- [Fix] Fix `deltaToCumulative` preset producing `null` config when no options are set.
- [Fix] Fix `reduceResourceAttributes` preset to only apply custom denylist when no provider is set (backward compatibility mode).

### v0.0.267 / 2026-01-20
- [Fix] Use `instrumentation_scope.name` to detect spanmetrics connector metrics when mapping `otel.status_code` back to `status.code`.
- [Feat] Add Azure-specific transform to set `host.name` from `azure.vm.name` when `host.name` is empty, applied to all pipelines including `logs/resource_catalog` when provider is Azure.

### v0.0.266 / 2026-01-15
- [Fix] Remove unneeded `status_code="STATUS_CODE_UNSET"` label from non-span metrics such as hostmetrics or kubeletmetrics.

### v0.0.265 / 2026-01-15
- [Feat] Add cloud tags collection for Infra Explore by enabling `ec2.tags` and `azure.tags` in the `resourcedetection/entity` processor.
- [Feat] Add Azure cloud support for Infra Explore by mapping `azure.vm.size` to `host.type` in the host entity events pipeline when provider is Azure.

### v0.0.264 / 2026-01-13
- [Fix] Apply `presets.spanMetrics.histogramBuckets` value to `dbMetrics`.

### v0.0.263 / 2026-01-12
- [Feat] Add collector-based eBPF profiler configuration and docs, including OTLP header support.

### v0.0.262 / 2026-01-12
- [Change] Bump OBI image to v0.4.1

### v0.0.261 / 2026-01-08
- [Feature] Ensure new behaviors from span metrics connector, defined behind +connector.spanmetrics.useSecondAsDefaultMetricsUnit, +connector.spanmetrics.excludeResourceMetrics, +spanmetrics.statusCodeConvention.useOtelPrefix feature gates don't break backward compatibility.

1. Added add_resource_attributes: true to maintain resource attributes in span metrics
2. Added histogram.unit: ms to maintain millisecond units for duration metrics
3. Added OTTL transformations to convert new otel.status_code back to old status.code format with STATUS_CODE_* values

- [Feat] Add an `ebpfProfiler` preset that switches to the otelcol-ebpf-profiler distribution, creates a profiles-only pipeline, and wires the profiling receiver. Allows to configure intervals, thresholds, off-CPU, verbosity, tracers.
- [Feat] Add a `profilesK8sAttributes` preset to enrich profiles with Kubernetes attributes and map service.name from labels/metadata.
- [Feat] Add an `otlpExporter` preset to configure an OTLP endpoint with optional headers, plus pipeline selection.

- [Fix] Add missing field service.loadBalancerClass to support setups with AWS ALB Controller

### v0.0.260 / 2026-01-06
- [Fix] Remove unused `k8s_observer` extension from `kubernetesExtraMetrics` preset to avoid unnecessary API server load.

### v0.0.259 / 2026-01-05
- [CHORE] Update Target Allocator image to v0.141.0

### v0.0.258 / 2026-01-05
- [CHORE] Update Windows image to v0.142.0

### v0.0.257 / 2025-12-30
- [CHORE] Bump Collector to 0.142.0

### v0.0.256 / 2025-12-24
- [Feat] Add `provider` field to `reduceResourceAttributes` and `resourceDetection` presets for targeted cloud provider configuration.
- [Bug] Apply `resourceDetection` preset to `profiles`.
- [Feat] Add `dynamicSubsystemName` option to `journaldReceiver` preset to extract subsystem name from systemd unit name or syslog identifier.
- [Fix] Fix `macosSystemLogs` regex pattern to correctly parse multiline log entries.
- [Fix] Fix `macosSystemLogs` dynamic subsystem naming to use `service.name` instead of `cx.subsystem.name`.
- [Fix] Remove `nop` exporter and receiver from `profiles` pipeline when the `supervisor` and `profilesCollection` presets are enabled.

### v0.0.255 / 2025-12-22
- [Feat] Add support for custom pod labels on TargetAllocator pods via `targetAllocator.podLabels`.

### v0.0.254 / 2025-12-19
- [Fix] Add missing `node` to `k8s_observer` for `kubernetesApiServerMetrics` preset.
- [Fix] Add support for combining `profilesCollection` preset with `fleetManagement` preset.

### v0.0.253 / 2025-12-15
- [Feat] Add the `deltaToCumulative` preset to the agent so operators can opt into converting delta metrics before export.

### v0.0.252 / 2025-12-12
- [Feat] Add Context Propagation Mode option to OBI config, defaults to "http,tcp"

### v0.0.251 / 2025-12-12
- [Feat] PullPolicy Configuration for `coralogix-ebpf-profiler` helm chart

### v0.0.250 / 2025-12-12
- [CHORE] Bump Collector to 0.141.0
- [Feat] Add deltaToCumulative preset (disabled by default) to convert metrics from delta temporality to cumulative.
- [Feature] Add service.version to profile attributes when profilesCollection preset is enabled.
- [Feat] Add dynamicSubsystemName option to macosSystemLogs preset to control copying unit name to subsystem name.
- [Fix] Ensure logs/resource_catalog pipeline respects presets for metadata, kubernetesAttributes, and resourceDetection.
- [Fix] Fix logic to correctly respect region.enabled: false in resourceDetection preset.
- [Fix] Align macOS application naming attributes with the standalone distribution by using only service.name.
- [Feat] Allow disabling the resourcedetection/region processor in the resourceDetection preset.
- [Fix] Align macOS subsystem naming attributes with the standalone distribution by using only service.name.

### v0.0.249 / 2025-12-08
- [Feat] Bump OBI to [v0.3.0](https://github.com/open-telemetry/opentelemetry-ebpf-instrumentation/releases/tag/v0.3.0)

### v0.0.248 / 2025-12-08
- [Breaking] Split `kubernetesExtraMetrics` preset: now only handles cAdvisor metrics scraping. API server scraping moved to `kubernetesApiServerMetrics` preset.
- [Feat] Add `kubernetesApiServerMetrics` preset to scrape Kubernetes API server metrics separately from cAdvisor metrics.

### v0.0.247 / 2025-12-02
- [Feat] Enable the `transactions` preset for the otel agent by default.

### v0.0.246 / 2025-12-02
- [Change] Bump OBI image to v0.2.0
- [Fix] Fixes in OBI default config

### v0.0.245 / 2025-12-01
- [Fix] Increase the Supervisor config apply timeout to 30 seconds (previously 5 seconds). This should match the default heartbeat interval.

### v0.0.244 / 2025-11-26
- [Change] Disable database statement sanitization in the span metrics sanitization preset by default. Currently sanitization is over agressive and replaces everything with a *, instead of obfuscating sensitive data.
- [Feat] Add `nodeSelector` option to `targetAllocator` preset.

### v0.0.243 / 2025-11-26
- [Change] Narrow default span metrics database sanitization to SQL, Redis, and Memcached statements.
- [Fix] Grant EndpointSlice RBAC permissions when enabling the Kubernetes resolver for the loadbalancing exporter.

### v0.0.242 / 2025-11-25
- [Feature] add `k8s.container.name` attribute to profiles
- [Feature] update profiler to [v0.0.202547](https://github.com/open-telemetry/opentelemetry-ebpf-profiler/releases/tag/v0.0.202547) to support proto v1.9.0

### v0.0.241 / 2025-11-25
- [Fix] Fix cluster name rendering in Supervisor configuration.

### v0.0.240 / 2025-11-24
- [CHORE] Update Target Allocator image to v0.140.0
- [CHORE] Update Windows image to v0.140.1

### v0.0.239 / 2025-11-21
- [CHORE] Bump Collector to 0.140.1

### v0.0.238 / 2025-11-19
- [Fix] Add the `health_check` extension to the Supervisor minimal Collector configuration.

### v0.0.237 / 2025-11-17
- [Fix] Remove pipelines that have no exporters after presets are applied so limiting `presets.coralogixExporter.pipelines` to a subset no longer leaves invalid empty pipelines.

### v0.0.236 / 2025-11-13
- [Fix] Use new container image in the Supervisor preset hosted in Coralogix' JFrog instance.

### v0.0.235 / 2025-11-12
- [Fix] Default `deployment.environment.name` to `global.clusterName` when the resource detection preset's `deploymentEnvironmentName` stays empty and preserve it when span metrics' compact pipelines drop resource keys so the cluster identity remains set.

### v0.0.234 / 2025-11-11
- [Fix] Keep compact spanmetrics and database histograms by default by setting `dropHistogram` to `false`.
- [Feat] Make the `fleetManagement.supervisor` preset ship a minimal collector config that only wires the OpAMP extension so the supervisor can connect to the Coralogix OpAMP backend.

### v0.0.233 / 2025-11-07
- [Fix] Derive Coralogix application and subsystem names from `service.namespace` and `service.name` when using the standalone distribution.
- [Fix] Emit Coralogix OTLP headers with the `helm-otel-standalone` distribution tag when the standalone distribution is selected.
- [Feat] Add `filelogMulti` preset for configuring multiple filelog receivers with Coralogix resource annotations.
- [Feat] Allow `filelogMulti` receivers to derive Coralogix application and subsystem names from resource attributes after custom operators run.
- [Feat] Allow `additionalEndpoints` option to `coralogixExporter` preset to add additional Coralogix endpoints.
- [Feat] extend opamp extension and resource catalog exporter to support additional endpoints.
- [Feat] Allow `filelogMulti` preset receivers to configure multiline log parsing.
- [Feat] Allow setting custom non-identifying attributes for both supervisor and OpAMP extensions via `fleetManagement.customAttributes` preset.

### v0.0.232 / 2025-10-22
- [Feat] `opentelemetry-ebpf-instrumentation` - Increase http, postgres default buffer sizes, add graphql payload extraction

### v0.0.231 / 2025-10-21
- [Feat] Add `resource/metadata` processor to profiles pipeline when `profilesCollection` preset is enabled.
- [Feat] update `opentelemetry-ebpf-profiler` to commit [0018abf5](https://github.com/open-telemetry/opentelemetry-ebpf-profiler/commit/0018abf5f36d53f38eef235564b0acc42da6f69f) to support proto v1.8.0

### v0.0.230 / 2025-10-20
- [Feat] Add `prometheusMulti` preset for scraping multiple Prometheus targets with optional custom labels.
- [Fix] Emit Prometheus multi-target jobs using the provided target name and only apply CX labels when explicitly configured.
- [Chore] Standalone example enables the `prometheusMulti` preset with contrasting target configurations.
- [Feat] Add `journaldReceiver` preset for systemd journal logs with optional directory, unit, and match filters.
- [Feat] Allow conditional resource attribute removals in the `reduceResourceAttributes` preset via denylist entry conditions.
- [Feat] Add `spanMetricsSanitization` preset to provide span name, URL, and database statement sanitization when span metrics presets are enabled.

### v0.0.229 / 2025-10-16
- [FIX] compact metrics unit name change. compact_duration_count -> compact_duration_ms_count, compact_duration_sum -> compact_duration_ms_sum, db_compact_duration_count -> db_compact_duration_ms_count, compact_duration_sum -> compact_duration_ms_sum
- [Feat] Allow configuring resource detection detectors for environment and cloud metadata.
- [Feat] Add standalone distribution option that binds Prometheus endpoints to 0.0.0.0 and scrapes host metrics from the root filesystem.

### v0.0.228 / 2025-10-14
- [Feat] Enable compact metrics for span-derived database metrics by default.

### v0.0.227 / 2025-10-08
- [Feat] Enable the compact span metrics preset by default.
- [FIX] Route the logs router default path through a continuation stage so extra filelog operators always run and drop the now-redundant export noop stage.

### v0.0.226 / 2025-10-08
- [Feat] Enable the `k8sResourceAttributes` preset for the otel agent by default.

### v0.0.225 / 2025-10-07
- [CHORE] Bump Collector to 0.137.0

### v0.0.224 / 2025-09-24
- [CHORE] Bump Collector to 0.136.0

### v0.0.223 / 2025-09-18
- [Fix] filter k8s node on k8sattributes/profiles processor

### v0.0.222 / 2025-09-16
- [Feat] add spanmetrics.dbMetrics compact option.

### v0.0.221 / 2025-09-10
- [CHORE] Bump Collector to 0.135.0
- [Breaking] Otel Collector metrics have changed otelcol_processor_filter_logs.filtered => otelcol_processor_filter_logs.filtered_ratio, telcol_processor_filter_datapoints.filtered => otelcol_processor_filter_datapoints.filtered_ratio
- [CHORE] Updated Target Allocator to 0.132.0

### v0.0.220 / 2025-09-08
- [CHORE] Bump Collector to 0.134.1

### v0.0.219 / 2025-09-05
- [Feat] Coralogix exporter: add exporter helper settings (retry_on_failure, sending_queue); flatten values to `presets.coralogixExporter.retryOnFailure` and `sendingQueue`; add example and schema support.

### v0.0.218 / 2025-09-03
- [Fix] Fix quoting issue with EKS Fargate `collectionInterval`.
- [Fix] Fix `otel_annotations` field intendation for `k8sattributes/profiles`.
- [Feat] loadBalancing preset: add `pipelines` option to select pipelines (logs, metrics, traces, profiles). Default is ["traces"].
- [Feature] Profiling: add `serviceLabels` and `serviceAnnotations` options to `profilesCollection` preset, to allow for custom service name detection.

### v0.0.216 / 2025-08-29
- [Feat] Add support for EKS Fargate.
- [Feat] Add `eks` detector to `resource/region` processor.
- [Feat] Profiling: improve service name detection by otel conventions.

### v0.0.216 / 2025-08-19
- [Feat] Add Kubernetes service resolver to load balancing preset and required RBAC.

### v0.0.215 / 2025-08-12
- [Fix] Tail sampling values: correct Coralogix preset pipelines syntax.

### v0.0.214 / 2025-08-11
- [Feat] Add affinity, tolerations, and nodeSelector to the `opentelemetry-ebpf-instrumentation` k8s-cache deployment.

### v0.0.213 / 2025-08-08
- [Feat] Update Collector to v0.131.1

### v0.0.212 / 2025-08-07
- [Fix] Resource attributes of the Collector's logs in the `filelog` receiver are correctly set.

### v0.0.211 / 2025-08-07
- [Feat] update `opentelemetry-ebpf-profiler` to commit [b93e1ec4](https://github.com/open-telemetry/opentelemetry-ebpf-profiler/commit/b93e1ec4daedd7063c107162c146e3172de82e6e)
- [Feat] `opentelemetry-ebpf-profiler`: Remove k8s-watcher and redis componentes,
- [Feat] `opentelemetry-ebpf-profiler`: Service name and k8s attributes will be computed in collector using k8sAttributes and transform processors.

### v0.0.210 / 2025-08-07
- [Fix] `profilesCollection` preset correctly adds `coralogix` exporter to `profiles` pipeline.

### v0.0.209 / 2025-08-07
- [Feat] add option to drop compact duration histogram in spanMetrics preset.

### v0.0.208 / 2025-08-05
- [Fix] `headSampling` preset correctly removes `coralogix` exporter from the `traces` pipeline.
- [Feat] Add compactMetrics option to spanMetrics preset.

### v0.0.207 / 2025-08-05
- [Feat] remove `coralogix-ebpf-agent` subchart, as now we recommend using `opentelemetry-ebpf-instrumentation` chart.

### v0.0.206 / 2025-08-04

- [Feat] Add k8sattributes support for profiles.

### v0.0.205 / 2025-07-28
- [Feat] Add support for profiles in the `reduceResourceAttributes` preset.
- [Feat] Add `k8s.container.restart_count` to the `reduceResourceAttributes` preset.

### v0.0.204 / 2025-07-28
- [Feat] Use networkMode in ipv6-values.yaml

### v0.0.203 / 2025-07-24
- [Fix] Correct transform rule for `otelcol_otelsvc_k8s_pod_deleted_ratio` metric.
- [Feat] Remove the attribute `cx.otel_integration.name` through the `reduceResourceAttributes` preset.
- [Feat] Add more attribute coming from auto-instrumentation SDKs to the `reduceResourceAttributes` preset.
- [Feat] Add additional Prometheus transform rules for collector metrics preset.
- [Feat] Fail installation if kubernetesResources preset is enabled in daemonset mode.
- [Feat] Set spanMetrics aggregationCardinalityLimit default to 100000.
- [Feat] Update Collector to v0.130.1
- [Feat] Add `reduceLogAttributes` preset to remove specified log record attributes from collected logs.
- [Fix] Set `error_mode` to `silent` for the transformations of the `reduceResourceAttributes` and `reduceLogAttributes` presets.
- [Feat] Add `host.image.id` to the `reduceResourceAttributes` preset.
- [Fix] `command.name` override put back in place.
- [Fix] `k8sResourceAttributes` preset works correctly when the `fleetManagement` preset is enabled.
- [Feat] The `reduceResourceAttributes` preset now also removes attributes from traces and logs pipelines.
- [Feat] The `reduceResourceAttributes` preset now removes a few more attributes.
- [Fix] Skip prometheus receiver from collectorMetrics preset when PodMonitor or ServiceMonitor is enabled
- [Fix] Remove extra blank lines when rendering container ports
- [Feat] Allow disabling the /var/lib/dbus/machine-id mount via `presets.resourceDetection.dbusMachineId.enabled`
- [Feat] Add transactions preset to group spans into transactions and enable Coralogix transaction processor
- [Feat] Add `networkMode` option to configure IPv4 or IPv6 endpoints
- [Feat] Update Collector to v0.130.0

### v0.0.202 / 2025-07-14
- [Feat] Add E2E test for hostEntityEvents preset.

### v0.0.201 / 2025-07-13
- [Feat] Bump `opentelemetry-ebpf-instrumentation` version to `0.1.2`

### v0.0.200 / 2025-07-10
- [Fix] Remove deprecated match_once key from `spanMetricsMultiConfig` config.

### v0.0.199 / 2025-07-09
- [Feat] add k8s ipv6 support for ebpf-profiler sub-chart, fix ipv6-values.yaml to support change in address fields.

### v0.0.198 / 2025-07-09
- [Fix] Apply `transform/prometheus` rule only for metrics from the Collector itself.

### v0.0.197 / 2025-07-04
- [Feat] Support global `deploymentEnvironmentName` for the resource detection preset.
- [Feat] Update Collector to v0.129.1

### v0.0.196 / 2025-07-03
- [Feat] Add new variable `presets.coralogixExporter.pipelines` as an `array[string]` to allow enabling exporter on 2 pipelines at once. The old variable `presets.coralogixExporter.pipeline` is still available, but deprecated
- [Feat] Add coralogix-operator subchart.

### v0.0.195 / 2025-07-02
- [Fix] Support templating for `presets.resourceDetection.deploymentEnvironmentName`.

### v0.0.194 / 2025-06-27
- [Feat] Upgrade OpenTelemetry Collector to `0.116.1`

### v0.0.193 / 2025-06-22
- [Feat] bump opentelemetry-ebpf-profiler version.

### v0.0.192 / 2025-06-17
- [Feat] bump opentelemetry-ebpf-instrumentation version.

### v0.0.191 / 2025-06-16
- [Fix] Recover metrics `k8s_node_allocatable_cpu__cpu` and `k8s_node_allocatable_memory__By` in `k8sclusterreceiver` on the collector side

### v0.0.190 / 2025-06-15
- [Feat] Add opentelemetry-ebpf-instrumentation subchart.

### v0.0.189 / 2025-06-13
- [Fix] Fix `command` template helper when using the Supervisor preset.

### v0.0.188 / 2025-06-12
- [Fix] Fix `image` template helper when using the Supervisor preset and when using the Collector CRDs.

### v0.0.187 / 2025-06-12
- [Feat] Add an alpha `supervisor` preset under the `fleetManagement` preset
- [Feat] Certain attributes related to the `fleetManagement` preset are now added
  as non-identifying attributes even when `k8sResourceAttributes` preset is disabled.

### v0.0.186 / 2025-06-09
- [Feat] allow `dropManagedFields`, `periodicCollection` and `transformStatements` in preset.kubernetesResources

### v0.0.185 / 2025-06-06
- [Feat] Allow filtering Kubernetes Resources using custom OTTL statements via `presets.kubernetesResources.filterStatements`

### v0.0.184 / 2025-06-06
- [Feat] Use semconv preset in agent instead of hardcoded version in values.yaml
- [Fix] gke/autopilot to not use hostEntity preset and resourceDetection preset.

### v0.0.183 / 2025-06-05
- [Feat] Use newly added presets in windows instead of hardcoding stuff in values.yaml

### v0.0.182 / 2025-06-05
- [Fix] Cluster collector k8scluster shoudl not filter on NODE level
- [Fix] fleetManagement preset automatically injects KUBE_NODE_NAME env variable.
- [Fix] Agent k8scluster should filter on NODE level

### v0.0.182 / 2025-06-05
- [Feat] Use newly added presets in receiver instead of hardcoding stuff in values.yaml

### v0.0.181 / 2025-06-05
- [Fix] Disable Coralogix exporter for tracing pipeline when tail-sampling is used.

### v0.0.180 / 2025-06-04
- [Feat] Use newly added presets instead of hardcoding stuff in values.yaml

### v0.0.179 / 2025-05-30
- [Feat] Use newly added presets instead of hardcoding stuff in values.yaml

### v0.0.178 / 2025-05-22
- [Feat] Update windows and target-allocator image

### v0.0.177 / 2025-05-22
- [Feat] Enable spanmetrics by default

### v0.0.176 / 2025-05-19
- [Feat] Update Collector to v0.126.0
- [Update] `kubeletstatsreceiver`: set `collect_all_network_interfaces` on `pods`

### v0.0.175 / 2025-05-19
- [Fix] Fix utilization metric name and unit in `kubeletMetrics` preset to keep the metrics' backward compatibility for dashboards

### v0.0.174 / 2025-05-16
- [Chore] Remove unnecessary config form values.yaml
- [Feat] Move to jaegerReceiver preset instead of configuring jaeger ports and receivers directly
- [Feat] Move to zipkinReceiver preset instead of configuring zipkin ports and receivers directly
- [Feat] Move to resourceDetection preset instead of configuring resourcedetection manually.

### v0.0.173 / 2025-05-16
- [Chore] Remove unnecessary config form values.yaml

### v0.0.172 / 2025-05-15
- [Feat] Update Collector to v0.125.0
- [Fix] Configure `kubeletstatsreceiver` to enable network metrics collection from all available interfaces on Node level

### v0.0.171 / 2025-05-09
- [Fix] Fix target allocator namespace.
- [Fix] Fix rendering of securityContext and podSecurityContext for Collector CRD.
- [Feat] Add collectorMetrics preset to collect collector's own metrics using Prometheus receiver
- [Feat] Add E2E test for the OTEL Operator

### v0.0.170 / 2025-04-25
- [Feat] Update Collector to v0.124.1
- [Breaking] We are moving to ghcr image registry instead of dockerhub, as OTel doesn't use dockerhub due to rate limits. Ref https://github.com/open-telemetry/opentelemetry-collector-releases/releases/tag/v0.123.1

### v0.0.169 / 2025-04-22
- [Feat] Add scrapeAll metrics support for collector

### v0.0.168 / 2025-04-14
- [Feat] Add db dimensions to spanmetrics
- [Fix] fix dbMetrics use db.collection.name instead of db.collection_name

### v0.0.167 / 2025-04-11
- [Feat] Update Collector to v0.123.0

### v0.0.166 / 2025-04-08
- [Feat] Add ebpf-profiler subchart.

### v0.0.165 / 2025-04-04
- [Feat] Review otel-integration readme

### v0.0.164 / 2025-04-04
- [Feat] Update Collector to v0.122.1

### v0.0.163 / 2025-04-04
- [Feat] Add MongoDB support to coralogix-ebpf-agent.

### v0.0.162 / 2025-04-02
- [Fix] Filter only Pods from standard kubernetes workloads in kubernetesResource presets.

### v0.0.161 / 2025-04-01
- [Fix] Add extraDimensions support for dbMetrics in spanMetrics preset

### v0.0.160 / 2025-03-31
- [Feat] Add extraDimensions support for dbMetrics in spanMetrics preset
- [Fix] Configure hostEntityEvents preset to require hostMetrics preset to be enabled

### v0.0.159 / 2025-03-25
- [Revert] Remove `ebpf-profiler` as a subchart

### v0.0.158 / 2025-03-21
- [Fix] OpentelemetryCollector crd generation

### v0.0.157 / 2025-03-19
- [Feat] Use global k8stest package

### v0.0.156 / 2025-03-17
- [Feat] Enable fleetmanagement preset by default

### v0.0.155 / 2025-03-12
- [Fix] Add missing service_instance_id in metrics
- [docs] Add headsampling docs

### v0.0.154 / 2025-03-12
- [Feat] Update windows image to v0.121.0
- [Feat] Add ebpf-profiler subchart.

### v0.0.153 / 2025-03-06
- [Feat] Update Collector to v0.121.0
- [Feat] Update Target Allocator to v0.119.0
- [Feat] Add headSampling preset to configure probabilistic sampling for traces

### v0.0.152 / 2024-03-05

- [Feat] Allow adding tolerations to coralogix-ebpf-agent

### v0.0.151 / 2024-03-04

- [Fix] Add Bottlerocket support to coralogix-ebpf-agent

### v0.0.150 / 2025-02-28

- [Feat] Upgrade OpenTelemetry Collector to `0.120.0`

### v0.0.149 / 2025-02-27

- [Feat] Upgrade OpenTelemetry Collector to `0.119.0`

### v0.0.148 / 2025-02-20

- [Fix] Filter only Pods from standard kubernetes workloads in kubernetesResource presets.

### v0.0.147 / 2025-02-19

- [Fix] Add error_mode: ignore to transform/semconv.

### v0.0.146 / 2025-02-19

- [Feat] Automatically convert http.request.method to http.method for spans

### v0.0.145 / 2025-02-18

- [Feat] Add agent type and service instance id to Otel Collector metrics
- [Fix] OpenTelemetry Windows error: ImagePullBackOff

### v0.0.144 / 2025-02-18
- [Fix] `spanMetrics.transformStatements` are correctly created even when
  `spanMetrics.dbMetrics` is not enabled.

### v0.0.143 / 2025-02-05

- [Feat] Add support for custom autoscaling mode alongside hpa mode

### v0.0.142 / 2025-02-05

- [Fix] Remove k8s_cluster receiver from Opentelemetry Cluster Collector metrics
  pipeline. The receiver is managed by clusterMetrics preset.

### v0.0.141 / 2025-02-05

- [Fix] Prioritize memory limiter processor in all pipelines.

### v0.0.140 / 2025-02-04

- [Feat] Upgrade OpenTelemetry Collector to `0.118.0`
- [Feat] Upgrade Target Allocator to `0.117.0`

### v0.0.139 / 2025-02-03

- [Feat] Add a startup probe to the cluster collector.

### v0.0.138 / 2025-01-31

- [Feat] Add extraConfig to allow adding extra processors, receivers, exporters, and connectors to the collector.

### v0.0.137 / 2025-01-29

- [Feat] Enable hostEntity and kubernetesResource preset

### v0.0.136 / 2025-01-14

- [Fix] Add missing `source_identifier` to `presets.logsCollection.multilineConfigs`

### v0.0.135 / 2025-01-09

- [Feat] Bump Windows 2019 image to the latest LTSC image for such version
- [:warning: Change][Feat] Bump Collector version in Windows nodes to `0.116.0`
  If you're using the Windows tailsampling values, please see the note about change in behavior in [`the 0.89.0 to 0.90.0 section of UPGRADING.md`](./UPGRADING.md#0089-to-0090).
  The default Windows values is NOT affected..
- [Fix] Update some missing/divergent configuration in the Windows tailsampling values file

### v0.0.134 / 2025-01-09

- [Feat] Upgrade OpenTelemetry Collector to `0.117.0`

### v0.0.133 / 2025-01-09

- [Feat] use v1 entity endpoint for resource catalog

### v0.0.132 / 2025-01-08

- [Feat] add entity interval for objects coming from kubernetesResources preset.

### v0.0.131 / 2025-01-07

- [Feat] Upgrade OpenTelemetry Collector to `0.116.0`

### v0.0.130 / 2025-01-02

- [Fix] Rollback the default host of the metrics telemetry service to the pod's IP.
  If you are using the OpenTelemetry Operator and the Collector CRD, please update
  the Operator to version `0.116.0` or later

### v0.0.129 / 2024-12-31

- [Feat] Add k8s job name plus other pod association rules for the k8s metadata processor

### v0.0.128 / 2024-12-23

- [Feat] add k8s ipv6 only support

### v0.0.127 / 2024-12-20

- [Fix] Make the receiver Collector report as agent type `receiver`
- [Feat] Add fleet management preset configuration to the Windows values files

### v0.0.126 / 2024-12-19

- [Feat] add service.version to spanMetrics and dbMetrics

### v0.0.125 / 2024-12-12

- [Feat] allow deploying of coralogix-ebpf-agent with existing collector

### v0.0.124 / 2024-12-10

- [Feat] remove hostmetrics from the pipeline in default values.yaml, as it is added automatically by the preset

### v0.0.123 / 2024-12-09

- [Fix] remove component.UseLocalHostAsDefaultHost feature gate from windows installations

### v0.0.122 / 2024-12-06

- [Feat] E2E Testing: Added deploying via kubeconfig to spin up telemetrygen. Traces are now tested.
- [Feat] E2E Testing: Added scopes scanning to prevent unwanted otel config changes (e.g. spanmetrics)

### v0.0.121 / 2024-12-05

- [Feat] Bump coralogix-ebpf-agent version to `0.1.5`

### v0.0.120 / 2024-12-05

- [Feat] Bump collector version to `0.115.0`
- [Feat] Bump Target Allocator version to `0.114.0`

### v0.0.119 / 2024-12-05

- [Fix] Target Allocator configmap name conflicting with collector configmap.

### v0.0.118 / 2024-12-04

- [Feat] Add ebpf tracing agent subchart.

### v0.0.117 / 2024-12-03

- [Feat] Adding new configs to the Target Allocator.

### v0.0.116 / 2024-11-29

- [Fix] Change the default value of the metrics telemetry service address to `0.0.0.0:8888`.

### v0.0.115 / 2024-11-28

- [Fix] Make the metrics telemetry service listen on `0.0.0.0` instead of using shell var expansion to resolve the pod IP.

### v0.0.114 / 2024-11-27

- [Feat] Add the `errorTracking` preset. It's enabled by default when `spanMetrics` is also enabled.

### v0.0.113 / 2024-11-21

- [Fix] Setting max_batch_size for logsCollection preset now works on all recombine operators.

### v0.0.112 / 2024-11-06

- [Feat] add ec2/azure resource detecion for kubernetes resource collection.
- [Feat] Add support for scraping cadvisor metrics per node on daemonset

### v0.0.111 / 2024-11-05

- [Feat] add aks/eks/gcp resource detecion for kubernetes resource collection.

### v0.0.110 / 2024-11-04

- [Feat] logsCollection preset allow changing max_batch_size

### v0.0.109 / 2024-10-23

- [Feat] E2E Testing: Populated hostmetrics maps and enable process metrics

### v0.0.108 / 2024-10-22

- [Feat] add dbMetrics option to spanMetrics preset, which is enabled when spanMetrics enabled. You can disable it using spanMetrics.dbMetrics.enabled=false.

### v0.0.107 / 2024-10-08

- [Feat] Upgrading base otel chart to 0.95.1

### v0.0.106 / 2024-10-08

- [Feat] Bump collector version to `0.111.0`

### v0.0.105 / 2024-09-30

- [Breaking] Change spanmetrics to disabled by default, which was enabled by mistake in v0.0.102

### v0.0.104 / 2024-09-26

- [Feat] Bump collector version to `0.110.0`

### v0.0.103 / 2024-09-23

- [Fix] agent_description.non_identifying_attributes expected a map, got 'slice'
- [Fix] Change opamp poll interval to 2 minutes

### v0.0.102 / 2024-09-10

- [Feat] Bump collector version to `0.109.0`
- [Feat] Allow TA to pass static config

### v0.0.101 / 2024-09-05

- [Fix] Fix Tail sampling gateway / receiver k8s attribute collection

### v0.0.100 / 2024-08-30

- [Feat] Bump collector version to `0.108.0`

### v0.0.99 / 2024-08-29

- [Fix] Change central-agent-values.yaml log level to warn
- [Fix] Turn off k8sattributes preset for central collector cluster

### v0.0.98 / 2024-08-29

- [Feat] Add a way to deploy central collector cluster for tail sampling

### v0.0.97 / 2024-08-19

- [Fix] ignore process name not found errors for hostmetrics process preset

### v0.0.96 / 2024-08-16

- [:warning: CHANGE] [FEAT] Bump collector version to `0.107.0`. Old way of providing environment variables in the collector configuration has been removed. If you are providing your own environment variables that are being expanded in the collector configuration, be sure to use the recommended syntax (for example with `env` prefix - `${env:ENV_VAR}` or `${ENV_VAR}` instead of just `$ENV_VAR`). For more information see previous [upgrading guide](https://github.com/coralogix/telemetry-shippers/blob/master/otel-integration/UPGRADING.md#0084-to-0085).
- [FIX] Restore previously mistakenly changed default log level to `warn`.

### v0.0.95 / 2024-08-14

- [Feat] add k8s.cluster.name to entity events

### v0.0.94 / 2024-08-07

- [Feat] add support for configuring scrape interval for target allocator prometheus custom resource
- [CHORE] - Updated target allocator version to 0.105.0 in values.yaml

## v0.0.93 / 2024-08-06

- [Feat] Add more defaults for fleet management preset

## v0.0.92 / 2024-08-05

- [Feat] add more system attributes to host entity event preset
- [Feat] Add fleet management preset

## v0.0.91 / 2024-08-05

- [Feat] add more attributes to host entity event preset

## v0.0.90 / 2024-07-31

- [:warning: CHANGE] [FEAT] Bump collector version to `0.106.1`. If you're using your custom configuration that relies on implicit conversion of types, please see the note about change in behavior in the [`UPGRADING.md`](./UPGRADING.md)
- [Fix] Mute process executable errors in host metrics

### v0.0.89 / 2024-07-29

- [Feat] add host entity event preset

### v0.0.88 / 2024-07-26

- [Feat] add kubernetes resource preset

### v0.0.87 / 2024-07-18

- [FEAT] Add process option to hostmetrics preset to scrape process metrics.

### v0.0.86 / 2024-07-08

- [FEAT] Update Windows collector image to `0.104.0`
- [FEAT] Update values file to be in sync with Linux agents.

### v0.0.85 / 2024-07-03

- [:warning: CHANGE] [FEAT] Bump collector version to `0.104.0`. If you are providing your own environemnt variables that are being expanded in the collector configuration, be sure to use the recommended syntax with the `env:` prefix (for example: `${env:ENV_VAR}` instead of just `${ENV_VAR}`). For more information see [here](https://github.com/open-telemetry/opentelemetry-collector-contrib/releases/tag/v0.104.0). The old way of setting environment variables will be removed in the near future.

### v0.0.84 / 2024-06-26

- [Fix] Add azure to resource detection processor

### v0.0.83 / 2024-06-26

- [Fix] Add cluster.name and resource detection processors to gateway-collector metrics

### v0.0.82 / 2024-06-26

- [Fix] Add k8s labels to gateway-collector metrics

### v0.0.81 / 2024-06-26

- [Fix] Allow configuring max_unmatched_batch_size in multilineConfigs. Default is changed to max_unmatched_batch_size=1.
- [Fix] Fix spanMetrics.spanNameReplacePattern preset does not work

### v0.0.80 / 2024-06-20

- [BREAKING] logging exporter is removed from default exporters list, since collector 0.103.0 removed it.

### v0.0.79 / 2024-06-06

- [FEAT] Update Target Allocator version to 0.101.0

### v0.0.78 / 2024-06-06

- [FEAT] Bump Collector to 0.102.1
- [FIX] Important: This version contains fix for cve-2024-36129. For more information see https://opentelemetry.io/blog/2024/cve-2024-36129/

### v0.0.77 / 2024-06-05

- [FIX] Fix target allocator add events and secrets permission

### v0.0.76 / 2024-06-03

- [FEAT] Add Kubernetes metadata to otel collector metrics

### v0.0.75 / 2024-06-03

- [FEAT] Add status_code to spanmetrics preset

### v0.0.74 / 2024-05-28

- [FEAT] Bump Collector to 0.101.0
- [FEAT] Allow setting dimensions to spanMetricsMulti preset

### v0.0.73 / 2024-05-28

- [FEAT] Bump Helm chart dependencies.
- [FEAT] Allowing loadBalancing presets dns configs (timout and resolver interval).

### v0.0.72 / 2024-05-16

- [FEAT] Bump Collector to 0.100.0
- [FEAT] Add container CPU throttling metrics
- [FEAT] Add k8s_container_status_last_terminated_reason metric to track OOMKilled events.

### v0.0.71 / 2024-05-06

- [Fix] reduceResourceAttributes preset will now work when metadata preset is manually set in processors.

### v0.0.70 / 2024-04-29

- [FEAT] Bump Collector to 0.99.0.
- [BREAKING] GRPC/HTTP client metrics are now reported only when using `detailed` level.

### v0.0.69 / 2024-04-17

- [Fix] When routing processor with batch is used make sure routing processor is last.

### v0.0.68 / 2024-04-04

- [FEAT] Add config for metrics expiration in span metrics presets
- [FEAT] Bump Collector to 0.97.0

### v0.0.67 / 2024-04-02

- [FIX] Operator generate CRD missing environment variables
- [FEAT] Add new reduceResourceAttributes preset, which removes uids and other unnecessary resource attributes from metrics.

### v0.0.66 / 2024-03-26

- [FEAT] add spanMetricsMulti preset, which allows to specify histogram buckets per application.

### v0.0.65 / 2024-03-19

- [FIX] logsCollection preset make force_flush_period configurable and disable it by default.

### v0.0.64 / 2024-03-15

- [FIX] Add logsCollection fix for empty log lines.

### v0.0.63 / 2024-03-12

- [FIX] Use default processing values for `tailsamplingprocessor`
- [FIX] Remove duplicated `tailsamplingprocessor` configuration; keep it only in the `tail-sampling-values.yaml` file

### v0.0.62 / 2024-03-07

- [:warning: CHANGE] [CHORE] Update collector to version `0.96.0`. If you are using the deprecated `spanmetricsprocessor`, please note it is no longer available in version `0.96.0`. Please use `spanmetricsconnector` instead or use our [span metrics preset](https://github.com/coralogix/telemetry-shippers/tree/master/otel-integration/k8s-helm#about-span-metrics)
- [CHORE] Update Windows collector image and version `0.96.0`
- [CHORE] Use the upstream image of target allocator instead of custom fork

### v0.0.61 / 2024-03-06

- [FEAT] Add support for multiline configs based on namespace name / pod name / container name.

### v0.0.60 / 2024-03-01

- [FEAT] Configure batch processor sizes with hard limit 2048 units
- [FIX] Ensure batch processors is always last in the pipeline

### v0.0.59 / 2024-03-01

- [CHORE] Add otel-integration version header to coralogix exporter

### v0.0.58 / 2024-02-21

- [Fix] Change default spanmetrics connector's buckets and extra dimensions.

### v0.0.57 / 2024-02-21

- [Fix] Bump otel-gateway's otlp server grpc request size limit to 20 mib

### v0.0.56 / 2024-02-13

- [CHORE] Bump windows image to 0.93.0 for windows values files.
- [Feat] Add example of windows tail sampling.

### v0.0.55 / 2024-02-12

- [Feat] Change default to enable collector logs.

### v0.0.54 / 2024-02-09

- [CHORE] Pull upstream changes
- [CHORE] Bump Collector to 0.93.0
- [Fix] Go memory limit fixes
- [Feat] Log Collector retry on failure enabled.

### v0.0.53 / 2024-02-07

- [FIX] Fix warning about overwrite in traces pipeline in cluster collector sub-chart.

### v0.0.52 / 2024-02-05

- [FEAT] Optionally allow users to use tail sampling for traces.

### v0.0.51 / 2024-02-05

- [FIX] Fix Target allocator endpoint slices permission issue.

### v0.0.50 / 2024-01-18

- [FEAT] Add global metric collection interval. This **changes** the default value of collection interval for all receivers to `30s` by default.
- [FIX] Suppress generation of `service.name` from collector telemetry.

### v0.0.49 / 2024-01-18

- [CHORE] Update Windows collector image to `v0.92.0`.
- [CHORE] Sync changes from main values file with Windows agent values file.

### v0.0.48 / 2024-01-17

- [FEATURE] Add support for specifying histogram buckets for span metrics preset.
- [CHORE] Update collector to `v0.92.0`.

### v0.0.47 / 2024-01-16

- [FIX] Suppress generation of `service.instance.id` from collector telemetry.

### v0.0.46 / 2024-01-11

- [CHORE] Update Windows collector image to `v0.91.0`
- [FIX] Disable unsued tracing pipeline in cluster collector

### v0.0.45 / 2024-01-05

- [FIX] Fix target allocator resources not being applied previously.
- [FIX] Bump target allocator to fix issues with allocator not allocating targets on cluster scaling.

### v0.0.44 / 2023-12-13

- [CHORE] Update collector to `v0.91.0`.
- [FEATURE] Remove memoryballast and enable GOMEMLIMIT instead. This should significantly reduce memory footprint. See https://github.com/open-telemetry/opentelemetry-helm-charts/issues/891.

### v0.0.43 / 2023-12-12

- [FIX] Use correct labels for target allocator components.
- [CHORE] Specify replica parameter for target allocator.

### v0.0.42 / 2023-12-11

- [CHORE] Update collector to `v0.90.1`.
- [FEATURE] Add feature to scrape Prometheus CR targets with target allocator.

### v0.0.41 / 2023-12-06

- [FIX] Enable Agent Service for GKE Autopilot clusters.

### v0.0.40 / 2023-12-01

- [FEATURE] Add support for GKE Autopilot clusters.

### v0.0.39 / 2023-11-30

- [FIX] Fix cluster collector k8sattributes should not filter on node level.

### v0.0.38 / 2023-11-28

- [FIX] Fix k8s.deployment.name transformation, in case the attribute already exists.
- [FIX] Kubelet Stats use Node IP instead of Node name.

### v0.0.37 / 2023-11-27
- [:warning: BREAKING CHANGE] [FEATURE] Add support for span metrics preset. This replaces the deprecated `spanmetricsprocessor` with `spanmetricsconnector`. The new connector is disabled by default, as opposed the replaces processor. To enable it, set `presets.spanMetrics.enabled` to `true`.

### v0.0.36 / 2023-11-15
- [FIX] Change statsd receiver port to 8125 instead of 8127

### v0.0.35 / 2023-11-14
- [FEATURE] Adds statsd receiver to listen for metrics on 8125 port.

### v0.0.34 / 2023-11-13
- [FIX] Remove Kube-State-Metrics receive_creator, which generated unnecessary configuration.

### v0.0.33 / 2023-11-08
- [FIX] Remove Kube-State-Metrics, as K8s Cluster Receiver provides all the needed metrics.

### v0.0.32 / 2023-11-03
- [FIX] Ensure correct order of processors for k8s deployment attributes.

### v0.0.31 / 2023-11-03
- [FIX] Fix scraping Kube State Metrics
- [CHORE] Update Collector to 0.88.0 (v0.76.0)
- [FIX] Fix consistent k8s.deployment.name attribute

### v0.0.30 / 2023-10-31
- [FEATURE] Add support for defining priority class

### v0.0.29 / 2023-10-31
- [FIX] Fix support for openshift

### v0.0.28 / 2023-10-30
- [CHORE] Update Collector to 0.87.0 (v0.75.0)

### v0.0.27 / 2023-10-30
- [CHORE] Update Collector to 0.86.0 (v0.74.0)

### v0.0.26 / 2023-10-30
- [CHORE] Upgrading upstream chart. (v0.73.7)

### v0.0.25 / 2023-10-26
- [CHORE] Remove unnecessary cloud resource detector configuration.

### v0.0.24 / 2023-10-26
- [FIX] service::pipelines::logs: references exporter "k8sattributes" which is not configured

### v0.0.23 / 2023-10-26
- [FEATURE] Add k8sattributes and resourcedetecion processor for logs and traces in agent.

### v0.0.22 / 2023-10-24
- [FEATURE] Add support for Windows node agent

### v0.0.21 / 2023-10-11

- [FIX] Fix missing `hostNetwork` field for CRD-based deployment
- [CHORE] Simplfy CRD override - put into a separate file

### v0.0.20 / 2023-10-06

- [CHORE] Bump Collector to 0.85.0

### v0.0.19 / 2023-10-05

- [CHORE] Bump Collector to 0.84.0

### v0.0.18 / 2023-10-04

- [FIX] hostmetrics don't scrape /run/containerd/runc/* for filesystem metrics

### v0.0.17 / 2023-09-29

- [FIX] Remove redundant `-agent` from `fullnameOverride` field of `values.yaml`

### v0.0.16 / 2023-09-28

- [FIX] Remove `k8s.pod.name`,`k8s.job.name` and `k8s.node.name` from subsystem attribute list

### v0.0.15 / 2023-09-15

- [FIX] Set k8s.cluster.name to all signals.
- [CHORE] Upgrading upstream chart. (v0.71.2)

### v0.0.14 / 2023-09-04

- [CHORE] Upgrading upstream chart. (v0.71.1)

### v0.0.13 / 2023-08-22

- [FIX] Change `k8s.container.name` to `k8s.pod.name` attribute

### v0.0.12 / 2023-08-21

- [FEATURE] Support host.id from system resource detector.

### v0.0.11 / 2023-08-18

- [CHORE] Upgrading upstream chart. (v0.71.0).
- [CHORE] Update Opentelemetry Collector 0.81.0 -> 0.83.0.
- [CHORE] Merges changes from upstream.

### v0.0.10 / 2023-08-14

- [FEATURE] Add CRD generation feature
- [FEATURE] Add MySQL preset

### v0.0.9 / 2023-08-11

- [CHORE] Upgrading upstream chart. (v0.70.1)

### v0.0.8 / 2023-08-11

- [CHORE] Upgrading upstream chart. (v0.69.0)

### v0.0.7 / 2023-08-11

- [FEATURE] Align `cx.otel_integration.name` with the new internal requirements

### v0.0.6 / 2023-08-08

- [CHORE] Bump Coralogix OpenTelemetry chart to `0.68.0`
- [FEATURE] Make `k8s.node.name` label the target node for Kubernetes node info metric

### v0.0.5 / 2023-08-04

- [FIX] Fix `kube-event` transfrom processor configuration to correctly filter log body keys

### v0.0.4 / 2023-08-03

- [FEATURE] Add cluster metrics related to allocatable resources (CPU, memory)
- [CHORE] Remove unused `cx.otel_integration.version` attribute
- [CHORE] Remove unused `enabled` parameter on `kube-state-metrics` config

### v0.0.3 / 2023-08-02

- [CHORE] Bump Coralogix OpenTelemetry chart to `0.67.0`

### v0.0.2 / 2023-08-02

- [FEATURE] Add `k8s.node.name` resource attribute to cluster collector
- [FEATURE] Override detection for cloud provider detectors
- [BUG] Fix ports configuration

### v0.0.1 / 2023-07-21

- [FEATURE] Add new chart
