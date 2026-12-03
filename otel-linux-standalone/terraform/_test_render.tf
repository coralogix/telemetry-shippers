locals {
  test_render_obi = templatefile("${path.module}/templates/user_data.sh.tmpl", {
    otel_config_b64 = "e30="
    otel_deb_url = "https://example.com/x.deb"
    enable_demo_workloads = false
    enable_telemetrygen = false
    telemetrygen_version = "v0.0.1"
    telemetrygen_go_version = "1.24.0"
    telemetrygen_endpoint = "localhost:4317"
    telemetrygen_insecure = true
    telemetrygen_rate = "10"
    telemetrygen_service_name = "s"
    telemetrygen_duration = "1s"
    coralogix_api_key = "k"
    enable_obi = true
    obi_version = "v0.10.0"
    obi_context_propagation = "headers,tcp"
    obi_config_b64 = base64gzip(trimspace(file("${path.module}/../obi/obi-config.yaml")))
  })
  test_render_noobi = templatefile("${path.module}/templates/user_data.sh.tmpl", {
    otel_config_b64 = "e30="
    otel_deb_url = "https://example.com/x.deb"
    enable_demo_workloads = false
    enable_telemetrygen = false
    telemetrygen_version = "v0.0.1"
    telemetrygen_go_version = "1.24.0"
    telemetrygen_endpoint = "localhost:4317"
    telemetrygen_insecure = true
    telemetrygen_rate = "10"
    telemetrygen_service_name = "s"
    telemetrygen_duration = "1s"
    coralogix_api_key = "k"
    enable_obi = false
    obi_version = "v0.10.0"
    obi_context_propagation = "headers,tcp"
    obi_config_b64 = ""
  })
}
