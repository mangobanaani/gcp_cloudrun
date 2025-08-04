# Sandbox Environment Guide

The sandbox environment provides a safe, isolated space to test your infrastructure changes without affecting development, staging, or production environments.

## 🎯 Purpose

- **Test Infrastructure Changes**: Validate Terraform modifications before applying to real environments
- **CI/CD Pipeline Testing**: Ensure your GitHub Actions workflows work correctly
- **Feature Development**: Test new features in isolation
- **Security Testing**: Safely test security configurations and policies
- **Cost Optimization**: Test resource configurations without ongoing costs

## 🏗️ Architecture

The sandbox environment includes:

- **Minimal Resources**: Uses smallest instance sizes to minimize costs
- **Simplified Configuration**: Removes complex features for faster deployment
- **Auto-Cleanup**: Automatically destroys resources after testing
- **Unique Naming**: Uses random suffixes to avoid conflicts
- **Basic Monitoring**: Essential monitoring without full alerting

### Resources Created

- **Cloud Run**: Single "Hello World" service for testing
- **Load Balancer**: HTTPS load balancer with SSL certificate
- **VPC Network**: Basic networking with public/private subnets
- **Storage**: Single test bucket with short lifecycle
- **Security**: Basic Cloud Armor policies
- **Monitoring**: Essential monitoring without alerts
- **Pub/Sub**: Single topic/subscription for testing

## 🚀 Usage Methods

### 1. Local Development

Use the sandbox script for local testing:

```bash
# Create sandbox
./scripts/sandbox.sh create

# Test sandbox
./scripts/sandbox.sh test

# Check status
./scripts/sandbox.sh status

# Destroy sandbox
./scripts/sandbox.sh destroy
```

### 2. GitHub Actions (Manual)

Trigger sandbox via GitHub Actions:

1. Go to **Actions** tab in your repository
2. Select **"Sandbox Testing"** workflow
3. Click **"Run workflow"**
4. Configure options:
   - **Duration**: How long to keep sandbox (default: 30 minutes)
   - **Auto cleanup**: Whether to auto-destroy (default: true)

### 3. Pull Request Labels

Add the `sandbox` label to any pull request to automatically deploy a sandbox environment for testing that PR.

### 4. Commit Messages

Include `[sandbox]` in your commit message to trigger sandbox deployment:

```bash
git commit -m "Add new feature [sandbox]"
```

## 📋 Testing Checklist

When your sandbox is deployed, test the following:

### Basic Functionality
- [ ] **Connectivity**: Can you reach the sandbox URL?
- [ ] **HTTPS**: Is SSL certificate working?
- [ ] **Health Checks**: Are health endpoints responding?
- [ ] **Load Balancer**: Is traffic routing correctly?

### Infrastructure Validation
- [ ] **Terraform Plan**: Does `terraform plan` work without errors?
- [ ] **Resource Creation**: Are all expected resources created?
- [ ] **Networking**: Can services communicate internally?
- [ ] **Security**: Are security policies applied correctly?

### Performance Testing
- [ ] **Response Times**: Are response times acceptable?
- [ ] **Scaling**: Does auto-scaling work as expected?
- [ ] **Resource Usage**: Are resources used efficiently?

### Security Testing
- [ ] **Headers**: Are security headers present?
- [ ] **TLS**: Is TLS 1.2+ enforced?
- [ ] **Access Control**: Are access controls working?
- [ ] **Input Validation**: Test with various inputs

## 🔧 Configuration

### Environment Variables

The sandbox uses these Terraform variables:

```hcl
# Sandbox-specific overrides
variable "project_id" {
  description = "Google Cloud project ID"
  type        = string
}

variable "domain_name" {
  description = "Base domain name"
  type        = string
}

variable "notification_email" {
  description = "Email for notifications"
  type        = string
}
```

### Resource Limits

Sandbox resources are intentionally limited:

- **Cloud Run**: 0.5 CPU, 512Mi memory, max 2 instances
- **Storage**: 7-day lifecycle, standard storage class
- **Network**: Smaller CIDR ranges
- **CDN**: Disabled to save costs
- **Monitoring**: Basic metrics only

## 💰 Cost Management

### Cost Optimization
- Uses minimal instance sizes
- Auto-scaling from 0 instances
- Short-lived resources (auto-cleanup)
- No unnecessary premium features
- Efficient resource allocation

### Estimated Costs
- **Duration**: 30 minutes typical
- **Cost**: < $0.50 per sandbox run
- **Auto-cleanup**: Prevents runaway costs
- **Monitoring**: Cost alerts disabled for sandbox

## 🧹 Cleanup

### Automatic Cleanup
- **GitHub Actions**: Automatic cleanup after specified duration
- **Local Script**: Manual cleanup with confirmation
- **Labels**: Resources tagged for identification

### Manual Cleanup
If automatic cleanup fails:

```bash
# Using script
./scripts/sandbox.sh destroy

# Direct Terraform
cd environments/sandbox
terraform destroy -auto-approve

# Emergency cleanup via gcloud
gcloud compute instances list --filter="labels.environment=sandbox" --format="value(name)" | xargs -I {} gcloud compute instances delete {} --quiet
```

## 🔍 Monitoring

### During Testing
- Check Google Cloud Console for real-time metrics
- Monitor logs in Cloud Logging
- Watch resource usage in Cloud Monitoring
- Review security events in Cloud Security Command Center

### Post-Testing
- Review generated reports
- Check for any lingering resources
- Validate cleanup completion
- Document any issues found

## 📊 Outputs

Sandbox deployment provides useful outputs:

```json
{
  "sandbox_info": {
    "environment": "sandbox",
    "suffix": "a1b2c3d4",
    "subdomain": "sandbox-a1b2c3d4.example.com",
    "load_balancer_ip": "34.102.136.180",
    "cloud_run_urls": {
      "web": "https://sandbox-a1b2c3d4-web-service-xyz.a.run.app"
    },
    "storage_buckets": {
      "test": "sandbox-myproject-test-a1b2c3d4"
    },
    "created_at": "2025-08-04T10:30:00Z",
    "auto_delete": true
  },
  "test_urls": {
    "web_service": "https://sandbox-a1b2c3d4.example.com",
    "health_check": "https://sandbox-a1b2c3d4.example.com/health"
  }
}
```

## 🔧 Troubleshooting

### Common Issues

**Sandbox won't deploy:**
- Check prerequisites with `./scripts/verify-prerequisites.sh`
- Verify Secret Manager secrets exist
- Ensure Workload Identity Federation is configured

**Can't reach sandbox URL:**
- Wait for DNS propagation (up to 5 minutes)
- Check load balancer status in Google Cloud Console
- Verify SSL certificate provisioning

**Terraform errors:**
- Check if backend bucket exists
- Verify API permissions
- Review terraform.tfvars configuration

**Cleanup fails:**
- Try manual cleanup: `cd environments/sandbox && terraform destroy`
- Check for dependent resources
- Use gcloud commands for emergency cleanup

### Getting Help

1. **Check logs**: `./scripts/sandbox.sh logs`
2. **Verify status**: `./scripts/sandbox.sh status`
3. **Review GitHub Actions logs** for CI/CD issues
4. **Check Google Cloud Console** for resource status

## 🚦 Best Practices

### Before Testing
- Run `./scripts/verify-prerequisites.sh`
- Ensure no other sandbox is running
- Review changes you're testing
- Plan your test scenarios

### During Testing
- Test systematically using the checklist
- Document any issues found
- Monitor resource usage
- Keep testing focused and time-bounded

### After Testing
- Verify cleanup completed
- Document test results
- Update configurations based on findings
- Clean up any temporary files

## 🔄 Integration with Main Workflow

The sandbox environment integrates seamlessly with your main CI/CD pipeline:

1. **Development**: Test changes in sandbox first
2. **Pull Requests**: Automatic sandbox for review
3. **Validation**: Verify before promoting to dev
4. **Documentation**: Update based on sandbox testing

This provides a complete testing workflow that ensures your infrastructure changes are safe and effective before reaching production environments.
