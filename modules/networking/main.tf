# Local values for consistent naming
locals {
  name_prefix = "${var.environment}-${var.project_id}"
  # Construct domain name based on environment and configuration
  domain_name     = var.subdomain_prefix != "" ? "${var.subdomain_prefix}.${var.domain_name}" : (var.environment != "prod" ? "${var.environment}.${var.domain_name}" : var.domain_name)
  ssl_policy_name = var.ssl_policy_name != "" ? var.ssl_policy_name : "${local.name_prefix}-ssl-policy"
}

# VPC Network
resource "google_compute_network" "vpc" {
  name                    = "${local.name_prefix}-vpc"
  auto_create_subnetworks = false
  description             = "VPC network for ${var.environment} environment"
}

# Private Subnet
resource "google_compute_subnetwork" "private" {
  name          = "${local.name_prefix}-private-subnet"
  ip_cidr_range = var.private_subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
  description   = "Private subnet for ${var.environment} environment"

  # Enable private Google access
  private_ip_google_access = true

  # Secondary IP ranges for GKE (if needed in future)
  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "192.168.0.0/18"
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "192.168.64.0/18"
  }
}

# Public Subnet
resource "google_compute_subnetwork" "public" {
  name          = "${local.name_prefix}-public-subnet"
  ip_cidr_range = var.public_subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
  description   = "Public subnet for ${var.environment} environment"
}

# Cloud Router for NAT Gateway
resource "google_compute_router" "router" {
  name    = "${local.name_prefix}-router"
  region  = var.region
  network = google_compute_network.vpc.id

  bgp {
    asn = 64514
  }
}

# NAT Gateway
resource "google_compute_router_nat" "nat" {
  name                               = "${local.name_prefix}-nat"
  router                             = google_compute_router.router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# VPC Connector for Cloud Run
resource "google_vpc_access_connector" "connector" {
  name          = "${local.name_prefix}-connector"
  region        = var.region
  network       = google_compute_network.vpc.name
  ip_cidr_range = "10.8.0.0/28"

  min_instances = 2
  max_instances = 3
}

# Health check for backend services
resource "google_compute_health_check" "backend_health_check" {
  name                = "${local.name_prefix}-backend-health-check"
  check_interval_sec  = 10
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 3

  http_health_check {
    port         = "80"
    request_path = "/health"
  }

  log_config {
    enable = true
  }
}

# Firewall rule for health checks
resource "google_compute_firewall" "allow_health_checks" {
  name    = "${local.name_prefix}-allow-health-checks"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["80", "443", "8080"]
  }

  source_ranges = [
    "130.211.0.0/22",
    "35.191.0.0/16"
  ]

  target_tags = ["allow-health-checks"]
}

# Firewall rule for internal communication
resource "google_compute_firewall" "allow_internal" {
  name    = "${local.name_prefix}-allow-internal"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "udp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "icmp"
  }

  source_ranges = [var.vpc_cidr]
  target_tags   = ["internal"]
}

# Firewall rule for SSH (if needed)
resource "google_compute_firewall" "allow_ssh" {
  name    = "${local.name_prefix}-allow-ssh"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"] # IAP range
  target_tags   = ["allow-ssh"]
}

# Global Load Balancer IP
resource "google_compute_global_address" "lb_ip" {
  name         = "${local.name_prefix}-lb-ip"
  address_type = "EXTERNAL"
  description  = "External IP for load balancer"
}

# SSL Policy for TLS 1.2+ enforcement
resource "google_compute_ssl_policy" "tls_policy" {
  name            = local.ssl_policy_name
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"

  # Specify strong cipher suites
  custom_features = [
    "TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256",
    "TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384",
    "TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256",
    "TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384",
    "TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305",
    "TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305"
  ]

  description = "SSL policy enforcing TLS 1.2+ with strong cipher suites"
}

# SSL Certificate (managed)
resource "google_compute_managed_ssl_certificate" "ssl_cert" {
  name = "${local.name_prefix}-ssl-cert"

  managed {
    domains = [local.domain_name]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Additional SSL certificate for www subdomain (if not prod)
resource "google_compute_managed_ssl_certificate" "www_ssl_cert" {
  count = var.environment != "prod" ? 0 : 1
  name  = "${local.name_prefix}-www-ssl-cert"

  managed {
    domains = ["www.${var.domain_name}"]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Backend service for Cloud Run
resource "google_compute_backend_service" "backend" {
  name                  = "${local.name_prefix}-backend"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  timeout_sec           = 30
  enable_cdn            = var.enable_cdn

  backend {
    group = google_compute_region_network_endpoint_group.neg.id
  }

  # CDN configuration
  dynamic "cdn_policy" {
    for_each = var.enable_cdn ? [1] : []
    content {
      cache_mode        = "CACHE_ALL_STATIC"
      default_ttl       = 3600
      max_ttl           = 86400
      client_ttl        = 3600
      negative_caching  = true
      serve_while_stale = 86400

      cache_key_policy {
        include_host           = true
        include_protocol       = true
        include_query_string   = false
        query_string_whitelist = []
      }

      negative_caching_policy {
        code = 404
        ttl  = 120
      }

      negative_caching_policy {
        code = 410
        ttl  = 120
      }
    }
  }

  log_config {
    enable      = true
    sample_rate = 1.0
  }

  # Security headers
  custom_request_headers = [
    "X-Forwarded-Proto: https",
    "X-Forwarded-For: {client_ip}"
  ]

  # Health check for backend
  health_checks = [google_compute_health_check.backend_health_check.id]
}

# Network Endpoint Group for Cloud Run
resource "google_compute_region_network_endpoint_group" "neg" {
  name                  = "${local.name_prefix}-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region

  cloud_run {
    service = "${var.environment}-cloudrun-web-service" # This will be created by Cloud Run module
  }
}

# URL Map
resource "google_compute_url_map" "url_map" {
  name            = "${local.name_prefix}-url-map"
  default_service = google_compute_backend_service.backend.id

  host_rule {
    hosts        = [local.domain_name]
    path_matcher = "main"
  }

  # Add www redirect rule for production
  dynamic "host_rule" {
    for_each = var.environment == "prod" ? [1] : []
    content {
      hosts        = ["www.${var.domain_name}"]
      path_matcher = "www_redirect"
    }
  }

  path_matcher {
    name            = "main"
    default_service = google_compute_backend_service.backend.id

    path_rule {
      paths   = ["/api/*"]
      service = google_compute_backend_service.api_backend.id
    }

    path_rule {
      paths   = ["/health", "/ready"]
      service = google_compute_backend_service.backend.id
    }
  }

  # WWW redirect path matcher for production
  dynamic "path_matcher" {
    for_each = var.environment == "prod" ? [1] : []
    content {
      name = "www_redirect"
      default_url_redirect {
        host_redirect          = var.domain_name
        https_redirect         = true
        redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
        strip_query            = false
      }
    }
  }

  # Security headers
  default_route_action {
    cors_policy {
      allow_credentials = false
      allow_headers     = ["Authorization", "Content-Type", "X-Requested-With"]
      allow_methods     = ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
      allow_origins     = ["https://${local.domain_name}"]
      expose_headers    = ["X-Custom-Header"]
      max_age           = 3600
      disabled          = false
    }
  }
}

# API Backend service
resource "google_compute_backend_service" "api_backend" {
  name                  = "${local.name_prefix}-api-backend"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  timeout_sec           = 30

  backend {
    group = google_compute_region_network_endpoint_group.api_neg.id
  }

  log_config {
    enable      = true
    sample_rate = 1.0
  }

  # Security headers for API
  custom_request_headers = [
    "X-Forwarded-Proto: https",
    "X-Forwarded-For: {client_ip}",
    "X-API-Gateway: cloud-run"
  ]

  # Health check for API backend
  health_checks = [google_compute_health_check.api_health_check.id]
}

# Health check for API services
resource "google_compute_health_check" "api_health_check" {
  name                = "${local.name_prefix}-api-health-check"
  check_interval_sec  = 10
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 3

  http_health_check {
    port         = "80"
    request_path = "/health"
  }

  log_config {
    enable = true
  }
}

# API Network Endpoint Group
resource "google_compute_region_network_endpoint_group" "api_neg" {
  name                  = "${local.name_prefix}-api-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region

  cloud_run {
    service = "${var.environment}-cloudrun-api-service" # This will be created by Cloud Run module
  }
}

# HTTPS Proxy
resource "google_compute_target_https_proxy" "https_proxy" {
  name    = "${local.name_prefix}-https-proxy"
  url_map = google_compute_url_map.url_map.id

  ssl_certificates = concat(
    [google_compute_managed_ssl_certificate.ssl_cert.id],
    var.environment == "prod" ? [google_compute_managed_ssl_certificate.www_ssl_cert[0].id] : []
  )

  ssl_policy = google_compute_ssl_policy.tls_policy.id

  # Enable QUIC for better performance
  quic_override = "ENABLE"
}

# Forwarding rule for HTTPS
resource "google_compute_global_forwarding_rule" "https_forwarding_rule" {
  name                  = "${local.name_prefix}-https-forwarding-rule"
  ip_protocol           = "TCP"
  load_balancing_scheme = "EXTERNAL"
  port_range            = "443"
  target                = google_compute_target_https_proxy.https_proxy.id
  ip_address            = google_compute_global_address.lb_ip.id
}

# HTTP to HTTPS redirect
resource "google_compute_url_map" "https_redirect" {
  name = "${local.name_prefix}-https-redirect"

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "http_proxy" {
  name    = "${local.name_prefix}-http-proxy"
  url_map = google_compute_url_map.https_redirect.id
}

resource "google_compute_global_forwarding_rule" "http_forwarding_rule" {
  name                  = "${local.name_prefix}-http-forwarding-rule"
  ip_protocol           = "TCP"
  load_balancing_scheme = "EXTERNAL"
  port_range            = "80"
  target                = google_compute_target_http_proxy.http_proxy.id
  ip_address            = google_compute_global_address.lb_ip.id
}
