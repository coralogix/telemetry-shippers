# Changelog

## otel-macos-standalone

### v0.0.96 / 2026-12-28

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.11

#### Changes from opentelemetry-collector 0.145.11:
- [Feat] `presets.kubernetesResources`: collect Karpenter NodePools (`nodepools`, group `karpenter.sh`) and EC2NodeClasses (`ec2nodeclasses`, group `karpenter.k8s.aws`) by default, and add the matching ClusterRole rules. Set `presets.kubernetesResources.karpenter.enabled` to `false` to opt out. `spec.userData` and all annotations are removed from EC2NodeClasses, since user data can hold secrets and tools such as `kubectl apply` copy it into annotations. Clusters without Karpenter skip both kinds. Restart the collector if Karpenter is installed later.

### v0.0.95 / 2026-12-28

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.10

#### Changes from opentelemetry-collector 0.145.10:
- [Feat] Add `queryPlans.runningLimit` to `presets.dbMonitoring.postgresql[]`: the maximum number of running statements to plan on each collection, in each selected database. The default stays 10.

#### Changes from opentelemetry-collector 0.145.9:
- [Feat] Add `presets.otlpReceiver.invalidUTF8` with policies `none` (default), `sanitize` and `reject`. Collector 0.166.0 or later can replace malformed UTF-8 with U+FFFD and forward the full request or reject affected items and report partial success.

### v0.0.94 / 2026-12-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.8

#### Changes from opentelemetry-collector 0.145.8:
- [Fix] Preserve custom health check endpoint ports when selecting the distribution-specific listen address. Configure probe ports to match custom health check ports.

#### Changes from opentelemetry-collector 0.145.7:
- [Fix] `presets.spanMetrics` and `presets.spanMetricsMulti`: copy `db.system.name` into `db.system` before the span metrics connectors, so spans that follow the current database semantic conventions get `db_system` on `calls_total` and `duration_ms_*`, as they already do on the `db_*` span metrics.

### v0.0.93 / 2026-12-21

- [Fix] Install OpenTelemetry Collector Contrib v0.167.0 by default with the macOS launchd script.

### v0.0.92 / 2026-12-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.6

#### Changes from opentelemetry-collector 0.145.6:
- [Fix] `config/db-monitoring/postgresql-explain.sql`: the plan functions read `pg_stat_statements` from the schema its extension is installed in, so they work when `schemas` leaves out that schema or the extension has its own schema. Before, they failed on every call with `relation "pg_stat_statements" does not exist`. The script grants `owner` `USAGE` on that schema when `owner` lacks it. If the extension is missing, the script stops with an error before it creates anything. Run the script again to update installed functions.

### v0.0.91 / 2026-12-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.5

#### Changes from opentelemetry-collector 0.145.5:
- [Fix] Enable raw configuration reporting through the OpAMP Supervisor in both minimal and full Collector configurations.

### v0.0.90 / 2026-12-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.4

#### Changes from opentelemetry-collector 0.145.4:
- [Docs] Include the client host in the recommended PostgreSQL log prefix and document how to enable successful login logs.

#### Changes from opentelemetry-collector 0.145.3:
- [Feat] `presets.dbMonitoring.postgresql[].instanceId` also accepts a structured identity that enables exactly one of `aws` (from `arn`, `endpoint`, or `attributes`) or `kubernetes` (cluster, namespace, and a StatefulSet, Deployment, or DaemonSet name, with fallbacks to the chart's cluster name and the host's service DNS name). The preset derives `cx.db.instance.id` and the matching resource attributes, so targets no longer need to repeat them in `resourceAttributes`. String values keep working unchanged.
- [Fix] `presets.logsCollection.postgresql`: build `cx.db.instance.id` from any owning workload (StatefulSet, Deployment, or DaemonSet) instead of StatefulSets only.

### v0.0.89 / 2026-12-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.2

#### Changes from opentelemetry-collector 0.145.2:
- [Feat] Add `presets.logsCollection.postgresql.enabled` to recombine multiline PostgreSQL server logs and route opted-in pods' stderr with the `cx.source.integration.type: db-logs` resource attribute.

### v0.0.88 / 2026-12-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.145.1

#### Changes from opentelemetry-collector 0.145.1:
- [Breaking] Remove `presets.dbMonitoring.postgresql[].rdsLogs` and the RDS CloudWatch auto-explain pipeline. Configure RDS log collection through the separate CloudWatch integration. Its handling of auto-explain plans has not been verified. PostgreSQL/RDS metrics, activity, query events, SQL-based estimated plans, catalog, and AWS IAM authentication remain supported.
- [Change] Route database activity and statement records with the `cx.source.integration.type` resource attribute and the standard Coralogix exporter. Catalog records continue to use metadata routing and preserve any existing integration type without adding one. Remove the database integration header; remove any manually configured copies when upgrading.

#### Changes from opentelemetry-collector 0.145.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.167.0.
- [Feat] Upgrade Supervisor-based images to v0.22.0.

### v0.0.87 / 2026-12-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.4

#### Changes from opentelemetry-collector 0.144.4:
- [Change] `presets.dbMonitoring.postgresql`: each target now has small ingest pipelines that tag the target and forward to one shared pipeline per kind (metrics, queries, activity, plans, catalog) through `forward` connectors: `forward/db_monitoring_postgresql` carries metrics and query logs, and `forward/db_monitoring_postgresql_<kind>` carries activity, plans and catalog. The shared processors (semconv, prepare, redaction, cleanup) run once for all targets instead of once per target. RDS plans keep their own pipeline.
- [Change] `presets.dbMonitoring.postgresql`: the activity query now skips the excluded users (`excludeUsers`, or the collector login, `otel`, `rdsadmin` and `otel_catalog` by default) in SQL. Sessions with no user, such as autovacuum workers, are kept. The `own_queries` filter processor now only runs on query samples, top queries and RDS logs, and plans no longer go through it.
- [Feat] `presets.dbMonitoring.postgresql[].queryPlans`: add `topFunction` and `runningFunction` to call plan functions installed under other names. They take lowercase `schema.function` names and default to `otel.explain_top` and `otel.explain_running`. The plan queries now quote the schema and function names.
- [Feat] Add the `db-monitoring-receivers` example. It sets `collectionInterval`, `initialDelay`, and `timeout` for every PostgreSQL receiver, and overrides native receiver options through `config`.
- [Breaking] `presets.dbMonitoring`: fail at render time in `daemonset` mode. Every node would query the same databases, and the daemonset config dropped all DB monitoring pipelines. Use `deployment` or `statefulset` mode.

### v0.0.86 / 2026-12-14

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.3

#### Changes from opentelemetry-collector 0.144.3:
- [Breaking] `presets.dbMonitoring`: remove MySQL support. `presets.dbMonitoring.mysql` is no longer accepted; only PostgreSQL targets are supported. The separate `presets.mysql` preset is unchanged.

### v0.0.85 / 2026-12-11

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.2

#### Changes from opentelemetry-collector 0.144.2:
- [Feat] Add opt-in `presets.clusterMetrics.containerStatusReason.enabled` to collect `k8s.container.status.reason`. It is disabled by default and emits nine reason series per container.

#### Changes from opentelemetry-collector 0.144.1:
- [Change] `presets.dbMonitoring.postgresql[].queryPlans`: collect PostgreSQL estimated plans through the `otel.explain_top` and `otel.explain_running` functions, shipped in `config/db-monitoring/postgresql-explain.sql` (PostgreSQL 16 or later). The functions plan as the table owner, so the monitoring role needs only `pg_monitor`. The script grants `pg_read_all_stats` to the table owner. The functions skip statements of the collector login and of every role it can switch to, and skip statements on locked tables. Like the receiver, they repair `EXTRACT($1 FROM x)` and typed literals such as `interval $1` before planning. Quoted values in plans are masked. Set `schemas` when installing to plan statements that use unqualified names outside `public`. Plans are not linked to traces, because `pg_stat_statements` keeps only the first execution's text. Plans are `db.server.query_plan` events with `db.plan.source` set to `statements` or `activity`, sent through the slow queries exporter. The collector calls a function only when it is installed and the login can run it, so a missing function gives no plans and no errors. On by default: plans appear once a DBA installs the functions.
- [Change] `presets.dbMonitoring`: for `auth.aws_iam` targets with an RDS endpoint, add `cloud.region` and `aws.rds.db_instance_identifier` (instance endpoints) or `aws.rds.db_cluster_identifier` (cluster writer and reader endpoints) to all of the target's telemetry, parsed from the endpoint. `resourceAttributes` override them.
- [Breaking] Stop the PostgreSQL receiver's own EXPLAIN for top queries and remove `topQueries.planCacheTTL` for PostgreSQL targets.

### v0.0.84 / 2026-12-10

- [Chore] Align the chart version with otel-linux-standalone. No functional changes.

### v0.0.83 / 2026-12-08

- [Chore] Bump chart dependency to opentelemetry-collector 0.144.0

#### Changes from opentelemetry-collector 0.144.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.166.0.

### v0.0.82 / 2026-12-04

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.14

#### Changes from opentelemetry-collector 0.143.14:
- [Change] Enable query samples, top queries with estimated plans, and catalog snapshots by default for PostgreSQL and MySQL. PostgreSQL also enables activity snapshots and shows idle sessions for one collection interval after they become idle. Server logs are opt-in.
- [Feat] Default the cloud provider and platform for RDS and Aurora on PostgreSQL and MySQL. With IAM auth, discover the AWS instance ID and engine for instance catalog records, with fallbacks in `resourceAttributes`. Link instance and schema records using the same region and the direct endpoint ID or `instanceId`.
- [Feat] Report client connections with `database`, `user`, and `state` labels in `db.server.connection.count` for PostgreSQL and MySQL. Tag DB monitoring exports with `cx-source-integration-type=infra-monitoring-db`.
- [Feat] Reject shared DB monitoring exporters at render time when they can tag other telemetry with the DB monitoring header.

### v0.0.81 / 2026-12-03

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.13

#### Changes from opentelemetry-collector 0.143.13:
- [Feat] `presets.profilesAnnotationFilter`: select which workloads are profiled by Kubernetes Pod annotation. Enabling it keeps only the Pods annotated `profiling.coralogix.com/enabled: "true"`; `mode: exclude` instead drops the Pods annotated `"false"`. Every condition is scoped to the eBPF profiler's instrumentation scope, so profiles from SDK profilers on the same pipeline are never filtered.
- [Fix] Resolve merge with main (batching move to exporter queues, k8sControlPlaneMetrics semconv) and regenerate examples for `0.143.13`.

### v0.0.80 / 2026-12-02

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.12

#### Changes from opentelemetry-collector 0.143.12:
- [Feat] Add `presets.k8sControlPlaneMetrics.semconv` (default `true`), which maps raw Prometheus labels on control-plane metrics (`namespace`, `pod`, `uid`, `container`, `persistentvolumeclaim`, `node`) to OpenTelemetry semantic conventions (`k8s.namespace.name`, `k8s.pod.name`, `k8s.pod.uid`, `k8s.container.name`, `k8s.persistentvolumeclaim.name`, `k8s.node.name`) through a new `transform/control_plane_metrics` processor, matching the `kubeletPrometheusMetrics` preset. Set `semconv: false` to keep the raw Prometheus label names.

### v0.0.79 / 2026-12-02

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.11

#### Changes from opentelemetry-collector 0.143.11:
- [Change] Move preset-managed batching from the `batch` processor to exporter queues. The load-balancing and OTLP presets expose queue settings and default to byte-based batching with a 2 MiB cap. See the [batch preset migration guide](https://github.com/coralogix/opentelemetry-helm-charts/blob/5b992aa7eee5b1e2ea0f22e2b4bb3da6156a7181/charts/opentelemetry-collector/UPGRADING.md#migrate-from-the-batch-preset).

### v0.0.78 / 2026-11-26

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.10

#### Changes from opentelemetry-collector 0.143.10:
- [Feat] Add MySQL targets to the DB monitoring preset for engine metrics, table health, and catalog snapshots.
- [Feat] Add MySQL top queries, samples, optional estimated-plan events, and self-hosted server logs.
- [Fix] Preserve the MySQL hash that links query events to separate execution plans.
- [Feat] Support AWS IAM for native MySQL receivers and separate password credentials for MySQL SQL receivers.

### v0.0.77 / 2026-11-25

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.9
- [Fix] Install Collector v0.165.0 to support the generated config.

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

### v0.0.76 / 2026-11-24

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.6

#### Changes from opentelemetry-collector 0.143.6:
- [Feat] Add PostgreSQL multixact age to database health metrics and server start time to catalog events. Include table options in schema snapshots and report zero variants for empty databases.

### v0.0.75 / 2026-11-23

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.5

#### Changes from opentelemetry-collector 0.143.5:
- [Feat] Add the opt-in `dbMonitoring` preset for named PostgreSQL targets. Collect performance, health, and table metrics, with optional query samples, top queries, and catalog events. Support password environment variables, TLS, and database resource attributes. Collect schemas through direct database connections without `dblink`. Support dedicated DB collectors with OTLP disabled and include a single-replica example with `Recreate` updates.

### v0.0.74 / 2026-11-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.4

#### Changes from opentelemetry-collector 0.143.4:
- [Fix] Collect active and rotated Kubernetes container logs on Linux and Windows, preserving file-path metadata for timestamped rotations. Exclude compressed and temporary files and respect `presets.logsCollection.includeCollectorLogs` for active and rotated collector logs.

#### Changes from opentelemetry-collector 0.143.3:
- [Fix] Grant the target allocator ClusterRole `watch` on secrets when `targetAllocator.prometheusCR.enabled` is true, so it can watch secrets referenced by ServiceMonitor, PodMonitor and Probe auth settings without RBAC errors.

### v0.0.73 / 2026-11-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.2

#### Changes from opentelemetry-collector 0.143.2:
- [Feat] Add `presets.fleetManagement.supervisor.collectorUpgrades`, enabled by default, to enable the `AcceptsPackages` and `ReportsPackageStatuses` OpAMP capabilities in the Supervisor.

### v0.0.72 / 2026-11-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.1

#### Changes from opentelemetry-collector 0.143.1:
- [Fix] Bump the supervised image to 0.20.0 with Supervisor 0.165.1 to apply package and configuration updates together.

### v0.0.71 / 2026-11-11

- [Chore] Bump chart dependency to opentelemetry-collector 0.143.0

#### Changes from opentelemetry-collector 0.143.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.165.0.

### v0.0.70 / 2026-11-06

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.3

#### Changes from opentelemetry-collector 0.142.3:
- [Feat] Add `cx.provider.name` to the non-identifying attributes reported by the Collector and Supervisor when the provider is configured or inferred from the distribution.

### v0.0.69 / 2026-11-03

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.2

#### Changes from opentelemetry-collector 0.142.2:
- [Feat] Add opt-in `presets.spanMetrics.messagingDimensions.enabled` (disabled by default) to add `messaging.system`, `messaging.destination.name`, `messaging.operation.type` and `messaging.consumer.group.name` as dimensions on `calls_total` and `duration_ms_*`. `presets.spanMetricsMulti.messagingDimensions.enabled` overrides it for the multi preset and falls back to the `spanMetrics` setting when unset.
- [Feat] Keep `service.namespace` and `deployment.environment.type` (alongside `service.name`, `k8s.cluster.name`, `host.name`, `deployment.environment.name`) on the resource for compact and DB compact span metrics. On spans feeding span metrics, `service.namespace` falls back to `k8s.namespace.name` when unset.
- [Feat] Set a unified `cx.cluster.name` resource attribute on spans feeding span metrics (`spanMetrics` and `spanMetricsMulti`), taken from the first available of `k8s.cluster.name`, `aws.ecs.cluster.name`, `aws.ecs.cluster.arn`, then `presets.metadata.clusterName` / `global.clusterName`. Existing `cx.cluster.name` values are kept. It is kept on compact and DB compact span metrics alongside `k8s.cluster.name`.
- [Feat] Add `global.deploymentEnvironmentType` / `presets.resourceDetection.deploymentEnvironmentType` to set the `deployment.environment.type` resource attribute through `OTEL_RESOURCE_ATTRIBUTES`.
- [Feat] Add opt-in `presets.spanMetrics.tenant` (`enabled`, `sourceAttributes`). When enabled, `cx.tenant.name` is copied on spans from the first non-empty source attribute (span before resource) and added as a dimension to span, DB, compact and DB compact span metrics. Disabled by default.

### v0.0.68 / 2026-11-02

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.1

#### Changes from opentelemetry-collector 0.142.1:
- [Feat] `presets.semconv` now backfills `rpc.grpc.status_code` (int) from the string gRPC status in `rpc.response.status_code` or `rpc.status_code` for gRPC spans, so APM error tracking works with newer RPC semantic conventions.

### v0.0.67 / 2026-10-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.142.0

#### Changes from opentelemetry-collector 0.142.0:

- [Feat] Bump the OpenTelemetry Collector image to v0.164.0.

### v0.0.66 / 2026-10-22

- [Chore] Bump chart dependency to opentelemetry-collector 0.141.0

#### Changes from opentelemetry-collector 0.141.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.163.2.

### v0.0.65 / 2026-10-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.140.0

#### Changes from opentelemetry-collector 0.140.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.162.0.

### v0.0.64 / 2026-10-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.7

#### Changes from opentelemetry-collector 0.139.7:
- [Feat] Add optional `presets.spanMetrics.dbMetrics.histogramBuckets` (and `presets.spanMetricsMulti.dbMetrics.histogramBuckets`) to set separate histogram buckets for DB span metrics (`spanmetrics/db` and `spanmetrics/db_compact`). When empty (default), DB span metrics keep using the shared span metrics buckets, so existing behavior is unchanged.

### v0.0.63 / 2026-10-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.6

#### Changes from opentelemetry-collector 0.139.6:
- [Feat] Add the `kubeletPrometheusMetrics` preset to scrape the kubelet `/metrics` endpoint on the local node. By default a curated allowlist of kubelet health metrics is kept; set `scrapeAll: true` to keep all kubelet metrics. Kubelet labels are mapped to OpenTelemetry semantic conventions (`namespace` → `k8s.namespace.name`, `pod` → `k8s.pod.name`, `uid` → `k8s.pod.uid`, `container` → `k8s.container.name`, `persistentvolumeclaim` → `k8s.persistentvolumeclaim.name`, `node` → `k8s.node.name`) ; set `semconv: false` to keep raw Prometheus labels. `k8s.node.name` is always set on the resource. The preset is disabled by default.

### v0.0.62 / 2026-10-06

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.5

#### Changes from opentelemetry-collector 0.139.5:
- [Feat] Add the standalone `dbSemConv` preset with independent `dbNamespace`, `dbCollection`, and `dbOperation` switches. Backfill missing database attributes on source spans before export and DB metric generation, preserving existing values and database-specific handling for Redis indexes, SQL Server instances, Elasticsearch clusters, DynamoDB single-table lists, and Cosmos DB containers. The preset is disabled by default; each DB transformation is enabled by default when the preset is enabled. The existing `semconv` preset remains independent.

#### Changes from opentelemetry-collector 0.139.4:
- [Feat] Add GCP/GKE support for Infra Explore by enabling the `gcp` detector in the host entity events pipeline when provider is GCP. On GKE this populates `host.type` (machine type) via the Compute API when the runtime identity has `compute.instances.get` (covered by `roles/compute.viewer`).

### v0.0.61 / 2026-10-01

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.3

#### Changes from opentelemetry-collector 0.139.3:
- [Fix] Omit the external HTTP OpAMP server from the minimal Collector config used with Supervisor mode. Supervisor supplies the child Collector's local OpAMP server connection; keeping the external server here caused both `ws` and `http` to be configured.

#### Changes from opentelemetry-collector 0.139.2:
- [Feat] Enable raw configuration reporting by default in direct Fleet Management OpAMP extensions and in the minimal Collector config used by Supervisor mode.

### v0.0.60 / 2026-09-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.1

#### Changes from opentelemetry-collector 0.139.1:
- [Fix] Parse macOS `/var/log/system.log` multiline entries with `regex_parser` in the `macosSystemLogs` preset. `syslog_parser` rejected filelog-grouped stack-trace continuations.

### v0.0.59 / 2026-09-24

- [Chore] Bump chart dependency to opentelemetry-collector 0.139.0

#### Changes from opentelemetry-collector 0.139.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.161.0.
- [Feat] Upgrade Supervisor-based images to v0.15.0.
- [Fix] Keep `presets.ebpfProfiler.offCpuThreshold` accepted for compatibility with existing values files. It currently has no effect because the released profiler image does not include the required `offcpu` extension ([collector-releases#1678](https://github.com/open-telemetry/opentelemetry-collector-releases/issues/1678)). Once the extension is included in a released image, this setting will render its corresponding off-CPU configuration.

#### Changes from opentelemetry-collector 0.138.3:
- [Feat] Enable Fleet Management restart commands by default for Supervisor-managed Collectors, and add the opt-in `presets.fleetManagement.acceptsRestartCommand` setting for direct Collector connections.

### v0.0.58 / 2026-09-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.138.2

#### Changes from opentelemetry-collector 0.138.2:
- [Feat] Add an opt-in `hardenedMode` preset. On Linux, it replaces the `hostMetrics` preset's full host root mount with specific read-only mounts for `/dev`, `/proc`, `/run/udev/data`, and `/sys`. It disables the filesystem scraper by default to avoid reporting the container filesystem as the host root. Other host filesystems can be enabled through `extraVolumes`, `extraVolumeMounts`, and explicit scraper configuration. Existing behavior remains the default.

### v0.0.57 / 2026-09-08

- [Chore] Bump chart dependency to opentelemetry-collector 0.138.1

#### Changes from opentelemetry-collector 0.138.1:
- [Feat] Map `initContainers` values into the generated `OpenTelemetryCollector` CR so init containers are honored when `collectorCRD.generate=true`.

### v0.0.56 / 2026-09-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.138.0

#### Changes from opentelemetry-collector 0.138.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.160.0.
- [Feat] Upgrade Supervisor-based images to v0.14.0.
- [Fix] Remove the unsupported `k8sattributes.extract.deployment_name_from_replicaset` option to prevent Collector startup failures.

### v0.0.55 / 2026-08-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.137.0

#### Changes from opentelemetry-collector 0.137.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.159.0.
- [Fix] Preserve the pre-v0.157.0 per-logical-CPU host metrics behavior by including the `cpu` attribute by default. Set `presets.hostMetrics.cpuAttributes: [state]` to use the new aggregated behavior without the `cpu` attribute.

#### Changes from opentelemetry-collector 0.136.7:
- [Fix] `presets.clusterMetrics.customMetrics`: stop enabling the `k8s.container.status.reason` metric on the `k8s_cluster` receiver.

#### Changes from opentelemetry-collector 0.136.6:
- [Feat] `presets.clusterMetrics.customMetrics`: enable the `k8s.container.status.reason` metric on the `k8s_cluster` receiver. Container state is reported on two independent axes — `waiting` (`CrashLoopBackOff`, `CreateContainerConfigError`, `ImagePullBackOff`) and `terminated` (`Error`, `OOMKilled`, `Completed`) — and only the terminated axis was previously collected, via the `k8s.container.status.last_terminated_reason` resource attribute. Nothing in the emitted data could therefore contradict `k8s.pod.phase`, which reports `Running` for a crash-looping pod by construction: the `Failed` phase requires that no container will be restarted, and `restartPolicy: Always` is mandatory for Deployment/StatefulSet/DaemonSet pods. The existing `k8s.pod.status_reason` metric does not close the gap either — it covers only pod-level terminal reasons (`Evicted`, `NodeAffinity`, `NodeLost`, `Shutdown`, `UnexpectedAdmissionError`). Consumers can now read the live container-level reason directly. Note that the metric is one-hot encoded: every container emits a series for each possible reason at all times, valued `1` for the current reason and `0` for the others, so cardinality is a fixed multiple of container count.

### v0.0.54 / 2026-08-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.5

#### Changes from opentelemetry-collector 0.136.5:
- [Feat] Add optional `priorityClass.preemptionPolicy` support, allowing created PriorityClasses to use either Kubernetes preemption behavior: `PreemptLowerPriority` or `Never` when explicitly configured.

#### Changes from opentelemetry-collector 0.136.4:
- [Fix] `presets.ebpfProfiler`: stop rendering `tracers` on the `profiling` receiver. The option was removed from the receiver in profiler v0.156.0 ([open-telemetry/opentelemetry-ebpf-profiler#1436](https://github.com/open-telemetry/opentelemetry-ebpf-profiler/pull/1436)), so every profiler pod on appVersion 0.156.0 crash-looped with `'config.Config' has invalid keys: tracers`. The key was rendered unconditionally, so it could not be removed via values either.
- [Feat] `presets.ebpfProfiler.interpreters`: pass per-interpreter configuration through to the receiver, replacing `tracers`. All unwinders stay enabled by default; set e.g. `interpreters.php.disabled: true` to turn one off.
- [Fix] `validate-configs.sh` now validates configs that use the `profiling` receiver against the `otelcol-ebpf-profiler` distribution instead of ignoring them as "unknown type: profiling" under `otelcol-contrib`. This class of breakage was invisible to CI before.

### v0.0.53 / 2026-08-11

- [Change] Migrated the default Coralogix domain from the legacy `coralogix.com` to the regional `eu1.coralogix.com`.

### v0.0.52 / 2026-08-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.3

#### Changes from opentelemetry-collector 0.136.3:
- [Fix] Remove trailing whitespace from Helm 4 rendered manifests.

#### Changes from opentelemetry-collector 0.136.2:
- [Feat] Report allocatable pods when the `clusterMetrics` preset is enabled.

#### Changes from opentelemetry-collector 0.136.1:
- [Fix] `presets.spanMetrics.dbMetrics`: recognise the current semantic convention `db.system.name` in addition to the deprecated `db.system`. `filter/db_spanmetrics` previously dropped every span whose `db.system` was unset, which discarded **all** database spans produced by eBPF instrumentation (OBI emits only `db.system.name`), so no `db_calls_total` / `db_duration_ms_*` were ever generated and the Database Catalog stayed empty. The filter now keeps a span when either attribute is present, and `transform/db` — which runs after the filter and is now always wired when `dbMetrics` is enabled — normalises `db.system` from `db.system.name` before any user-supplied `dbMetrics.transformStatements`. The same fix is applied to the compact DB pipeline and to the equivalent `spanMetricsMulti` pipelines.

### v0.0.51 / 2026-08-05

- [Chore] Bump chart dependency to opentelemetry-collector 0.136.0

### v0.0.50 / 2026-07-29

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.5

#### Changes from opentelemetry-collector 0.135.5:
- [Feat] Add `presets.pprofReceiver` preset wrapping the upstream contrib `pprofreceiver` (alpha). Three independent modes: `pull` (annotation-based discovery via `receiver_creator` + `k8s_observer`, scraping `/debug/pprof/*` endpoints on pods opted in with `pprof.coralogix.com/scrape: "true"`), `push` (HTTP server accepting `POST /v1/pprof`, port auto-published on the chart-managed Service), and `self` (in-process self-profiling of the collector). Requires `presets.profilesCollection.enabled = true`.
- [Feat] Apply `presets.profilesCollection` in deployment/statefulset modes as well as daemonset, so the profiles pipeline (and the new pprofReceiver preset) work in cluster-collector deployments. Previously profilesCollection only took effect in daemonset mode.
- [Feat] Add `k8s.pod.uid` as a third `pod_association` source on `k8sattributes/profiles` so pull-mode pprof profiles (where there is no inbound connection IP) can still be enriched with Kubernetes metadata.

### v0.0.49 / 2026-07-24

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.4

#### Changes from opentelemetry-collector 0.135.4:
- [Feat] Default spanMetrics and spanMetricsMulti `seriesExpiration` to `5m` so stale per-dimension series expire and free aggregation slots after a transient cardinality spike.

### v0.0.48 / 2026-07-23

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.3

#### Changes from opentelemetry-collector 0.135.3:
- [Feat] Add `graphql.operation.type` (query/mutation/subscription) as a span-metrics dimension so GraphQL traffic can be aggregated by operation type.

### v0.0.47 / 2026-07-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.2

#### Changes from opentelemetry-collector 0.135.2:
- [Fix] The `semconv` preset now maps the legacy `http.status_code` attribute to `http.response.status_code` so span metrics carry the status code for spans using the old HTTP semantic convention.

### v0.0.46 / 2026-07-17

- [Breaking] Change the default `presets.fleetManagement.agentType` from `agent` to `standalone`. Existing Fleet Manager selectors targeting `cx.agent.type: agent` must be updated to `standalone` for newly installed or upgraded hosts.

### v0.0.45 / 2026-07-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.1

#### Changes from opentelemetry-collector 0.135.1:
- [Feat] Upgrade Supervisor-based images to v0.11.0.

### v0.0.44 / 2026-07-08

- [Chore] Bump chart dependency to opentelemetry-collector 0.135.0

#### Changes from opentelemetry-collector 0.135.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.155.0.
- [Feat] Upgrade Supervisor-based images to v0.10.0.
- [Fix] Restore legacy memory limiter metric names in the rendered collector pipeline for backward compatibility.

### v0.0.43 / 2026-07-07

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.4

#### Changes from opentelemetry-collector 0.134.4:
- [Fix] Run Windows collectors with the logs collection preset as `NT AUTHORITY\SYSTEM` by default so they can read pod log files.

### v0.0.42 / 2026-07-01

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.3

#### Changes from opentelemetry-collector 0.134.3:
- [Fix] The `profilesK8sAttributes` preset now is enabled by default.

### v0.0.41 / 2026-06-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.2

#### Changes from opentelemetry-collector 0.134.2:
- [Feat] Add per-object startup delays for Kubernetes resource catalog periodic collection to spread initial pull requests.

### v0.0.40 / 2026-06-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.1

#### Changes from opentelemetry-collector 0.134.1:
- [Fix] Use the ECS Coralogix distribution header for all ECS signals and centralize the header mapping in a shared template helper.

### v0.0.39 / 2026-06-23

- [Chore] Bump chart dependency to opentelemetry-collector 0.134.0

#### Changes from opentelemetry-collector 0.134.0:
- [Feat] Bump the OpenTelemetry Collector image to v0.154.0.
- [Feat] Upgrade Supervisor-based images to v0.9.0.

### v0.0.38 / 2026-06-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.133.0

### v0.0.37 / 2026-06-08

- [Feat] Bump the OpenTelemetry Collector image to v0.152.1.

#### Changes from opentelemetry-collector 0.131.9:
- [Breaking] Fix `spanMetricsMulti` to apply the same extra dimensions (including `errorTracking` fallback from `presets.spanMetrics`) to all spanmetrics connectors, and skip auto-added status code dimensions when they are already listed in `extraDimensions`.
- [Breaking] Fix `spanmetrics/default` and routed `spanmetrics/<index>` connectors to match single `spanMetrics` compatibility defaults by setting `add_resource_attributes: true` and `histogram.unit: ms`, required for APM span metrics.

### v0.0.36 / 2026-05-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.8

#### Changes from opentelemetry-collector 0.131.8:
- [Fix] Wrap the chart-managed `health_check` extension endpoint in IPv6 bracket notation when `networkMode: ipv6` is used, aligning it with the other IPv6-safe listener endpoints and allowing the collector to start and pass health probes on IPv6-only clusters.

### v0.0.35 / 2026-05-21

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.7

#### Changes from opentelemetry-collector 0.131.7:
- [Feat] Add optional `transformStatements`, `spanNameReplacePattern`, `dbMetrics`, and `compactMetrics` to the `spanMetricsMulti` preset, matching the single `spanMetrics` preset capabilities. All are opt-in (`dbMetrics` / `compactMetrics` default to off; dimension helpers preserve prior `spanMetricsMulti` behavior unless explicitly configured).

### v0.0.34 / 2026-05-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.6

#### Changes from opentelemetry-collector 0.131.6:
- [Fix] Rewrite chart-owned OTTL statements to use explicit context-prefixed paths, removing collector startup rewrite warnings across transform/filter presets.
- [Fix] Update example-only OTTL snippets to use explicit span attribute paths and regenerate rendered examples.

### v0.0.33 / 2026-05-18

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.5

#### Changes from opentelemetry-collector 0.131.5:
- [Fix] Switch the `kubernetesAttributes` preset to `k8sattributes.extract.deployment_name_from_replicaset: true`, keeping `k8s.deployment.name` extraction while removing the extra `transform/k8s_attributes` workaround processor.

### v0.0.32 / 2026-05-14

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.4

#### Changes from opentelemetry-collector 0.131.4:
- [Feat] Unify versioning of all Supervisor-based images and control it from `presets.fleetManagement.supervisor.imageVersion`. Top-level `image.tag` overrides has priority over this.
- [Feat] Upgrade image used by the Supervisor preset to the latest Coralogix Supervised Collector images, v0.6.0.
- [Feat] Add optional `presets.fleetManagement.supervisor.objstoreConfig` support to create and mount a Thanos Objstore ConfigMap, which will be used by the Supervisor.

### v0.0.31 / 2026-05-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.3

#### Changes from opentelemetry-collector 0.131.3:
- [Breaking] Enable byte-sized batching for the Coralogix exporter sending queue by default. The collector can now consume more memory. See the [Coralogix exporter sending queue and batching](https://github.com/coralogix/telemetry-shippers/blob/master/otel-integration/k8s-helm/README.md#coralogix-exporter-sending-queue-and-batching) documentation for details.

### v0.0.30 / 2026-05-12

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

### v0.0.29 / 2026-04-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.131.0

#### Changes from opentelemetry-collector 0.131.0:
- [Feat] Bump OpenTelemetry Collector image to v0.151.0.

### v0.0.28 / 2026-04-30

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.18

#### Changes from opentelemetry-collector 0.130.18:
- [Fix] Exclude `BOOKMARK` and `ERROR` watch event types from the `k8sobjects/resource_catalog` watch receivers used by the Kubernetes resource catalog presets, reducing non-actionable watch stream noise while preserving normal watch recovery behavior.

### v0.0.27 / 2026-04-29

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.17

#### Changes from opentelemetry-collector 0.130.17:
- [Fix] Convert `supervisor.collector` wrapped collector logs into first-class log records when `presets.logsCollection.includeCollectorLogs` is enabled, preserving the nested collector severity, body, component attributes, and resource attributes instead of leaving them embedded in the outer `msg` string.

### v0.0.26 / 2026-04-27

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.16

#### Changes from opentelemetry-collector 0.130.16:
- [Feat] Use `connection` pod association for profiling k8sattributes processor

#### Changes from opentelemetry-collector 0.130.15:
- [Fix] Use `syslog_parser` for macOS system log parsing logic.

### v0.0.25 / 2026-04-22

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.14

#### Changes from opentelemetry-collector 0.130.14:
- [Fix] Ensure Coralogix exporter batcher from resource catalog pipeline uses the correct sizer.

#### Changes from opentelemetry-collector 0.130.13:
- [Fix] On-prem Kubernetes (`provider: on-prem` with a K8s distribution) now defaults `resourcedetection/resource_catalog` detectors to `[k8snode]` and `resourcedetection/env` detectors to `[env, k8snode, system]`, restoring the Coralogix Infra Catalog node/pod relationships that broke after the provider-aware change in v0.129.2.

### v0.0.24 / 2026-04-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.12

#### Changes from opentelemetry-collector 0.130.12:
- [Feat] Add optional `presets.coralogixExporter.keepalive` support so the chart only renders shared Coralogix exporter gRPC keepalive settings when explicitly configured.

#### Changes from opentelemetry-collector 0.130.11:
- [Fix] Use the dedicated supervised eBPF profiler image and managed collector executable when `presets.ebpfProfiler` and `presets.fleetManagement.supervisor` are both enabled.

### v0.0.23 / 2026-04-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.10

#### Changes from opentelemetry-collector 0.130.9:
- [Fix] Enable byte-sized Coralogix resource catalog exporter queue batching by default.
- [Fix] Bump queue size from 50mib to 200mib in batch queue for resource catalog exporter.

### v0.0.22 / 2026-04-10

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.8

#### Changes from opentelemetry-collector 0.130.8:
- [Fix] Add `IsMap()` guards to `transform/kube-events` processor to prevent `INVALID_ARGUMENT` when a Kubernetes event log body is a plain string

### v0.0.21 / 2026-04-09

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.7

#### Changes from opentelemetry-collector 0.130.7:
- [Feat] Add support for fallback configuration for the Supervisor.

### v0.0.20 / 2026-04-01

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.6

#### Changes from opentelemetry-collector 0.130.6:
- [Feat] Add target allocator `allocationFallbackStrategy`, `probeSelector`, and `probeNamespaceSelector` chart values for Prometheus CR rendering.

### v0.0.19 / 2026-03-31

- [Chore] Align MAc chart version with linux-standalone (0.0.19)

### v0.0.18 / 2026-03-31

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.5

#### Changes from opentelemetry-collector 0.130.5:
- [Feat] For `distribution` `standalone` and `macos`, prepend `cx.application.name` and `cx.subsystem.name` to Coralogix exporter `application_name_attributes` and `subsystem_name_attributes` (before `service.namespace` / `service.name`) so presets such as `filelogMulti` and `prometheusMulti` drive Application/Subsystem when set.

### v0.0.17 / 2026-03-17

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.4

#### Changes from opentelemetry-collector 0.130.4:
- [Feat] Use Coralogix' custom Supervised Collector image when `presets.fleetManagement.supervisor` is enabled. For now this custom image includes fallback configuration support (local file and S3).

### v0.0.16 / 2026-03-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.3

#### Changes from opentelemetry-collector 0.130.3:
- [Fix] Preserve `telemetry.sdk.*` resource attributes on traces when `reduceResourceAttributes` is enabled in provider-based mode, while continuing to remove them for logs and metrics.

### v0.0.15 / 2026-03-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.2

#### Changes from opentelemetry-collector 0.130.2:
- [Fix] Pass `command.extraArgs` to the managed Collector through the supervisor `agent.args` configuration instead of appending them to the `opampsupervisor` container command.

### v0.0.14 / 2026-03-12

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.1

#### Changes from opentelemetry-collector 0.130.1:
- [Feat] Add optional `presets.ebpfProfiler.samplesPerSecond` support that maps to `receivers.profiling.samples_per_second` only when set.

### v0.0.13 / 2026-03-06

- [Chore] Bump chart dependency to opentelemetry-collector 0.130.0

#### Changes from opentelemetry-collector 0.130.0:
- [Feat] Bump OpenTelemetry Collector image to v0.147.0.

### v0.0.12 / 2026-02-26

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.9

#### Changes from opentelemetry-collector 0.129.9:
- [Fix] Ensure `service.profilesSupport` is auto-injected for direct collector runs whenever `profilesCollection` or `ebpfProfiler` presets are enabled, including when fleet management is enabled without supervisor mode, while still avoiding duplicate gates when already provided in `command.extraArgs` or injected by supervisor.

### v0.0.11 / 2026-02-25

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.8

#### Changes from opentelemetry-collector 0.129.8:
- [Fix] Ensure `service.profilesSupport` is automatically enabled for both `profilesCollection` and `ebpfProfiler` presets in both direct collector and supervisor modes, while avoiding duplicate feature-gate arguments when already set via `command.extraArgs`.

#### Changes from opentelemetry-collector 0.129.7:
- [Feat] Extend `ecsAttributesContainerLogs` with `profilesServiceName.enabled` to map profiles `service.name` from ECS resource attributes with fallback order `aws.ecs.task.definition.family` then `aws.ecs.container.name`, wiring the transform only into existing profiles pipelines.

### v0.0.10 / 2026-02-25

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.6

#### Changes from opentelemetry-collector 0.129.6:
- [Fix] AWS resource detection for Deployments/StatefulSets. On EKS clusters where `HttpPutResponseHopLimit=1`, IMDS is not accessible from container pods, causing the EC2/EKS detectors to fail. Deployments/StatefulSets now use the `env` detector with `cloud.provider` and `cloud.platform` attributes injected via `OTEL_RESOURCE_ATTRIBUTES`.
- [Feat] Add top-level `provider` value (aws, gcp, azure, on-prem). When set, overrides inference from distribution. Enables self-managed K8s deployments with distribution="" and explicit provider. Self-managed on AWS uses EC2 detector only (no EKS) for DaemonSets.

#### Changes from opentelemetry-collector 0.129.5:
- [Fix] Use `aws.ecs.cluster.name` instead of `aws.ecs.cluster` for ECS distribution `application_name_attributes` to match the attribute name used by the `awsecscontainermetricsd` receiver.

### v0.0.9 / 2026-02-16

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.5

#### Changes from opentelemetry-collector 0.129.5:

#### v0.129.5
- [Fix] Use `aws.ecs.cluster.name` instead of `aws.ecs.cluster` for ECS distribution `application_name_attributes` to match the attribute name used by the `awsecscontainermetricsd` receiver.

### v0.0.8 / 2026-02-13

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.4

#### Changes from opentelemetry-collector 0.129.4:
- [Fix] Increase the `presets.loadBalancing.k8s.timeout` default to `1m` so Kubernetes resolver users get a longer resolver timeout by default.

### v0.0.7 / 2026-02-10

- [Chore] Bump chart dependency to opentelemetry-collector 0.129.2

### v0.0.6 / 2026-02-08

- [Fix] Remove debug exporter from pipeline configs
- [Feat] Add prometheus receiver and telemetry metrics host overrides with OTEL_LISTEN_INTERFACE

### v0.0.5 / 2026-02-03

- [Chore] Bump chart dependency to opentelemetry-collector 0.128.18

### v0.0.4 / 2026-01-15

- [Chore] Bump chart dependency to opentelemetry-collector 0.128.8

### v0.0.3 / 2026-01-06

- [Chore] Bump chart dependency to opentelemetry-collector 0.128.1

### v0.0.2 / 2025-12-25

- [Feat] Bump chart version to 0.127.7

### v0.0.1 / 2025-12-08
- [Feat] Add macOS standalone OpenTelemetry Collector chart with Coralogix exporter, host metrics, OTLP receiver, and macOS system log parsing defaults.
- [Feat] Provide macOS launchd installer/uninstaller scripts that download otelcol-contrib and inject `CORALOGIX_PRIVATE_KEY` at runtime.
