package e2e

import (
	"bytes"
	"context"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"runtime"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/stretchr/testify/require"
	"go.opentelemetry.io/collector/pdata/plog/plogotlp"
	"go.opentelemetry.io/collector/pdata/pmetric/pmetricotlp"
	"go.opentelemetry.io/collector/pdata/pprofile/pprofileotlp"
	"go.opentelemetry.io/collector/pdata/ptrace/ptraceotlp"
	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
	"k8s.io/apimachinery/pkg/util/yaml"
)

const (
	sanitizeOTLP   = "--feature-gates=+receiver.otlp.sanitizeInvalidUTF8"
	rejectOTLP     = "--feature-gates=+receiver.otlp.rejectInvalidUTF8"
	otlpUTF8Policy = ".presets.otlpReceiver.invalidUTF8"
)

type collectorProcess struct {
	Image   string
	Command []string
}

func renderUTF8Collectors(t *testing.T, args ...string) (map[string]collectorProcess, map[string][]string) {
	t.Helper()
	cmd := exec.Command("helm", append([]string{
		"template", "utf8-check", "..",
		"--set-string", "global.domain=eu2.coralogix.com",
		"--set-string", "global.clusterName=utf8-check",
	}, args...)...)
	output, err := cmd.Output()
	if exit, ok := err.(*exec.ExitError); ok {
		t.Log(string(exit.Stderr))
	}
	require.NoError(t, err)

	collectors := map[string]collectorProcess{}
	supervisorArgs := map[string][]string{}
	decoder := yaml.NewYAMLOrJSONDecoder(bytes.NewReader(output), 4096)
	for {
		var doc struct {
			Metadata struct{ Name string }
			Spec     struct {
				Template struct {
					Spec struct{ Containers []collectorProcess }
				}
			}
			Data map[string]string
		}
		err := decoder.Decode(&doc)
		if err == io.EOF {
			break
		}
		require.NoError(t, err)
		for _, container := range doc.Spec.Template.Spec.Containers {
			if len(container.Command) > 0 && (strings.Contains(container.Command[0], "otelcol") ||
				container.Command[0] == "/opampsupervisor") {
				collectors[doc.Metadata.Name] = container
			}
		}
		if raw, ok := doc.Data["supervisor.yaml"]; ok {
			var config struct {
				Agent struct{ Args []string }
			}
			require.NoError(t, yaml.Unmarshal([]byte(raw), &config))
			supervisorArgs[doc.Metadata.Name] = config.Agent.Args
		}
	}
	return collectors, supervisorArgs
}

// Run with chart dependencies installed and OTLP_UTF8_TEST=1.
func TestOTLPUTF8Render(t *testing.T) {
	if os.Getenv("OTLP_UTF8_TEST") != "1" {
		t.Skip("set OTLP_UTF8_TEST=1 to test the packaged chart")
	}
	for _, tc := range []struct {
		alias, workload string
		values          []string
		supervised      bool
	}{
		{"opentelemetry-agent", "coralogix-opentelemetry-agent", nil, false},
		{"opentelemetry-agent", "coralogix-opentelemetry-agent", nil, true},
		{"opentelemetry-cluster-collector", "coralogix-opentelemetry-collector", nil, false},
		{"opentelemetry-gateway", "coralogix-opentelemetry-gateway", nil, false},
		{"opentelemetry-receiver", "coralogix-opentelemetry-receiver", nil, false},
		{"opentelemetry-agent-windows", "coralogix-opentelemetry-windows-agent", []string{"-f", "../values-windows.yaml"}, false},
		{"opentelemetry-agent-eks-fargate", "otel-agent-eks-fargate", []string{"-f", "../values-eks-fargate.yaml"}, false},
		{"opentelemetry-agent-eks-fargate-monitoring", "otel-agent-eks-fargate-monitoring", []string{"-f", "../values-eks-fargate.yaml"}, false},
	} {
		t.Run(fmt.Sprintf("%s/supervised=%t", tc.alias, tc.supervised), func(t *testing.T) {
			values := append([]string{}, tc.values...)
			values = append(values, "--set", tc.alias+".enabled=true")
			if tc.supervised {
				values = append(values, "--set", tc.alias+".presets.fleetManagement.enabled=true,"+
					tc.alias+".presets.fleetManagement.supervisor.enabled=true")
			}
			base, baseSupervisor := renderUTF8Collectors(t, values...)
			require.Contains(t, base, tc.workload)
			for _, policy := range []struct{ name, flag string }{
				{"none", ""}, {"sanitize", sanitizeOTLP}, {"reject", rejectOTLP},
			} {
				t.Run(policy.name, func(t *testing.T) {
					rendered, supervisors := renderUTF8Collectors(t, append(values, "--set", tc.alias+otlpUTF8Policy+"="+policy.name)...)
					require.Contains(t, rendered, tc.workload)

					expectedArgs := func(args []string) []string {
						require.NotContains(t, args, sanitizeOTLP)
						require.NotContains(t, args, rejectOTLP)
						if policy.flag == "" {
							return args
						}
						return append(slices.Clone(args), policy.flag)
					}
					if tc.supervised {
						name := "coralogix-opentelemetry-supervisor"
						require.Contains(t, baseSupervisor, name)
						require.Equal(t, base, rendered)
						require.Equal(t, expectedArgs(baseSupervisor[name]), supervisors[name])
					} else {
						expected := base[tc.workload]
						expected.Command = expectedArgs(expected.Command)
						require.Equal(t, expected, rendered[tc.workload])
						for name, process := range base {
							if name != tc.workload {
								require.Equal(t, process, rendered[name])
							}
						}
					}
				})
			}
		})
	}
}

// The passthrough codec sends pdata's protobuf bytes directly. The regular gRPC
// protobuf codec validates strings before they can reach the receiver.
type otlpWireCodec struct{}

func (otlpWireCodec) Name() string                  { return "proto" }
func (otlpWireCodec) Marshal(v any) ([]byte, error) { return v.([]byte), nil }
func (otlpWireCodec) Unmarshal(b []byte, v any) error {
	*v.(*[]byte) = bytes.Clone(b)
	return nil
}

func utf8OTLPRequests(t *testing.T, values ...string) map[string][]byte {
	t.Helper()
	traces := ptraceotlp.NewExportRequest()
	spans := traces.Traces().ResourceSpans().AppendEmpty().ScopeSpans().AppendEmpty().Spans()
	for _, value := range values {
		spans.AppendEmpty().SetName(value)
	}

	metrics := pmetricotlp.NewExportRequest()
	points := metrics.Metrics().ResourceMetrics().AppendEmpty().ScopeMetrics().AppendEmpty().Metrics()
	for _, name := range values {
		metric := points.AppendEmpty()
		metric.SetName(name)
		metric.SetEmptyGauge().DataPoints().AppendEmpty().SetIntValue(42)
	}

	logs := plogotlp.NewExportRequest()
	records := logs.Logs().ResourceLogs().AppendEmpty().ScopeLogs().AppendEmpty().LogRecords()
	for _, value := range values {
		records.AppendEmpty().Body().SetStr(value)
	}

	profiles := pprofileotlp.NewExportRequest()
	dictionary := profiles.Profiles().Dictionary()
	dictionary.MappingTable().AppendEmpty()
	dictionary.LocationTable().AppendEmpty()
	dictionary.FunctionTable().AppendEmpty()
	dictionary.LinkTable().AppendEmpty()
	dictionary.AttributeTable().AppendEmpty()
	dictionary.StackTable().AppendEmpty()
	dictionary.StringTable().Append("")
	dictionary.StringTable().Append(values...)
	profile := profiles.Profiles().ResourceProfiles().AppendEmpty().ScopeProfiles().AppendEmpty().Profiles().AppendEmpty()
	profile.SampleType().SetTypeStrindex(1)
	profile.SampleType().SetUnitStrindex(int32(len(values)))
	profile.Samples().AppendEmpty().Values().Append(1)

	requests := map[string][]byte{}
	for signal, request := range map[string]interface{ MarshalProto() ([]byte, error) }{
		"traces": traces, "metrics": metrics, "logs": logs, "profiles": profiles,
	} {
		payload, err := request.MarshalProto()
		require.NoError(t, err)
		requests[signal] = payload
	}
	return requests
}

// Run with chart dependencies, Docker and OTLP_UTF8_TEST=1. The Collector runs
// with the rendered image and CLI flags and an isolated OTLP-to-OTLP pipeline.
func TestOTLPUTF8Forwarding(t *testing.T) {
	if os.Getenv("OTLP_UTF8_TEST") != "1" {
		t.Skip("set OTLP_UTF8_TEST=1 to test the packaged Collector")
	}
	const valid = "café 東京 🚀"
	input := utf8OTLPRequests(t, "malformed-\xff\xfe-string", valid)
	repaired := utf8OTLPRequests(t, "malformed-�-string", valid)
	validOnly := utf8OTLPRequests(t, valid)
	for _, policy := range []struct {
		name     string
		expected map[string][]byte
		rejected int64
	}{
		{"none", input, 0},
		{"sanitize", repaired, 0},
		{"reject", validOnly, 1},
	} {
		t.Run(policy.name, func(t *testing.T) {
			values := []string{"--set", "opentelemetry-agent" + otlpUTF8Policy + "=" + policy.name}
			workloads, _ := renderUTF8Collectors(t, values...)
			agent, ok := workloads["coralogix-opentelemetry-agent"]
			require.True(t, ok)
			forwarded := make(chan []byte, 1)
			sink := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				data, err := io.ReadAll(r.Body)
				if err != nil {
					w.WriteHeader(http.StatusBadRequest)
					return
				}
				select {
				case forwarded <- data:
				default:
					w.WriteHeader(http.StatusTooManyRequests)
					return
				}
				w.Header().Set("Content-Type", "application/x-protobuf")
			}))
			listener, err := net.Listen("tcp4", "0.0.0.0:0")
			require.NoError(t, err)
			require.NoError(t, sink.Listener.Close())
			sink.Listener = listener
			sink.Start()
			t.Cleanup(sink.Close)

			config := fmt.Sprintf(`receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318
exporters:
  otlp_http:
    endpoint: http://host.docker.internal:%d
    compression: none
    sending_queue:
      enabled: false
    retry_on_failure:
      enabled: false
service:
  pipelines:
    traces: {receivers: [otlp], exporters: [otlp_http]}
    metrics: {receivers: [otlp], exporters: [otlp_http]}
    logs: {receivers: [otlp], exporters: [otlp_http]}
    profiles: {receivers: [otlp], exporters: [otlp_http]}
`, listener.Addr().(*net.TCPAddr).Port)
			dockerArgs := []string{"run", "-d"}
			if runtime.GOOS == "linux" {
				dockerArgs = append(dockerArgs, "--add-host", "host.docker.internal:host-gateway")
			}
			dockerArgs = append(dockerArgs,
				"-p", "127.0.0.1::4317", "-p", "127.0.0.1::4318",
				"--env", "OTLP_UTF8_CONFIG="+config, "--entrypoint", agent.Command[0], agent.Image)
			for _, arg := range agent.Command[1:] {
				if strings.HasPrefix(arg, "--config=") {
					arg = "--config=env:OTLP_UTF8_CONFIG"
				}
				dockerArgs = append(dockerArgs, arg)
			}
			id := dockerUTF8(t, dockerArgs...)
			t.Cleanup(func() {
				if t.Failed() {
					t.Log(dockerUTF8(t, "logs", id))
				}
				dockerUTF8(t, "rm", "-f", id)
			})
			grpcEndpoint := dockerUTF8(t, "port", id, "4317")
			httpEndpoint := dockerUTF8(t, "port", id, "4318")
			require.Eventually(t, func() bool {
				out, _ := exec.Command("docker", "logs", id).CombinedOutput()
				return bytes.Contains(out, []byte("Everything is ready"))
			}, 20*time.Second, 200*time.Millisecond, "Collector did not start")
			conn, err := grpc.NewClient(grpcEndpoint, grpc.WithTransportCredentials(insecure.NewCredentials()),
				grpc.WithDefaultCallOptions(grpc.ForceCodec(otlpWireCodec{})))
			require.NoError(t, err)
			t.Cleanup(func() { require.NoError(t, conn.Close()) })

			for _, protocol := range []string{"grpc", "http"} {
				for signal, payload := range input {
					t.Run(protocol+"/"+signal, func(t *testing.T) {
						ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
						defer cancel()
						result := sendUTF8OTLP(t, ctx, conn, httpEndpoint, protocol, signal, payload)
						require.Equal(t, policy.rejected, result.RejectedSpans())
						if policy.rejected > 0 {
							require.NotEmpty(t, result.ErrorMessage())
						} else {
							require.Empty(t, result.ErrorMessage())
						}

						if policy.name == "reject" && signal == "profiles" {
							// An invalid shared dictionary causes the whole profiles request to be rejected.
							require.Empty(t, forwarded)
							good := sendUTF8OTLP(t, ctx, conn, httpEndpoint, protocol, signal, validOnly[signal])
							require.Zero(t, good.RejectedSpans())
							require.Empty(t, good.ErrorMessage())
						}
						select {
						case got := <-forwarded:
							require.Equal(t, policy.expected[signal], got)
						case <-ctx.Done():
							t.Fatal("Collector did not forward the expected telemetry")
						}
					})
				}
			}
		})
	}
}

// All OTLP signals use the same protobuf field layout for partial success.
func sendUTF8OTLP(t *testing.T, ctx context.Context, conn *grpc.ClientConn, httpEndpoint, protocol, signal string, payload []byte) ptraceotlp.ExportPartialSuccess {
	t.Helper()
	version := "v1"
	if signal == "profiles" {
		version = "v1development"
	}
	var response []byte
	if protocol == "grpc" {
		packageName := signal
		service := strings.ToUpper(signal[:1]) + signal[1:]
		if signal == "traces" {
			packageName = "trace"
			service = "Trace"
		}
		method := fmt.Sprintf("/opentelemetry.proto.collector.%s.%s.%sService/Export", packageName, version, service)
		require.NoError(t, conn.Invoke(ctx, method, payload, &response))
	} else {
		path := fmt.Sprintf("http://%s/%s/%s", httpEndpoint, version, signal)
		req, err := http.NewRequestWithContext(ctx, http.MethodPost, path, bytes.NewReader(payload))
		require.NoError(t, err)
		req.Header.Set("Content-Type", "application/x-protobuf")
		resp, err := http.DefaultClient.Do(req)
		require.NoError(t, err)
		defer resp.Body.Close()
		response, err = io.ReadAll(resp.Body)
		require.NoError(t, err)
		require.Equal(t, http.StatusOK, resp.StatusCode, string(response))
	}
	result := ptraceotlp.NewExportResponse()
	require.NoError(t, result.UnmarshalProto(response))
	return result.PartialSuccess()
}

func dockerUTF8(t *testing.T, args ...string) string {
	t.Helper()
	output, err := exec.Command("docker", args...).CombinedOutput()
	require.NoError(t, err, "%s", output)
	return strings.TrimSpace(string(output))
}
