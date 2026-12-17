# Coralogix Open Source Integrations

Coralogix Open Source Integrations repository is Coralogix's way to ship our best practices when it comes to interaction with our platform, as well as collaborating with our users.
Currently we support:

Logging integrations, [Fluentd](https://www.fluentd.org/) and [Fluentbit](https://fluentbit.io/),

Metrics integrations, [Prometheus](https://prometheus.io/),

Tracing integrations, [OpenTelemetry](https://opentelemetry.io/).

Please see [#Getting Started](README.md#getting-started) for more information about the existing integrations.

## Getting Started

This repository contains directories for each integration type, logs and metrics, and open-telemetry that can send all.

Inside each integration type there are multiple ways to install our integrations, using helm, installing kubernetes manifests directly, using a docker image or installing a service.

## Releases

Each component has its own version and changelog. Components with a GitHub Release are tagged `<component>-v<version>`.

| Component                                                                             | Where it is released                                                                                                                                                                                                                      | Release notes                                                                                                                                                                                                                                          |
|---------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| OTel Installer (Linux, macOS, Windows, Docker)                                        | [GitHub Releases](https://github.com/coralogix/telemetry-shippers/releases/latest) (`otel-installer-v*`, marked Latest)                                                                                                                   | [CHANGELOG](otel-installer/CHANGELOG.md)                                                                                                                                                                                                               |
| OTel Integration Helm chart                                                           | Helm repo `https://cgx.jfrog.io/artifactory/coralogix-charts-virtual` and [GitHub Releases](https://github.com/coralogix/telemetry-shippers/releases?q=otel-integration-v&expanded=true) (`otel-integration-v*`)                          | [CHANGELOG](otel-integration/CHANGELOG.md)                                                                                                                                                                                                             |
| OTel Linux, Windows and macOS standalone charts                                       | Helm repo `https://cgx.jfrog.io/artifactory/coralogix-charts-virtual` and [GitHub Releases](https://github.com/coralogix/telemetry-shippers/releases?q=otel-standalone-v&expanded=true) (`otel-standalone-v*`, one release for all three) | [Linux](otel-linux-standalone/CHANGELOG.md), [Windows](otel-windows-standalone/CHANGELOG.md), [macOS](otel-macos-standalone/CHANGELOG.md)                                                                                                              |
| OTel ECS-EC2 chart (`ecs-ec2-integration`)                                            | Helm repo `https://cgx.jfrog.io/artifactory/coralogix-charts-virtual` and [GitHub Releases](https://github.com/coralogix/telemetry-shippers/releases?q=otel-ecs-ec2-v&expanded=true) (`otel-ecs-ec2-v*`)                                  | [CHANGELOG](otel-ecs-ec2/CHANGELOG.md)                                                                                                                                                                                                                 |
| OTel supervised collector, CDOT and eBPF profiler images                              | `cgx.jfrog.io/coralogix-docker-images/coralogix-otel-supervised-*` and [GitHub Releases](https://github.com/coralogix/telemetry-shippers/releases?q=otel-supervised&expanded=true) (`otel-supervised-<image>-v*`)                         | [Collector](otel-supervised-collector/CHANGELOG.md), [CDOT](otel-supervised-cdot/CHANGELOG.md), [eBPF profiler](otel-supervised-ebpf-profiler/CHANGELOG.md)                                                                                            |
| ECS supervisor, ECS Fargate, EKS Fargate, ECS-EC2 Windows and batch ECS-EC2 templates | Used from this repository (Terraform and templates); no packaged release                                                                                                                                                                  | [ECS supervisor](otel-ecs-supervisor/CHANGELOG.md), [ECS Fargate](otel-ecs-fargate/CHANGELOG.md), [EKS Fargate](otel-eks-fargate/CHANGELOG.md), [ECS-EC2 Windows](otel-ecs-ec2-windows/CHANGELOG.md), [Batch ECS-EC2](otel-batch-ecs-ec2/CHANGELOG.md) |
| Logs (Fluentd, Fluent Bit) and Prometheus charts                                      | Helm repo `https://cgx.jfrog.io/artifactory/coralogix-charts-virtual`                                                                                                                                                                     | [Logs](logs/CHANGELOG.md)                                                                                                                                                                                                                              |

## Helm/Kubernetes integrations prerequisite

All K8s integrations, both helm and manifests, require a `secret` called `coralogix-keys` with the relevant `private key` under a secret key called `PRIVATE_KEY`,
inside the `same namespace` that the integration is installed in.

* The `private key` appears under 'Data Flow' --> 'API Keys' in Coralogix UI:

```bash
kubectl create secret generic coralogix-keys \
  -n <the-namespace-of-the-integrations> \
  --from-literal=PRIVATE_KEY=<private-key>
```

for more information regarding the coralogix private key please visit [here](https://coralogix.com/docs/private-key/)

The created secret should look like this:

```yaml
apiVersion: v1
data:
  PRIVATE_KEY: <encrypted-private-key>
kind: Secret
metadata:
  name: coralogix-keys
  namespace: <the-integration-namespace>
type: Opaque 
```

## Installation

### Helm

In the 'logs' integrations inside the 'k8s-helm' there are two supported `helm charts`, one using the `Coralogix` output plugin,
and another one using the `http` output plugin.
We recommend using the `http` chart, since it's an open source plugin, and therefore it is more community driven.
IMPORTANT:
`Coralogix` output plugin version is fixed in Fluent-Bit image 3.2.4. The Plugin will not be supported in supirior versions.

Under each integration there is an 'image' directory which our GitHub Actions workflows use in order to build the image and publish it to DockerHub.

Our Helm charts repository can be added to the local repos list with the following command. It will create a repository named `coralogix-charts-virtual`. If you wish to change it to anything else, be sure to adapt your commands in the other segments referring to this repository.

```bash
helm repo add coralogix-charts-virtual https://cgx.jfrog.io/artifactory/coralogix-charts-virtual
```

In order to get the updated helm charts from the added repository, please run:

```bash
helm repo update
```

For installation of each integration, please go inside each intergation's directory:
- [Fluentd-HTTP chart](https://github.com/coralogix/telemetry-shippers/blob/master/logs/fluentd/k8s-helm/http/README.md)
- [Fluent-bit-HTTP chart](https://github.com/coralogix/telemetry-shippers/blob/master/logs/fluent-bit/k8s-helm/http/README.md)
- [Prometheus operator chart](https://github.com/coralogix/telemetry-shippers/blob/master/metrics/prometheus/operator/README.md)
- [OpenTelemetry Integration chart](otel-integration/k8s-helm/README.md)

The standalone OpenTelemetry Agent and OpenTelemetry Infrastructure Collector charts have been retired from this repository. Use the OpenTelemetry Integration chart for new Kubernetes deployments. Historical source, examples, and dashboards are available in the archived [OpenTelemetry Agent](https://github.com/coralogix/telemetry-shippers/tree/62a203b7f2d85c9d3296a7c62bd29d80779660e3/otel-agent) and [OpenTelemetry Infrastructure Collector](https://github.com/coralogix/telemetry-shippers/tree/62a203b7f2d85c9d3296a7c62bd29d80779660e3/otel-infrastructure-collector) directories.

### Kubernetes

Our k8s manifests integration allow you to install without the use of Helm, specifically for those times were using helm is impossible.

For installation of each integration, please go inside each intergation's directory:
- [Fluentd-HTTP](https://github.com/coralogix/telemetry-shippers/blob/master/logs/fluentd/k8s-manifest/README.md)
- [Fluent-bit-HTTP](https://github.com/coralogix/telemetry-shippers/blob/master/logs/fluent-bit/k8s-manifest/README.md)

### These integrations were checked on Kubernetes 1.20+.
