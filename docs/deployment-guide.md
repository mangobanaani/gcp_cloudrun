# Deployment Guide

## Overview

This guide covers deploying the Google Cloud Run infrastructure and applications using Terraform and GitHub Actions.

## Prerequisites

1. **Google Cloud Projects**: Create separate projects for each environment
   - `your-dev-project-id` (Development)
   - `your-stage-project-id` (Staging)  
   - `your-prod-project-id` (Production)

2. **Google Cloud APIs**: Enable required APIs in each project
   ```bash
   gcloud services enable \
     run.googleapis.com \
     cloudbuild.googleapis.com \
     artifactregistry.googleapis.com \
     sqladmin.googleapis.com \
     storage.googleapis.com \
     pubsub.googleapis.com \
     cloudfunctions.googleapis.com \
     cloudscheduler.googleapis.com \
     monitoring.googleapis.com \
     logging.googleapis.com \
     dns.googleapis.com \
     compute.googleapis.com \
     container.googleapis.com \
     secretmanager.googleapis.com \
     iamcredentials.googleapis.com \
     sts.googleapis.com
   ```

3. **Terraform State Backend**: Create Cloud Storage bucket for Terraform state
   ```bash
   gsutil mb gs://your-terraform-state-bucket
   gsutil versioning set on gs://your-terraform-state-bucket
   ```

4. **GitHub Repository Secrets**: Configure the following secrets in your GitHub repository
   - `WIF_PROVIDER`: Workload Identity Provider name
   - `WIF_SERVICE_ACCOUNT`: Service account email for CI/CD
   - `PROJECT_ID_DEV`: Development project ID
   - `PROJECT_ID_STAGE`: Staging project ID
   - `PROJECT_ID_PROD`: Production project ID
   - `NOTIFICATION_EMAIL`: Email for alerts
   - `BILLING_ACCOUNT_ID`: Google Cloud billing account ID

## Quick Start

### 1. Clone Repository
```bash
git clone <repository-url>
cd cloudrun
```

### 2. Configure Common Resources
```bash
cd environments/common
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your project details

terraform init
terraform plan
terraform apply
```

### 3. Deploy Development Environment
```bash
cd ../dev
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your development project details

terraform init
terraform plan
terraform apply
```

### 4. Build and Deploy Applications
```bash
# Push code to develop branch to trigger dev deployment
git checkout develop
git push origin develop

# Push to main branch to trigger stage and prod deployment
git checkout main
git push origin main
```

## Environment Configuration

### Development Environment
- **Purpose**: Development and testing
- **Scaling**: Scale to zero, max 10 instances
- **Database**: Small instance, no HA
- **Security**: Relaxed for development

### Staging Environment  
- **Purpose**: Pre-production testing
- **Scaling**: Min 1 instance, max 20 instances
- **Database**: Medium instance, no HA
- **Security**: Production-like restrictions

### Production Environment
- **Purpose**: Live production workloads
- **Scaling**: Min 3 instances, max 100 instances
- **Database**: Large instance with HA
- **Security**: Strict security policies

## CI/CD Pipeline

The CI/CD pipeline uses GitHub Actions with Workload Identity Federation for secure, keyless authentication.

### Infrastructure Pipeline (`deploy-infrastructure.yml`)
1. **Terraform Format Check**: Validates code formatting
2. **Terraform Plan**: Creates execution plan
3. **Security Scan**: Runs Checkov and TFSec
4. **Environment Deployment**: 
   - Dev: Triggered by `develop` branch
   - Stage: Triggered by `main` branch after dev
   - Prod: Triggered by `main` branch after stage

### Application Pipeline (`deploy-apps.yml`)
1. **Change Detection**: Identifies which apps changed
2. **Build & Push**: Builds Docker images and pushes to Artifact Registry
3. **Vulnerability Scan**: Scans container images
4. **Deploy**: Deploys to environments sequentially
5. **Integration Tests**: Runs tests against staging
6. **Production Rollout**: Gradual rollout with canary deployment

## Security Features

### Cloud Armor
- **DDoS Protection**: Layer 7 DDoS defense
- **WAF Rules**: Protection against OWASP Top 10
- **Rate Limiting**: Request rate limiting
- **Geographic Restrictions**: Country-based blocking (production)

### IAM & Access Control
- **Workload Identity Federation**: Keyless CI/CD authentication
- **Service Accounts**: Principle of least privilege
- **Binary Authorization**: Container image attestation
- **VPC Security**: Private networking with authorized networks

### Data Protection
- **Encryption**: Customer-managed keys for storage
- **Secrets Management**: Google Secret Manager
- **Audit Logging**: Comprehensive audit trails
- **Backup & Recovery**: Automated backups with retention

## Monitoring & Alerting

### Metrics & Dashboards
- **Cloud Run Metrics**: Request count, latency, CPU, memory
- **Database Metrics**: CPU, memory, connections
- **Infrastructure Metrics**: Load balancer, network

### SLOs & Alerting
- **Availability SLO**: 99% uptime target
- **Latency SLO**: 95% of requests under 500ms
- **Error Budget**: Automated burn rate alerting

### Notification Channels
- **Email**: Primary notification method
- **Slack**: Optional integration
- **PagerDuty**: Production incidents (configure separately)

## Cost Optimization

### Resource Management
- **Auto-scaling**: Scale based on demand
- **Resource Right-sizing**: Monitor and adjust resources
- **Committed Use Discounts**: For predictable workloads
- **Storage Lifecycle**: Automated storage class transitions

### Budget Controls
- **Budget Alerts**: Configurable spending thresholds
- **Resource Quotas**: Prevent runaway costs
- **Cost Attribution**: Detailed labeling for cost tracking

## Troubleshooting

### Common Issues

#### Terraform State Lock
```bash
# Force unlock if needed (use carefully)
terraform force-unlock <LOCK_ID>
```

#### Service Account Permissions
```bash
# Check service account permissions
gcloud projects get-iam-policy <PROJECT_ID> \
  --flatten="bindings[].members" \
  --filter="bindings.members:<SERVICE_ACCOUNT_EMAIL>"
```

#### Cloud Run Service Errors
```bash
# Check service logs
gcloud logging read "resource.type=cloud_run_revision" \
  --project=<PROJECT_ID> \
  --limit=50
```

#### Database Connection Issues
```bash
# Test database connectivity
gcloud sql connect <INSTANCE_NAME> --user=<USERNAME>
```

### Log Analysis
```bash
# View deployment logs
gcloud logging read "resource.type=build" \
  --project=<PROJECT_ID> \
  --limit=20

# Monitor real-time logs
gcloud logging tail "resource.type=cloud_run_revision" \
  --project=<PROJECT_ID>
```

### Performance Monitoring
- Check Cloud Monitoring dashboards
- Review SLO burn rates
- Analyze error patterns in logs
- Monitor resource utilization

## Maintenance

### Regular Tasks
1. **Weekly**: Review monitoring alerts and metrics
2. **Monthly**: Update dependencies and security patches
3. **Quarterly**: Review and optimize costs
4. **Annually**: Security and compliance review

### Updates & Patches
- Infrastructure updates via Terraform
- Application updates via CI/CD pipeline
- Security patches automated via container base image updates

## Support

### Documentation
- [Google Cloud Run Documentation](https://cloud.google.com/run/docs)
- [Terraform Google Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
- [GitHub Actions Documentation](https://docs.github.com/en/actions)

### Getting Help
1. Check this documentation
2. Review error logs and monitoring
3. Consult Google Cloud support (if applicable)
4. Escalate to platform team
