# Prerequisites for CI/CD Pipeline

This document outlines all the prerequisites needed to set up the modern CI/CD pipeline with Google Secret Manager integration.

## 🔐 Google Secret Manager Setup

### Required Secrets

The following secrets must be created in Google Secret Manager before running the CI/CD pipeline:

| Secret Name | Description | Example |
|-------------|-------------|---------|
| `domain-name` | Your domain name | `example.com` |
| `notification-email` | Email for alerts | `admin@example.com` |
| `project-id-dev` | Dev environment project ID | `myproject-dev` |
| `project-id-stage` | Staging environment project ID | `myproject-stage` |
| `project-id-prod` | Production environment project ID | `myproject-prod` |
| `db-password-dev` | Database password for dev | Auto-generated |
| `db-password-stage` | Database password for staging | Auto-generated |
| `db-password-prod` | Database password for production | Auto-generated |
| `api-key-dev` | API key for dev environment | Auto-generated |
| `api-key-stage` | API key for staging environment | Auto-generated |
| `api-key-prod` | API key for production environment | Auto-generated |
| `jwt-secret-dev` | JWT signing secret for dev | Auto-generated |
| `jwt-secret-stage` | JWT signing secret for staging | Auto-generated |
| `jwt-secret-prod` | JWT signing secret for production | Auto-generated |

### Automated Setup

Run the setup script to create all required secrets:

```bash
./scripts/setup-secrets.sh
```

### Manual Setup

If you prefer to create secrets manually:

```bash
# Enable Secret Manager API
gcloud services enable secretmanager.googleapis.com

# Create secrets
echo -n "example.com" | gcloud secrets create domain-name --data-file=-
echo -n "admin@example.com" | gcloud secrets create notification-email --data-file=-
echo -n "myproject-dev" | gcloud secrets create project-id-dev --data-file=-
echo -n "myproject-stage" | gcloud secrets create project-id-stage --data-file=-
echo -n "myproject-prod" | gcloud secrets create project-id-prod --data-file=-

# Generate and create secure passwords/keys
openssl rand -base64 32 | gcloud secrets create db-password-dev --data-file=-
openssl rand -base64 32 | gcloud secrets create db-password-stage --data-file=-
openssl rand -base64 32 | gcloud secrets create db-password-prod --data-file=-
openssl rand -hex 32 | gcloud secrets create api-key-dev --data-file=-
openssl rand -hex 32 | gcloud secrets create api-key-stage --data-file=-
openssl rand -hex 32 | gcloud secrets create api-key-prod --data-file=-
openssl rand -base64 64 | gcloud secrets create jwt-secret-dev --data-file=-
openssl rand -base64 64 | gcloud secrets create jwt-secret-stage --data-file=-
openssl rand -base64 64 | gcloud secrets create jwt-secret-prod --data-file=-
```

## 🔗 Workload Identity Federation Setup

### 1. Create Workload Identity Pool

```bash
# Set variables
PROJECT_ID="your-project-id"
POOL_ID="github-pool"
PROVIDER_ID="github-provider"
REPO="your-username/your-repo-name"

# Create workload identity pool
gcloud iam workload-identity-pools create $POOL_ID \
  --project=$PROJECT_ID \
  --location="global" \
  --display-name="GitHub Actions Pool"

# Get the full pool name
WORKLOAD_IDENTITY_POOL_ID=$(gcloud iam workload-identity-pools describe $POOL_ID \
  --project=$PROJECT_ID \
  --location="global" \
  --format="value(name)")
```

### 2. Create Workload Identity Provider

```bash
# Create the provider
gcloud iam workload-identity-pools providers create-oidc $PROVIDER_ID \
  --project=$PROJECT_ID \
  --location="global" \
  --workload-identity-pool=$POOL_ID \
  --display-name="GitHub Actions Provider" \
  --attribute-mapping="google.subject=assertion.sub,attribute.actor=assertion.actor,attribute.repository=assertion.repository" \
  --issuer-uri="https://token.actions.githubusercontent.com"
```

### 3. Create Service Account

```bash
# Create service account for GitHub Actions
gcloud iam service-accounts create github-actions \
  --project=$PROJECT_ID \
  --description="Service account for GitHub Actions" \
  --display-name="GitHub Actions"

# Get service account email
SA_EMAIL=$(gcloud iam service-accounts list \
  --project=$PROJECT_ID \
  --filter="displayName:GitHub Actions" \
  --format="value(email)")
```

### 4. Grant IAM Permissions

```bash
# Grant necessary roles to the service account
gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/editor"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/secretmanager.secretAccessor"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/storage.admin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/cloudsql.admin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/run.admin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/compute.admin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:$SA_EMAIL" \
  --role="roles/dns.admin"
```

### 5. Allow GitHub to Impersonate Service Account

```bash
# Allow the GitHub repository to impersonate the service account
gcloud iam service-accounts add-iam-policy-binding $SA_EMAIL \
  --project=$PROJECT_ID \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/$WORKLOAD_IDENTITY_POOL_ID/attribute.repository/$REPO"
```

## 📋 GitHub Repository Setup

### Required Secrets

Configure these secrets in your GitHub repository settings:

| Secret Name | Value | Description |
|-------------|-------|-------------|
| `WIF_PROVIDER` | `projects/PROJECT_ID/locations/global/workloadIdentityPools/POOL_ID/providers/PROVIDER_ID` | Workload Identity Provider |
| `WIF_SERVICE_ACCOUNT` | `github-actions@PROJECT_ID.iam.gserviceaccount.com` | Service account email |

### Environment Protection Rules

Set up GitHub environments with protection rules:

1. **dev**: No protection rules (auto-deploy)
2. **stage**: Require manual approval
3. **prod**: Require manual approval + restrict to main branch

### Branch Protection

Configure branch protection for `main`:
- Require pull request reviews
- Require status checks to pass
- Require branches to be up to date
- Restrict pushes to admins

## 🗂️ Terraform Backend Setup

### 1. Create Storage Bucket for Terraform State

```bash
# Create bucket for Terraform state
gsutil mb gs://$PROJECT_ID-terraform-state

# Enable versioning
gsutil versioning set on gs://$PROJECT_ID-terraform-state

# Set lifecycle policy to keep 5 versions
cat > lifecycle.json << EOF
{
  "lifecycle": {
    "rule": [
      {
        "action": {"type": "Delete"},
        "condition": {
          "numNewerVersions": 5
        }
      }
    ]
  }
}
EOF

gsutil lifecycle set lifecycle.json gs://$PROJECT_ID-terraform-state
rm lifecycle.json
```

### 2. Update Backend Configuration

Update each environment's `backend.tf`:

```hcl
terraform {
  backend "gcs" {
    bucket = "your-project-id-terraform-state"
    prefix = "environments/dev"  # Change per environment
  }
}
```

## 🔍 Required APIs

Enable the following Google Cloud APIs:

```bash
gcloud services enable \
  cloudbuild.googleapis.com \
  run.googleapis.com \
  sqladmin.googleapis.com \
  secretmanager.googleapis.com \
  artifactregistry.googleapis.com \
  cloudscheduler.googleapis.com \
  pubsub.googleapis.com \
  cloudfunctions.googleapis.com \
  compute.googleapis.com \
  dns.googleapis.com \
  monitoring.googleapis.com \
  logging.googleapis.com \
  storage-api.googleapis.com \
  iam.googleapis.com \
  cloudresourcemanager.googleapis.com \
  servicenetworking.googleapis.com \
  vpcaccess.googleapis.com
```

## ✅ Verification

### Test Secret Access

```bash
# Test secret access
gcloud secrets versions access latest --secret="domain-name"
gcloud secrets versions access latest --secret="project-id-dev"
```

### Test Workload Identity

Create a test GitHub Action to verify the setup:

```yaml
name: Test WIF
on: workflow_dispatch
jobs:
  test:
    runs-on: ubuntu-latest
    permissions:
      id-token: write
      contents: read
    steps:
    - uses: google-github-actions/auth@v2
      with:
        workload_identity_provider: ${{ secrets.WIF_PROVIDER }}
        service_account: ${{ secrets.WIF_SERVICE_ACCOUNT }}
    - run: gcloud auth list
    - run: gcloud secrets versions access latest --secret="domain-name"
```

## 🚀 Deployment

Once all prerequisites are met:

1. Push changes to `develop` branch → deploys to dev
2. Create PR to `main` → shows plan
3. Merge PR → deploys to stage → requires approval for prod

## 📞 Support

If you encounter issues:

1. Check Google Cloud logs: `gcloud logging read`
2. Verify IAM permissions: `gcloud iam service-accounts get-iam-policy`
3. Test secret access manually
4. Review GitHub Actions logs

## 🔄 Maintenance

### Regular Tasks

- Rotate secrets quarterly
- Review IAM permissions
- Update Terraform versions
- Monitor costs and usage
- Review security scan results

### Emergency Procedures

- **Secret Compromise**: Immediately rotate affected secrets
- **Service Account Compromise**: Disable and recreate service account
- **Failed Deployment**: Use `terraform state` commands to recover
