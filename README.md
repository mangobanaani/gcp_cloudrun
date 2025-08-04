# Google Cloud Infrastructure with Terraform

A production-ready Google Cloud Platform infrastructure implementation using Terraform modules for containerized applications, serverless functions, and supporting services across multiple environments.

## Architecture Overview

This infrastructure provides a complete cloud-native platform with the following components:

- **Compute**: Cloud Run services, Cloud Run jobs, Cloud Functions
- **Data**: Cloud SQL PostgreSQL, Cloud Storage buckets
- **Networking**: VPC with private subnets, Cloud Load Balancer, Cloud DNS
- **Security**: Cloud Armor, IAM with Workload Identity Federation, Secret Manager
- **Observability**: Cloud Monitoring, Cloud Logging, Error Reporting, Cloud Trace
- **CI/CD**: GitHub Actions with automated deployment pipelines

```mermaid
graph TB
    subgraph "External"
        USER[Users]
        GITHUB[GitHub Repository]
    end

    subgraph "Google Cloud Platform"
        subgraph "Network Layer"
            LB[Cloud Load Balancer]
            CDN[Cloud CDN]
            ARMOR[Cloud Armor]
            DNS[Cloud DNS]
        end

        subgraph "Compute Layer"
            CR[Cloud Run Services]
            CRJ[Cloud Run Jobs]
            CF[Cloud Functions]
        end

        subgraph "Data Layer"
            SQL[Cloud SQL PostgreSQL]
            STORAGE[Cloud Storage]
            PUBSUB[Pub/Sub]
        end

        subgraph "Security Layer"
            IAM[IAM & Service Accounts]
            SECRET[Secret Manager]
            WIF[Workload Identity Federation]
        end

        subgraph "Observability"
            MON[Cloud Monitoring]
            LOG[Cloud Logging]
            TRACE[Cloud Trace]
        end
    end

    USER --> LB
    LB --> ARMOR
    ARMOR --> CDN
    CDN --> CR
    CR --> SQL
    CR --> STORAGE
    CR --> PUBSUB
    CF --> PUBSUB
    CRJ --> SQL
    GITHUB --> WIF
    WIF --> IAM
    IAM --> SECRET
```

## Environment Structure

The infrastructure supports multiple environments with clear separation of concerns:

```mermaid
graph LR
    subgraph "Environments"
        COMMON[Common Resources]
        DEV[Development]
        STAGE[Staging]
        PROD[Production]
        SANDBOX[Sandbox Testing]
    end

    subgraph "Shared Resources"
        AR[Artifact Registry]
        DNS_ZONE[DNS Zone]
        WIF_POOL[Workload Identity Pool]
        SECRET_COMMON[Global Secrets]
    end

    COMMON --> AR
    COMMON --> DNS_ZONE
    COMMON --> WIF_POOL
    COMMON --> SECRET_COMMON

    DEV --> COMMON
    STAGE --> COMMON
    PROD --> COMMON
    SANDBOX --> COMMON
```

## Module Architecture

```mermaid
graph TB
    subgraph "Terraform Modules"
        subgraph "Network Module"
            VPC[VPC Network]
            SUBNET[Private Subnets]
            NAT[Cloud NAT]
            FIREWALL[Firewall Rules]
            SSL[SSL Certificates]
        end

        subgraph "Compute Modules"
            CLOUDRUN[Cloud Run Module]
            JOB[Cloud Run Job Module]
            FUNCTION[Cloud Function Module]
        end

        subgraph "Data Modules"
            DB[Database Module]
            STORE[Storage Module]
            PUBSUB_MOD[PubSub Module]
        end

        subgraph "Security Module"
            ARMOR_MOD[Cloud Armor]
            IAM_MOD[IAM Policies]
            BINARY_AUTH[Binary Authorization]
        end

        subgraph "Monitoring Module"
            ALERTS[Alert Policies]
            DASHBOARDS[Dashboards]
            SLO[SLO Monitoring]
            UPTIME[Uptime Checks]
        end
    end

    CLOUDRUN --> VPC
    JOB --> VPC
    FUNCTION --> VPC
    CLOUDRUN --> DB
    JOB --> DB
    CLOUDRUN --> STORE
    FUNCTION --> PUBSUB_MOD
```

## CI/CD Pipeline

```mermaid
graph LR
    subgraph "GitHub Actions Workflow"
        TRIGGER[Push/PR Trigger]
        LINT[Terraform Lint]
        PLAN[Terraform Plan]
        SECURITY[Security Scan]
        APPROVAL[Manual Approval]
        APPLY[Terraform Apply]
        TEST[Integration Tests]
        NOTIFY[Notifications]
    end

    subgraph "Environments"
        DEV_ENV[Development]
        STAGE_ENV[Staging]
        PROD_ENV[Production]
    end

    TRIGGER --> LINT
    LINT --> PLAN
    PLAN --> SECURITY
    SECURITY --> APPROVAL
    APPROVAL --> APPLY
    APPLY --> TEST
    TEST --> NOTIFY

    APPLY --> DEV_ENV
    DEV_ENV --> STAGE_ENV
    STAGE_ENV --> PROD_ENV
```

## Security Architecture

```mermaid
graph TB
    subgraph "Security Layers"
        subgraph "External Security"
            WAF[Cloud Armor WAF]
            DDOS[DDoS Protection]
            SSL_TERM[SSL Termination]
        end

        subgraph "Network Security"
            VPC_SEC[VPC Security]
            PRIVATE_SUBNET[Private Subnets]
            IAP[Identity-Aware Proxy]
        end

        subgraph "Application Security"
            SA[Service Accounts]
            RBAC[RBAC Policies]
            SECRET_MGR[Secret Manager]
        end

        subgraph "Container Security"
            BIN_AUTH[Binary Authorization]
            VULN_SCAN[Vulnerability Scanning]
            ATTESTATION[Attestation Policies]
        end
    end

    WAF --> VPC_SEC
    VPC_SEC --> SA
    SA --> BIN_AUTH
```

## Prerequisites

### Required Tools

- Terraform >= 1.5.0
- Google Cloud CLI >= 450.0.0
- Docker >= 20.10.0
- Git >= 2.30.0

### Google Cloud Setup

1. **Create Google Cloud Projects**
   ```bash
   # Example project structure
   gcloud projects create PROJECT-common
   gcloud projects create PROJECT-dev
   gcloud projects create PROJECT-stage
   gcloud projects create PROJECT-prod
   ```

2. **Enable Required APIs**
   ```bash
   # Run for each project
   gcloud services enable cloudresourcemanager.googleapis.com
   gcloud services enable iam.googleapis.com
   gcloud services enable run.googleapis.com
   gcloud services enable sqladmin.googleapis.com
   gcloud services enable storage.googleapis.com
   gcloud services enable monitoring.googleapis.com
   gcloud services enable logging.googleapis.com
   gcloud services enable secretmanager.googleapis.com
   gcloud services enable artifactregistry.googleapis.com
   gcloud services enable dns.googleapis.com
   gcloud services enable compute.googleapis.com
   gcloud services enable cloudfunctions.googleapis.com
   gcloud services enable pubsub.googleapis.com
   gcloud services enable cloudscheduler.googleapis.com
   ```

3. **Configure Authentication**
   ```bash
   gcloud auth application-default login
   gcloud config set project PROJECT-common
   ```

### Automated Setup

Use the provided scripts for automated configuration:

```bash
# Set up Workload Identity Federation
./scripts/setup-wif.sh

# Configure Secret Manager
./scripts/setup-secrets.sh

# Verify prerequisites
./scripts/verify-prerequisites.sh
```

## Deployment Guide

### 1. Common Resources

Deploy shared resources first:

```bash
cd environments/common
terraform init
terraform plan -var-file="terraform.tfvars"
terraform apply -var-file="terraform.tfvars"
```

### 2. Environment Deployment

Deploy environments in order:

```bash
# Development
cd ../dev
terraform init
terraform plan -var-file="terraform.tfvars"
terraform apply -var-file="terraform.tfvars"

# Staging
cd ../stage
terraform init
terraform plan -var-file="terraform.tfvars"
terraform apply -var-file="terraform.tfvars"

# Production
cd ../prod
terraform init
terraform plan -var-file="terraform.tfvars"
terraform apply -var-file="terraform.tfvars"
```

### 3. Sandbox Testing

Test changes safely in the sandbox environment:

```bash
cd ../sandbox
terraform init
terraform plan -var-file="terraform.tfvars"
terraform apply -var-file="terraform.tfvars"

# Test your changes

# Clean up
terraform destroy -var-file="terraform.tfvars"
```

## Configuration

### Terraform Variables

Create `terraform.tfvars` in each environment:

```hcl
# Project Configuration
project_id = "your-project-id"
region     = "us-central1"
environment = "dev"

# Domain Configuration
domain_name      = "example.com"
subdomain_prefix = ""

# Networking
allowed_source_ranges = ["0.0.0.0/0"]

# Cloud Run Configuration
cloud_run_cpu        = "1000m"
cloud_run_memory     = "1Gi"
cloud_run_min_scale  = 0
cloud_run_max_scale  = 10

# Database Configuration
db_instance_tier    = "db-f1-micro"
db_disk_size       = 10
db_backup_enabled  = true

# Monitoring
notification_email = "alerts@example.com"
```

### Environment-Specific Settings

- **Development**: Lower resource limits, public access
- **Staging**: Production-like settings, restricted access
- **Production**: High availability, maximum security
- **Sandbox**: Minimal resources, auto-cleanup

## Module Documentation

### Cloud Run Module

Deploys multiple Cloud Run services with:
- Auto-scaling configuration
- VPC connectivity
- Secret management integration
- Health checks and monitoring

### Database Module

Manages Cloud SQL PostgreSQL with:
- High availability configuration
- Automated backups
- Read replicas for production
- Connection pooling

### Networking Module

Provides secure networking with:
- VPC with private subnets
- Cloud Load Balancer with SSL termination
- Cloud CDN for global performance
- DNS configuration

### Security Module

Implements security controls:
- Cloud Armor with WAF rules
- IAM policies and service accounts
- Binary Authorization for containers
- Secret Manager integration

### Monitoring Module

Comprehensive observability:
- SLI/SLO monitoring
- Alert policies and notifications
- Custom dashboards
- Uptime checks

## Troubleshooting

### Common Issues

1. **API Not Enabled**
   ```bash
   gcloud services enable REQUIRED_API
   ```

2. **Insufficient Permissions**
   ```bash
   gcloud projects add-iam-policy-binding PROJECT_ID \
     --member="user:EMAIL" \
     --role="roles/editor"
   ```

3. **Terraform State Issues**
   ```bash
   terraform refresh
   terraform import RESOURCE_TYPE.NAME RESOURCE_ID
   ```

### Validation Commands

```bash
# Validate Terraform configuration
terraform validate

# Check formatting
terraform fmt -check -recursive

# Plan without applying
terraform plan -var-file="terraform.tfvars"
```

## Monitoring and Alerting

The infrastructure includes comprehensive monitoring:

- **SLO-based alerting** for service availability
- **Resource utilization** monitoring
- **Error rate and latency** tracking
- **Cost monitoring** and budget alerts
- **Security event** monitoring

### Key Metrics

- Service availability (99.9% SLO)
- Response time (p95 < 500ms)
- Error rate (< 1%)
- Resource utilization (< 80%)

## Cost Optimization

- **Right-sizing**: Automatic scaling based on demand
- **Resource scheduling**: Scale down non-production environments
- **Committed use discounts**: For predictable workloads
- **Spot instances**: For batch processing jobs
- **Storage lifecycle**: Automatic data archival

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make changes following Terraform best practices
4. Test in sandbox environment
5. Submit pull request with documentation updates

### Code Standards

- Use consistent naming conventions
- Include variable descriptions
- Add output descriptions
- Follow module structure guidelines
- Update documentation for changes

## License

This project is licensed under the GNU General Public License v3.0 - see the [LICENSE](LICENSE) file for details.

## Support

For technical support:
- Review the troubleshooting guide
- Check Google Cloud Console for resource status
- Monitor deployment logs in GitHub Actions
- Validate Terraform plans before applying changes
