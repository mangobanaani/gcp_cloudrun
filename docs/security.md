# Security Best Practices

## Overview

This document outlines security best practices implemented in the Cloud Run infrastructure and recommendations for maintaining security.

## Authentication & Authorization

### Workload Identity Federation
- **Keyless Authentication**: No service account keys stored in GitHub
- **Short-lived Tokens**: Temporary credentials for CI/CD
- **Attribute-based Access**: Repository and branch-based access control

### IAM Best Practices
- **Principle of Least Privilege**: Minimal required permissions
- **Service Account Isolation**: Separate accounts per service
- **Regular Access Reviews**: Quarterly permission audits

## Network Security

### VPC Design
- **Private Subnets**: Database and internal services
- **Network Segmentation**: Separate subnets per tier
- **Private Google Access**: No external IP requirements

### Firewall Rules
- **Default Deny**: Explicit allow rules only
- **Health Check Access**: Google health check ranges
- **Internal Communication**: VPC-only communication

### Cloud Armor
```terraform
# DDoS Protection
adaptive_protection_config {
  layer_7_ddos_defense_config {
    enable = true
    rule_visibility = "STANDARD"
  }
}

# OWASP Protection
rule {
  action = "deny(403)"
  priority = "1000"
  match {
    expr {
      expression = "evaluatePreconfiguredExpr('sqli-stable')"
    }
  }
}
```

## Data Protection

### Encryption
- **In Transit**: TLS 1.2+ for all communications
- **At Rest**: Customer-managed keys (CMEK)
- **Database**: Transparent encryption enabled

### Secrets Management
```yaml
# Secret environment variables
secret_vars = {
  DB_PASSWORD = module.database.password_secret_name
  API_KEY     = "api-key-secret"
}
```

### Backup & Recovery
- **Automated Backups**: Daily database backups
- **Point-in-time Recovery**: 7-day transaction log retention
- **Cross-region Replication**: Production disaster recovery

## Container Security

### Image Security
```yaml
# Vulnerability scanning in CI/CD
- name: 'Run vulnerability scan'
  run: |
    gcloud container images scan \
      ${{ env.REGISTRY }}/${{ env.PROJECT_ID }}/${{ env.IMAGE_NAME }}:${{ github.sha }} \
      --quiet
```

### Binary Authorization
- **Image Attestation**: Signed container images only
- **Policy Enforcement**: Block unattested images
- **Base Image Control**: Approved base images only

### Runtime Security
- **Non-root User**: Containers run as non-privileged user
- **Read-only Root**: Immutable container filesystem
- **Resource Limits**: CPU and memory constraints

## Application Security

### Code Security
```javascript
// Security headers
app.use(helmet({
  contentSecurityPolicy: {
    directives: {
      defaultSrc: ["'self'"],
      scriptSrc: ["'self'", "'unsafe-inline'"],
      styleSrc: ["'self'", "'unsafe-inline'"],
      imgSrc: ["'self'", "data:", "https:"]
    }
  },
  hsts: {
    maxAge: 31536000,
    includeSubDomains: true,
    preload: true
  }
}));
```

### Input Validation
- **Schema Validation**: JSON schema validation
- **SQL Injection Protection**: Parameterized queries
- **XSS Prevention**: Output encoding

### Error Handling
```javascript
// Secure error handling
app.use((error, req, res, next) => {
  // Log detailed error internally
  console.error('Error:', error);
  
  // Return generic error to client
  res.status(500).json({ 
    error: 'Internal server error',
    requestId: req.headers['x-request-id']
  });
});
```

## Monitoring & Incident Response

### Security Monitoring
```yaml
# Security log sink
resource "google_logging_project_sink" "security_sink" {
  filter = "protoPayload.@type=\"type.googleapis.com/google.cloud.audit.AuditLog\""
}
```

### Alerting
- **Failed Authentication Attempts**: Threshold-based alerting
- **Suspicious Traffic Patterns**: Rate limiting triggers
- **Configuration Changes**: Audit log monitoring

### Incident Response
1. **Detection**: Automated monitoring alerts
2. **Assessment**: Security team notification
3. **Containment**: Automated and manual responses
4. **Recovery**: Service restoration procedures
5. **Post-incident**: Review and improve

## Compliance & Governance

### Audit Logging
```terraform
# Enable audit logs
resource "google_project_iam_audit_config" "audit" {
  project = var.project_id
  
  audit_log_config {
    log_type = "ADMIN_READ"
  }
  
  audit_log_config {
    log_type = "DATA_READ"
  }
  
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}
```

### Policy as Code
- **Terraform**: Infrastructure security policies
- **OPA/Gatekeeper**: Runtime policy enforcement
- **Security Scanning**: Automated compliance checks

### Data Residency
- **Regional Constraints**: Data stored in specified regions
- **Cross-border Transfers**: Documented and controlled
- **Retention Policies**: Automated data lifecycle

## Threat Model

### Attack Vectors
1. **External Attacks**: Internet-facing services
2. **Supply Chain**: Dependency vulnerabilities
3. **Insider Threats**: Privileged access abuse
4. **Configuration Drift**: Security misconfigurations

### Mitigations
1. **Defense in Depth**: Multiple security layers
2. **Zero Trust**: Verify every request
3. **Automation**: Reduce human error
4. **Monitoring**: Continuous security assessment

## Security Checklist

### Pre-deployment
- [ ] Security scan passes
- [ ] Secrets properly managed
- [ ] IAM permissions reviewed
- [ ] Network policies configured
- [ ] Encryption enabled

### Post-deployment
- [ ] Monitoring alerts configured
- [ ] Access logs reviewed
- [ ] Vulnerability scans scheduled
- [ ] Incident response tested
- [ ] Documentation updated

### Ongoing
- [ ] Regular security reviews
- [ ] Patch management process
- [ ] Access certification
- [ ] Security training
- [ ] Threat modeling updates

## Tools & Resources

### Security Tools
- **Cloud Security Command Center**: Centralized security management
- **Binary Authorization**: Container image security
- **Cloud KMS**: Key management service
- **Cloud Armor**: DDoS and WAF protection
- **VPC Flow Logs**: Network traffic analysis

### External Tools
- **Checkov**: Infrastructure security scanning
- **TFSec**: Terraform security analysis
- **Container Analysis**: Vulnerability scanning
- **SIEM Integration**: Security information management

### Training Resources
- [Google Cloud Security Best Practices](https://cloud.google.com/security/best-practices)
- [OWASP Top 10](https://owasp.org/www-project-top-ten/)
- [NIST Cybersecurity Framework](https://www.nist.gov/cyberframework)

## Contact Information

### Security Team
- **Email**: security@yourcompany.com
- **Slack**: #security-team
- **Emergency**: +1-xxx-xxx-xxxx

### Escalation
1. **Level 1**: Development team
2. **Level 2**: Platform/SRE team
3. **Level 3**: Security team
4. **Level 4**: Management/Executive team
