package e2e

import (
	"context"
	"fmt"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/open-telemetry/opentelemetry-collector-contrib/pkg/xk8stest"
	"github.com/stretchr/testify/require"
	"go.opentelemetry.io/collector/consumer/consumertest"
	"go.opentelemetry.io/collector/pdata/pcommon"
	"go.opentelemetry.io/collector/pdata/ptrace"
	corev1 "k8s.io/api/core/v1"
	apierrors "k8s.io/apimachinery/pkg/api/errors"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/apis/meta/v1/unstructured"
	"k8s.io/apimachinery/pkg/runtime/schema"
)

const instrumentationWebhookTraceTimeout = 3 * time.Minute

func TestE2E_InstrumentationWebhookNoCRDs(t *testing.T) {
	requireRequiredNodeArch := os.Getenv("REQUIRE_INSTRUMENTATION_WEBHOOK_NODE_ARCH") == "1"

	kubeconfigPath := testKubeConfig
	if kubeConfigFromEnv := os.Getenv(kubeConfigEnvVar); kubeConfigFromEnv != "" {
		kubeconfigPath = kubeConfigFromEnv
	}

	k8sClient, err := xk8stest.NewK8sClient(kubeconfigPath)
	require.NoError(t, err)

	require.NoError(t, waitForInstrumentationWebhookManager(k8sClient))

	ns := fmt.Sprintf("instrumentation-webhook-e2e-%s", uuid.NewString()[:8])
	nsObj := &unstructured.Unstructured{Object: map[string]any{
		"apiVersion": "v1",
		"kind":       "Namespace",
		"metadata": map[string]any{
			"name": ns,
		},
	}}
	_, err = k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("namespaces")).Create(context.Background(), nsObj, metav1.CreateOptions{})
	require.NoError(t, err)
	t.Cleanup(func() {
		_ = xk8stest.DeleteObject(k8sClient, nsObj)
	})

	tracesConsumer := new(consumertest.TracesSink)
	shutdownSink := StartUpSinks(t, ReceiverSinks{
		Traces: &TraceSinkConfig{
			Consumer: tracesConsumer,
			Ports: &ReceiverPorts{
				Grpc: 4321,
			},
		},
	})
	defer shutdownSink()

	webserverSecurityContext := map[string]any{
		"runAsUser":  int64(1000),
		"runAsGroup": int64(3000),
		"fsGroup":    int64(3000),
	}

	tests := []struct {
		name              string
		annotation        string
		image             string
		port              int
		path              string
		command           []string
		expectedInit      []string
		expectedContainer string
		expectedEnv       string
		assertProtocolEnv bool
		extraAnnotations  map[string]string
		requiredNodeArch  string
		skipReason        string
		securityContext   map[string]any
		containerEnv      []map[string]any
		volumes           []any
		volumeMounts      []any
		createNginxConf   bool
	}{
		{
			name:              "java",
			annotation:        "instrumentation.opentelemetry.io/inject-java",
			image:             "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-java:main",
			port:              8080,
			path:              "/",
			expectedInit:      []string{"opentelemetry-auto-instrumentation-java"},
			expectedContainer: "app",
			expectedEnv:       "JAVA_TOOL_OPTIONS",
			assertProtocolEnv: true,
		},
		{
			name:              "python",
			annotation:        "instrumentation.opentelemetry.io/inject-python",
			image:             "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-python:main",
			port:              8080,
			path:              "/",
			expectedInit:      []string{"opentelemetry-auto-instrumentation-python"},
			expectedContainer: "app",
			expectedEnv:       "PYTHONPATH",
			assertProtocolEnv: true,
		},
		{
			name:              "nodejs",
			annotation:        "instrumentation.opentelemetry.io/inject-nodejs",
			image:             "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-nodejs:main",
			port:              3000,
			path:              "/rolldice",
			expectedInit:      []string{"opentelemetry-auto-instrumentation-nodejs"},
			expectedContainer: "app",
			expectedEnv:       "NODE_OPTIONS",
			assertProtocolEnv: true,
		},
		{
			name:              "dotnet",
			annotation:        "instrumentation.opentelemetry.io/inject-dotnet",
			image:             "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-dotnet:main",
			port:              8080,
			path:              "/rolldice",
			expectedInit:      []string{"opentelemetry-auto-instrumentation-dotnet"},
			expectedContainer: "app",
			expectedEnv:       "CORECLR_ENABLE_PROFILING",
			assertProtocolEnv: true,
			requiredNodeArch:  "amd64",
			skipReason:        "the .NET auto-instrumentation profiler artifacts used by the operator are x64-only",
			securityContext:   webserverSecurityContext,
			containerEnv: []map[string]any{
				{"name": "ASPNETCORE_URLS", "value": "http://+:8080"},
			},
		},
		{
			name:       "apache",
			annotation: "instrumentation.opentelemetry.io/inject-apache-httpd",
			// Same fixture as the operator e2e: httpd:2.4 already listening on 8080, writable as uid 1000.
			// A custom command overlay races the clone/attach inits (they copy image conf, not the rewritten one).
			image: "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-apache-httpd:main",
			port:  8080,
			path:  "/",
			expectedInit: []string{
				"otel-agent-source-container-clone",
				"otel-agent-attach-apache",
			},
			expectedContainer: "app",
			requiredNodeArch:  "amd64",
			skipReason:        "the Apache HTTPD auto-instrumentation agent is x64/linux glibc only",
			securityContext:   webserverSecurityContext,
		},
		{
			name:       "nginx",
			annotation: "instrumentation.opentelemetry.io/inject-nginx",
			image:      "mirror.gcr.io/nginxinc/nginx-unprivileged:1.25.3",
			port:       8765,
			path:       "/",
			expectedInit: []string{
				"otel-agent-source-container-clone",
				"otel-agent-attach-nginx",
			},
			expectedContainer: "app",
			requiredNodeArch:  "amd64",
			skipReason:        "the nginx auto-instrumentation agent is x64/linux glibc only",
			securityContext:   webserverSecurityContext,
			containerEnv: []map[string]any{
				{"name": "LD_LIBRARY_PATH", "value": "/opt"},
			},
			volumeMounts: []any{
				map[string]any{
					"name":      "nginx-conf",
					"mountPath": "/etc/nginx/nginx.conf",
					"subPath":   "nginx.conf",
					"readOnly":  true,
				},
			},
			volumes: []any{
				map[string]any{
					"name": "nginx-conf",
					"configMap": map[string]any{
						"name": "nginx-conf",
						"items": []any{
							map[string]any{
								"key":  "nginx.conf",
								"path": "nginx.conf",
							},
						},
					},
				},
			},
			createNginxConf: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if tc.requiredNodeArch != "" && !clusterHasNodeArchitecture(t, k8sClient, tc.requiredNodeArch) {
				if requireRequiredNodeArch {
					t.Fatalf("%s signal test requires a %s node: %s", tc.name, tc.requiredNodeArch, tc.skipReason)
				}
				t.Skipf("%s signal test requires a %s node: %s", tc.name, tc.requiredNodeArch, tc.skipReason)
			}

			if tc.createNginxConf {
				createNginxConfConfigMap(t, k8sClient, ns)
			}

			deployment := instrumentationWebhookDeploymentFromSpec(ns, webhookAppSpec{
				name:             tc.name,
				image:            tc.image,
				port:             tc.port,
				path:             tc.path,
				command:          tc.command,
				extraAnnotations: tc.extraAnnotations,
				nodeArch:         tc.requiredNodeArch,
				securityContext:  tc.securityContext,
				containerEnv:     tc.containerEnv,
				volumes:          tc.volumes,
				volumeMounts:     tc.volumeMounts,
			})
			created, err := k8sClient.DynamicClient.Resource(appsV1Deployments()).Namespace(ns).Create(context.Background(), deployment, metav1.CreateOptions{})
			require.NoError(t, err)
			t.Cleanup(func() {
				_ = xk8stest.DeleteObject(k8sClient, created)
			})

			readyTimeout := 3 * time.Minute
			if tc.name == "apache" || tc.name == "nginx" {
				readyTimeout = 6 * time.Minute
			}

			baselinePod := waitForDeploymentReadyPod(t, k8sClient, ns, created.GetName(), "", readyTimeout)
			curlPod(t, k8sClient, ns, baselinePod.GetName(), tc.port, tc.path)
			requireNoTraceForPod(t, tracesConsumer, baselinePod.GetName(), 15*time.Second)

			err = injectDeploymentInstrumentation(k8sClient, ns, created.GetName(), tc.annotation)
			require.NoError(t, err)

			instrumentedPod := waitForDeploymentReadyPod(t, k8sClient, ns, created.GetName(), baselinePod.GetName(), readyTimeout)

			for _, initName := range tc.expectedInit {
				require.Truef(t, hasContainer(instrumentedPod, "initContainers", initName), "expected init container %q in pod %s", initName, tc.name)
			}
			if tc.expectedContainer != "" {
				require.Truef(t, hasContainer(instrumentedPod, "containers", tc.expectedContainer), "expected container %q in pod %s", tc.expectedContainer, tc.name)
			}
			if tc.expectedEnv != "" {
				require.Truef(t, containerHasEnv(instrumentedPod, tc.expectedContainer, tc.expectedEnv), "expected env %q on container %q in pod %s", tc.expectedEnv, tc.expectedContainer, tc.name)
			}
			if tc.assertProtocolEnv {
				require.Truef(t, containerHasEnv(instrumentedPod, tc.expectedContainer, "OTEL_EXPORTER_OTLP_PROTOCOL"), "expected protocol env on container %q in pod %s", tc.expectedContainer, tc.name)
			}

			curlPod(t, k8sClient, ns, instrumentedPod.GetName(), tc.port, tc.path)
			if tc.name == "nginx" || tc.name == "apache" {
				// C++ webserver SDK batches; a second request after the module is live is cheap insurance.
				curlPod(t, k8sClient, ns, instrumentedPod.GetName(), tc.port, tc.path)
			}
			requireTraceForPod(t, tracesConsumer, instrumentedPod.GetName(), created.GetName())
		})
	}
}

func appsV1Deployments() schema.GroupVersionResource {
	return schema.GroupVersionResource{Group: "apps", Version: "v1", Resource: "deployments"}
}

func clusterHasNodeArchitecture(t *testing.T, k8sClient *xk8stest.K8sClient, architecture string) bool {
	t.Helper()

	nodes, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("nodes")).List(context.Background(), metav1.ListOptions{})
	require.NoError(t, err)
	require.NotEmpty(t, nodes.Items, "expected at least one Kubernetes node")
	for _, node := range nodes.Items {
		got, found, _ := unstructured.NestedString(node.Object, "status", "nodeInfo", "architecture")
		if found && got == architecture {
			return true
		}
	}
	return false
}

func waitForInstrumentationWebhookManager(k8sClient *xk8stest.K8sClient) error {
	deployments := schema.GroupVersionResource{Group: "apps", Version: "v1", Resource: "deployments"}
	return eventually(5*time.Minute, 2*time.Second, func() (bool, error) {
		list, err := k8sClient.DynamicClient.Resource(deployments).Namespace("default").List(context.Background(), metav1.ListOptions{
			LabelSelector: "app.kubernetes.io/name=otel-autoinstrumentation,app.kubernetes.io/component=controller-manager",
		})
		if err != nil {
			return false, err
		}
		for _, item := range list.Items {
			ready, _, _ := unstructured.NestedInt64(item.Object, "status", "readyReplicas")
			if ready > 0 {
				return true, nil
			}
		}
		return false, nil
	})
}

type webhookAppSpec struct {
	name             string
	annotation       string
	image            string
	port             int
	path             string
	command          []string
	extraAnnotations map[string]string
	nodeArch         string
	securityContext  map[string]any
	containerEnv     []map[string]any
	volumes          []any
	volumeMounts     []any
}

func instrumentationWebhookDeployment(name, namespace, annotation, image string, port int, path string, command []string, extraAnnotations map[string]string, nodeArch string) *unstructured.Unstructured {
	return instrumentationWebhookDeploymentFromSpec(namespace, webhookAppSpec{
		name:             name,
		annotation:       annotation,
		image:            image,
		port:             port,
		path:             path,
		command:          command,
		extraAnnotations: extraAnnotations,
		nodeArch:         nodeArch,
	})
}

func instrumentationWebhookDeploymentFromSpec(namespace string, spec webhookAppSpec) *unstructured.Unstructured {
	appName := "instwebhook-" + spec.name
	annotations := map[string]any{}
	if spec.annotation != "" {
		annotations[spec.annotation] = "true"
	}
	for k, v := range spec.extraAnnotations {
		annotations[k] = v
	}
	container := map[string]any{
		"name":  "app",
		"image": spec.image,
		"ports": []any{
			map[string]any{
				"name":          "http",
				"containerPort": spec.port,
			},
		},
		"readinessProbe": map[string]any{
			"httpGet": map[string]any{
				"path": spec.path,
				"port": spec.port,
			},
			"initialDelaySeconds": int64(5),
			"periodSeconds":       int64(5),
			"timeoutSeconds":      int64(2),
			"failureThreshold":    int64(12),
		},
	}
	if len(spec.command) > 0 {
		container["command"] = stringSliceToAny(spec.command)
	}
	if len(spec.containerEnv) > 0 {
		envs := make([]any, 0, len(spec.containerEnv))
		for _, env := range spec.containerEnv {
			envs = append(envs, env)
		}
		container["env"] = envs
	}
	if len(spec.volumeMounts) > 0 {
		container["volumeMounts"] = spec.volumeMounts
	}

	podSpec := map[string]any{
		"containers": []any{
			container,
		},
	}
	if spec.nodeArch != "" {
		podSpec["nodeSelector"] = map[string]any{
			"kubernetes.io/arch": spec.nodeArch,
		}
	}
	if spec.securityContext != nil {
		podSpec["securityContext"] = spec.securityContext
	}
	if len(spec.volumes) > 0 {
		podSpec["volumes"] = spec.volumes
	}

	return &unstructured.Unstructured{Object: map[string]any{
		"apiVersion": "apps/v1",
		"kind":       "Deployment",
		"metadata": map[string]any{
			"name":      appName,
			"namespace": namespace,
		},
		"spec": map[string]any{
			"replicas": int64(1),
			"strategy": map[string]any{
				"type": "Recreate",
			},
			"selector": map[string]any{
				"matchLabels": map[string]any{
					"app": appName,
				},
			},
			"template": map[string]any{
				"metadata": map[string]any{
					"annotations": annotations,
					"labels": map[string]any{
						"app": appName,
					},
				},
				"spec": podSpec,
			},
		},
	}}
}

func createNginxConfConfigMap(t *testing.T, k8sClient *xk8stest.K8sClient, namespace string) {
	t.Helper()

	conf, err := os.ReadFile("testdata/nginx-e2e.conf")
	require.NoError(t, err)

	cm := &unstructured.Unstructured{Object: map[string]any{
		"apiVersion": "v1",
		"kind":       "ConfigMap",
		"metadata": map[string]any{
			"name":      "nginx-conf",
			"namespace": namespace,
		},
		"data": map[string]any{
			"nginx.conf": string(conf),
		},
	}}
	created, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("configmaps")).Namespace(namespace).Create(context.Background(), cm, metav1.CreateOptions{})
	require.NoError(t, err)
	t.Cleanup(func() {
		_ = xk8stest.DeleteObject(k8sClient, created)
	})
}

func stringSliceToAny(values []string) []any {
	out := make([]any, 0, len(values))
	for _, value := range values {
		out = append(out, value)
	}
	return out
}

func waitForPodReady(t *testing.T, k8sClient *xk8stest.K8sClient, namespace, podName string) {
	t.Helper()

	require.Eventuallyf(t, func() bool {
		pod, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("pods")).Namespace(namespace).Get(context.Background(), podName, metav1.GetOptions{})
		if err != nil {
			return false
		}
		return podIsReady(pod)
	}, 3*time.Minute, 2*time.Second, "pod %s/%s did not become ready", namespace, podName)
}

func waitForDeploymentReadyPod(t *testing.T, k8sClient *xk8stest.K8sClient, namespace, deploymentName, excludedPodName string, timeout time.Duration) *unstructured.Unstructured {
	t.Helper()

	if timeout == 0 {
		timeout = 3 * time.Minute
	}

	deadline := time.Now().Add(timeout)
	for time.Now().Before(deadline) {
		pods, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("pods")).Namespace(namespace).List(context.Background(), metav1.ListOptions{
			LabelSelector: "app=" + deploymentName,
		})
		if err == nil {
			for i := range pods.Items {
				pod := &pods.Items[i]
				if pod.GetName() == excludedPodName {
					continue
				}
				if podIsReady(pod) {
					return pod
				}
			}
		}
		time.Sleep(2 * time.Second)
	}

	t.Fatalf("deployment %s/%s did not produce a ready pod\n%s", namespace, deploymentName, dumpDeploymentStatus(k8sClient, namespace, deploymentName, excludedPodName))
	return nil
}

func dumpDeploymentStatus(k8sClient *xk8stest.K8sClient, namespace, deploymentName, excludedPodName string) string {
	var b strings.Builder
	pods, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("pods")).Namespace(namespace).List(context.Background(), metav1.ListOptions{
		LabelSelector: "app=" + deploymentName,
	})
	if err != nil {
		fmt.Fprintf(&b, "list pods: %v\n", err)
		return b.String()
	}
	if len(pods.Items) == 0 {
		b.WriteString("no pods matched label app=" + deploymentName + "\n")
	}
	for i := range pods.Items {
		pod := &pods.Items[i]
		if pod.GetName() == excludedPodName {
			fmt.Fprintf(&b, "pod %s excluded (previous replica)\n", pod.GetName())
			continue
		}
		phase, _, _ := unstructured.NestedString(pod.Object, "status", "phase")
		msg, _, _ := unstructured.NestedString(pod.Object, "status", "message")
		fmt.Fprintf(&b, "pod %s phase=%s message=%s ready=%v\n", pod.GetName(), phase, msg, podIsReady(pod))
		appendContainerStatusDump(&b, pod, "initContainerStatuses")
		appendContainerStatusDump(&b, pod, "containerStatuses")
		appendInitEnvDump(&b, pod)
	}
	rss, err := k8sClient.DynamicClient.Resource(appsV1ReplicaSets()).Namespace(namespace).List(context.Background(), metav1.ListOptions{
		LabelSelector: "app=" + deploymentName,
	})
	if err != nil {
		fmt.Fprintf(&b, "list replicasets: %v\n", err)
		return b.String()
	}
	for i := range rss.Items {
		rs := rss.Items[i]
		replicas, _, _ := unstructured.NestedInt64(rs.Object, "status", "replicas")
		ready, _, _ := unstructured.NestedInt64(rs.Object, "status", "readyReplicas")
		fmt.Fprintf(&b, "replicaset %s replicas=%d ready=%d\n", rs.GetName(), replicas, ready)
		conds, found, _ := unstructured.NestedSlice(rs.Object, "status", "conditions")
		if !found {
			continue
		}
		for _, raw := range conds {
			cond, ok := raw.(map[string]any)
			if !ok {
				continue
			}
			fmt.Fprintf(&b, "  condition type=%v status=%v reason=%v message=%v\n", cond["type"], cond["status"], cond["reason"], cond["message"])
		}
	}
	return b.String()
}

func appendContainerStatusDump(b *strings.Builder, pod *unstructured.Unstructured, field string) {
	statuses, found, _ := unstructured.NestedSlice(pod.Object, "status", field)
	if !found {
		return
	}
	for _, raw := range statuses {
		status, ok := raw.(map[string]any)
		if !ok {
			continue
		}
		fmt.Fprintf(b, "  %s %v ready=%v state=%v lastState=%v\n", field, status["name"], status["ready"], status["state"], status["lastState"])
	}
}

func appendInitEnvDump(b *strings.Builder, pod *unstructured.Unstructured) {
	inits, found, _ := unstructured.NestedSlice(pod.Object, "spec", "initContainers")
	if !found {
		return
	}
	for _, raw := range inits {
		container, ok := raw.(map[string]any)
		if !ok {
			continue
		}
		name, _ := container["name"].(string)
		if !strings.Contains(name, "otel-agent-attach") {
			continue
		}
		envs, _, _ := unstructured.NestedSlice(container, "env")
		names := make([]string, 0, len(envs))
		for _, envRaw := range envs {
			env, ok := envRaw.(map[string]any)
			if !ok {
				continue
			}
			envName, _ := env["name"].(string)
			names = append(names, envName)
		}
		fmt.Fprintf(b, "  attach env order=%v\n", names)
	}
}

func appsV1ReplicaSets() schema.GroupVersionResource {
	return schema.GroupVersionResource{Group: "apps", Version: "v1", Resource: "replicasets"}
}

func podIsReady(pod *unstructured.Unstructured) bool {
	status, ok := pod.Object["status"].(map[string]any)
	if !ok || status["phase"] != string(corev1.PodRunning) {
		return false
	}
	statuses, found, _ := unstructured.NestedSlice(pod.Object, "status", "containerStatuses")
	if !found || len(statuses) == 0 {
		return false
	}
	for _, raw := range statuses {
		containerStatus, ok := raw.(map[string]any)
		if !ok || containerStatus["ready"] != true {
			return false
		}
	}
	return true
}

func injectDeploymentInstrumentation(k8sClient *xk8stest.K8sClient, namespace, deploymentName, annotation string) error {
	deployment, err := k8sClient.DynamicClient.Resource(appsV1Deployments()).Namespace(namespace).Get(context.Background(), deploymentName, metav1.GetOptions{})
	if err != nil {
		return err
	}

	spec := deployment.Object["spec"].(map[string]any)
	template := spec["template"].(map[string]any)
	metadata := template["metadata"].(map[string]any)
	annotations, ok := metadata["annotations"].(map[string]any)
	if !ok {
		annotations = map[string]any{}
		metadata["annotations"] = annotations
	}
	annotations[annotation] = "true"
	annotations["instrumentation-webhook-e2e.coralogix.com/rollout"] = time.Now().Format(time.RFC3339Nano)

	_, err = k8sClient.DynamicClient.Resource(appsV1Deployments()).Namespace(namespace).Update(context.Background(), deployment, metav1.UpdateOptions{})
	return err
}

func curlPod(t *testing.T, k8sClient *xk8stest.K8sClient, namespace, targetPod string, port int, path string) {
	t.Helper()

	target, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("pods")).Namespace(namespace).Get(context.Background(), targetPod, metav1.GetOptions{})
	require.NoError(t, err)

	podIP, found, _ := unstructured.NestedString(target.Object, "status", "podIP")
	require.Truef(t, found && podIP != "", "pod %s/%s does not have an IP", namespace, targetPod)

	requestPodName := fmt.Sprintf("curl-%s-%s", targetPod, uuid.NewString()[:6])
	requestPod := &unstructured.Unstructured{Object: map[string]any{
		"apiVersion": "v1",
		"kind":       "Pod",
		"metadata": map[string]any{
			"name":      requestPodName,
			"namespace": namespace,
			"labels": map[string]any{
				"app": "instrumentation-webhook-curl",
			},
		},
		"spec": map[string]any{
			"restartPolicy": "Never",
			"containers": []any{
				map[string]any{
					"name":  "curl",
					"image": "curlimages/curl:8.10.1",
					"command": []any{
						"sh",
						"-c",
						fmt.Sprintf("for i in $(seq 1 30); do curl -fsS --max-time 5 http://%s:%d%s && exit 0; sleep 2; done; exit 1", podIP, port, path),
					},
				},
			},
		},
	}}

	created, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("pods")).Namespace(namespace).Create(context.Background(), requestPod, metav1.CreateOptions{})
	require.NoError(t, err)
	t.Cleanup(func() {
		_ = xk8stest.DeleteObject(k8sClient, created)
	})

	require.Eventuallyf(t, func() bool {
		got, err := k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("pods")).Namespace(namespace).Get(context.Background(), requestPodName, metav1.GetOptions{})
		if err != nil {
			return false
		}
		phase, found, _ := unstructured.NestedString(got.Object, "status", "phase")
		if phase == string(corev1.PodFailed) {
			t.Logf("curl pod %s failed", requestPodName)
		}
		return found && phase == string(corev1.PodSucceeded)
	}, 2*time.Minute, 2*time.Second, "curl pod %s failed to request %s", requestPodName, targetPod)
}

func requireNoTraceForPod(t *testing.T, tracesConsumer *consumertest.TracesSink, podName string, duration time.Duration) {
	t.Helper()

	require.Neverf(t, func() bool {
		return tracesContainPod(tracesConsumer.AllTraces(), podName, "")
	}, duration, time.Second, "received traces for uninstrumented pod %s", podName)
}

func requireTraceForPod(t *testing.T, tracesConsumer *consumertest.TracesSink, podName, workloadName string) {
	t.Helper()

	deadline := time.Now().Add(instrumentationWebhookTraceTimeout)
	for time.Now().Before(deadline) {
		if tracesContainPod(tracesConsumer.AllTraces(), podName, workloadName) {
			return
		}
		time.Sleep(2 * time.Second)
	}

	t.Fatalf("did not receive traces for instrumented pod %s (workload %s); resources=%v", podName, workloadName, traceResourceSummaries(tracesConsumer.AllTraces()))
}

func tracesContainPod(batches []ptrace.Traces, podName, workloadName string) bool {
	for _, batch := range batches {
		for i := 0; i < batch.ResourceSpans().Len(); i++ {
			if resourceHasIdentity(batch.ResourceSpans().At(i).Resource().Attributes(), podName, workloadName) {
				return true
			}
		}
	}
	return false
}

func resourceHasIdentity(attrs pcommon.Map, podName, workloadName string) bool {
	matched := false
	attrs.Range(func(_ string, v pcommon.Value) bool {
		val := v.AsString()
		if val == "" {
			return true
		}
		if val == podName || strings.Contains(val, podName) {
			matched = true
			return false
		}
		if workloadName != "" && (val == workloadName || strings.Contains(val, workloadName)) {
			matched = true
			return false
		}
		return true
	})
	return matched
}

func traceResourceSummaries(batches []ptrace.Traces) []string {
	var out []string
	for _, batch := range batches {
		for i := 0; i < batch.ResourceSpans().Len(); i++ {
			attrs := batch.ResourceSpans().At(i).Resource().Attributes()
			parts := make([]string, 0, attrs.Len())
			attrs.Range(func(k string, v pcommon.Value) bool {
				parts = append(parts, k+"="+v.AsString())
				return true
			})
			if len(parts) == 0 {
				parts = append(parts, "(empty resource)")
			}
			out = append(out, strings.Join(parts, ","))
			if len(out) == 8 {
				return out
			}
		}
	}
	return out
}

func hasContainer(obj *unstructured.Unstructured, field, name string) bool {
	containers, found, _ := unstructured.NestedSlice(obj.Object, "spec", field)
	if !found {
		return false
	}
	for _, raw := range containers {
		container, ok := raw.(map[string]any)
		if ok && container["name"] == name {
			return true
		}
	}
	return false
}

func containerHasEnv(obj *unstructured.Unstructured, containerName, envName string) bool {
	containers, found, _ := unstructured.NestedSlice(obj.Object, "spec", "containers")
	if !found {
		return false
	}
	for _, raw := range containers {
		container, ok := raw.(map[string]any)
		if !ok || container["name"] != containerName {
			continue
		}
		envs, ok := container["env"].([]any)
		if !ok {
			return false
		}
		for _, rawEnv := range envs {
			env, ok := rawEnv.(map[string]any)
			if ok && env["name"] == envName {
				return true
			}
		}
	}
	return false
}

func eventually(timeout, interval time.Duration, check func() (bool, error)) error {
	deadline := time.Now().Add(timeout)
	var lastErr error
	for time.Now().Before(deadline) {
		ok, err := check()
		if err != nil {
			if !apierrors.IsNotFound(err) {
				lastErr = err
			}
		}
		if ok {
			return nil
		}
		time.Sleep(interval)
	}
	if lastErr != nil {
		return lastErr
	}
	return fmt.Errorf("condition not met within %s", timeout)
}

func TestE2E_SDKInjection(t *testing.T) {
	kubeconfigPath := testKubeConfig
	if kubeConfigFromEnv := os.Getenv(kubeConfigEnvVar); kubeConfigFromEnv != "" {
		kubeconfigPath = kubeConfigFromEnv
	}

	k8sClient, err := xk8stest.NewK8sClient(kubeconfigPath)
	require.NoError(t, err)

	require.NoError(t, waitForInstrumentationWebhookManager(k8sClient))

	ns := fmt.Sprintf("sdk-injection-e2e-%s", uuid.NewString()[:8])
	nsObj := &unstructured.Unstructured{Object: map[string]any{
		"apiVersion": "v1",
		"kind":       "Namespace",
		"metadata": map[string]any{
			"name": ns,
		},
	}}
	_, err = k8sClient.DynamicClient.Resource(corev1.SchemeGroupVersion.WithResource("namespaces")).Create(context.Background(), nsObj, metav1.CreateOptions{})
	require.NoError(t, err)
	t.Cleanup(func() {
		_ = xk8stest.DeleteObject(k8sClient, nsObj)
	})

	tracesConsumer := new(consumertest.TracesSink)
	shutdownSink := StartUpSinks(t, ReceiverSinks{
		Traces: &TraceSinkConfig{
			Consumer: tracesConsumer,
			Ports: &ReceiverPorts{
				Grpc: 4321,
			},
		},
	})
	defer shutdownSink()

	tests := []struct {
		name           string
		image          string
		port           int
		path           string
		command        []string
		expectedEnvs   []string
		noExpectedInit bool
	}{
		{
			name:  "sdk-only-python",
			image: "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-python:main",
			port:  8080,
			path:  "/",
			expectedEnvs: []string{
				"OTEL_EXPORTER_OTLP_ENDPOINT",
				"OTEL_NODE_IP",
				"OTEL_TRACES_SAMPLER",
				"OTEL_LOGS_EXPORTER",
			},
			noExpectedInit: true,
		},
		{
			name:  "sdk-only-java",
			image: "ghcr.io/open-telemetry/opentelemetry-operator/e2e-test-app-java:main",
			port:  8080,
			path:  "/",
			expectedEnvs: []string{
				"OTEL_EXPORTER_OTLP_ENDPOINT",
				"OTEL_NODE_IP",
				"OTEL_TRACES_SAMPLER",
				"OTEL_LOGS_EXPORTER",
			},
			noExpectedInit: true,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			deployment := instrumentationWebhookDeployment(tc.name, ns, "", tc.image, tc.port, tc.path, tc.command, nil, "")
			created, err := k8sClient.DynamicClient.Resource(appsV1Deployments()).Namespace(ns).Create(context.Background(), deployment, metav1.CreateOptions{})
			require.NoError(t, err)
			t.Cleanup(func() {
				_ = xk8stest.DeleteObject(k8sClient, created)
			})

			baselinePod := waitForDeploymentReadyPod(t, k8sClient, ns, created.GetName(), "", 0)
			curlPod(t, k8sClient, ns, baselinePod.GetName(), tc.port, tc.path)
			requireNoTraceForPod(t, tracesConsumer, baselinePod.GetName(), 15*time.Second)

			err = injectDeploymentInstrumentation(k8sClient, ns, created.GetName(), "instrumentation.opentelemetry.io/inject-sdk")
			require.NoError(t, err)

			instrumentedPod := waitForDeploymentReadyPod(t, k8sClient, ns, created.GetName(), baselinePod.GetName(), 0)

			if tc.noExpectedInit {
				initContainers, found, _ := unstructured.NestedSlice(instrumentedPod.Object, "spec", "initContainers")
				if found && len(initContainers) > 0 {
					t.Errorf("SDK-only injection should not add init containers, but found %d init containers", len(initContainers))
				}
			}

			for _, envName := range tc.expectedEnvs {
				require.Truef(t, containerHasEnv(instrumentedPod, "app", envName), "expected env %q on container 'app' in pod %s", envName, tc.name)
			}

			t.Logf("SDK-only injection verified for %s - environment variables injected without init containers", tc.name)
		})
	}
}
