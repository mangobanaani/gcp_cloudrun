#!/bin/bash

# Workload Identity Federation Setup Script for GitHub Actions
# This script sets up WIF to allow GitHub Actions to authenticate to Google Cloud

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}🔗 Setting up Workload Identity Federation for GitHub Actions${NC}"
echo "=================================================================="

# Check if gcloud is installed and authenticated
if ! command -v gcloud &> /dev/null; then
    echo -e "${RED}❌ gcloud CLI is not installed. Please install it first.${NC}"
    exit 1
fi

# Check if user is authenticated
if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | grep -q .; then
    echo -e "${RED}❌ No active gcloud authentication found. Please run 'gcloud auth login'${NC}"
    exit 1
fi

# Get current project
PROJECT_ID=$(gcloud config get-value project)
if [ -z "$PROJECT_ID" ]; then
    echo -e "${RED}❌ No default project set. Please run 'gcloud config set project YOUR_PROJECT_ID'${NC}"
    exit 1
fi

echo -e "${YELLOW}📋 Current project: ${PROJECT_ID}${NC}"

# Prompt for GitHub repository
echo ""
read -p "📦 GitHub repository (format: username/repo-name): " GITHUB_REPO
if [ -z "$GITHUB_REPO" ]; then
    echo -e "${RED}❌ GitHub repository is required${NC}"
    exit 1
fi

# Set variables
POOL_ID="github-pool"
PROVIDER_ID="github-provider"
SA_NAME="github-actions"

echo -e "${YELLOW}🔧 Configuration:${NC}"
echo "  Project ID: $PROJECT_ID"
echo "  GitHub Repo: $GITHUB_REPO"
echo "  Pool ID: $POOL_ID"
echo "  Provider ID: $PROVIDER_ID"
echo "  Service Account: $SA_NAME"

read -p "Continue? (y/N): " confirm
if [[ $confirm != [yY] ]]; then
    echo "Aborted."
    exit 0
fi

# Enable required APIs
echo -e "${YELLOW}🔧 Enabling required APIs...${NC}"
gcloud services enable iamcredentials.googleapis.com
gcloud services enable sts.googleapis.com
gcloud services enable secretmanager.googleapis.com

# Create workload identity pool
echo -e "${YELLOW}🏊 Creating Workload Identity Pool...${NC}"
if gcloud iam workload-identity-pools describe $POOL_ID --location="global" --project=$PROJECT_ID &>/dev/null; then
    echo -e "${YELLOW}⚠️  Pool '$POOL_ID' already exists, skipping creation${NC}"
else
    gcloud iam workload-identity-pools create $POOL_ID \
        --project=$PROJECT_ID \
        --location="global" \
        --display-name="GitHub Actions Pool" \
        --description="Workload Identity Pool for GitHub Actions"
    echo -e "${GREEN}✅ Workload Identity Pool created${NC}"
fi

# Get the full pool name
WORKLOAD_IDENTITY_POOL_ID=$(gcloud iam workload-identity-pools describe $POOL_ID \
    --project=$PROJECT_ID \
    --location="global" \
    --format="value(name)")

echo -e "${BLUE}📋 Pool ID: $WORKLOAD_IDENTITY_POOL_ID${NC}"

# Create workload identity provider
echo -e "${YELLOW}🔗 Creating Workload Identity Provider...${NC}"
if gcloud iam workload-identity-pools providers describe $PROVIDER_ID --workload-identity-pool=$POOL_ID --location="global" --project=$PROJECT_ID &>/dev/null; then
    echo -e "${YELLOW}⚠️  Provider '$PROVIDER_ID' already exists, skipping creation${NC}"
else
    gcloud iam workload-identity-pools providers create-oidc $PROVIDER_ID \
        --project=$PROJECT_ID \
        --location="global" \
        --workload-identity-pool=$POOL_ID \
        --display-name="GitHub Actions Provider" \
        --description="OIDC provider for GitHub Actions" \
        --attribute-mapping="google.subject=assertion.sub,attribute.actor=assertion.actor,attribute.repository=assertion.repository,attribute.repository_owner=assertion.repository_owner" \
        --attribute-condition="assertion.repository_owner == '$(echo $GITHUB_REPO | cut -d'/' -f1)'" \
        --issuer-uri="https://token.actions.githubusercontent.com"
    echo -e "${GREEN}✅ Workload Identity Provider created${NC}"
fi

# Create service account
echo -e "${YELLOW}👤 Creating Service Account...${NC}"
SA_EMAIL="$SA_NAME@$PROJECT_ID.iam.gserviceaccount.com"

if gcloud iam service-accounts describe $SA_EMAIL --project=$PROJECT_ID &>/dev/null; then
    echo -e "${YELLOW}⚠️  Service account '$SA_EMAIL' already exists, skipping creation${NC}"
else
    gcloud iam service-accounts create $SA_NAME \
        --project=$PROJECT_ID \
        --description="Service account for GitHub Actions CI/CD" \
        --display-name="GitHub Actions"
    echo -e "${GREEN}✅ Service account created${NC}"
fi

# Grant IAM permissions to service account
echo -e "${YELLOW}🔐 Granting IAM permissions...${NC}"

ROLES=(
    "roles/editor"
    "roles/secretmanager.secretAccessor"
    "roles/storage.admin"
    "roles/cloudsql.admin"
    "roles/run.admin"
    "roles/compute.admin"
    "roles/dns.admin"
    "roles/artifactregistry.admin"
    "roles/cloudscheduler.admin"
    "roles/pubsub.admin"
    "roles/cloudfunctions.admin"
    "roles/monitoring.admin"
    "roles/logging.admin"
    "roles/iam.serviceAccountUser"
)

for role in "${ROLES[@]}"; do
    echo -e "${YELLOW}  Adding role: $role${NC}"
    gcloud projects add-iam-policy-binding $PROJECT_ID \
        --member="serviceAccount:$SA_EMAIL" \
        --role="$role" \
        --quiet
done

echo -e "${GREEN}✅ IAM permissions granted${NC}"

# Allow GitHub repository to impersonate the service account
echo -e "${YELLOW}🔗 Configuring GitHub repository access...${NC}"
gcloud iam service-accounts add-iam-policy-binding $SA_EMAIL \
    --project=$PROJECT_ID \
    --role="roles/iam.workloadIdentityUser" \
    --member="principalSet://iam.googleapis.com/$WORKLOAD_IDENTITY_POOL_ID/attribute.repository/$GITHUB_REPO"

echo -e "${GREEN}✅ GitHub repository access configured${NC}"

# Generate GitHub secrets
echo ""
echo -e "${GREEN}🎉 Workload Identity Federation setup complete!${NC}"
echo ""
echo -e "${YELLOW}📋 GitHub Repository Secrets to configure:${NC}"
echo ""
echo -e "${BLUE}WIF_PROVIDER:${NC}"
echo "projects/$PROJECT_ID/locations/global/workloadIdentityPools/$POOL_ID/providers/$PROVIDER_ID"
echo ""
echo -e "${BLUE}WIF_SERVICE_ACCOUNT:${NC}"
echo "$SA_EMAIL"
echo ""

# Test the setup
echo -e "${YELLOW}🧪 Testing the setup...${NC}"
echo "Testing if the service account can access Secret Manager..."

if gcloud secrets list --project=$PROJECT_ID --impersonate-service-account=$SA_EMAIL &>/dev/null; then
    echo -e "${GREEN}✅ Service account can access Secret Manager${NC}"
else
    echo -e "${YELLOW}⚠️  Service account access test failed (this might be expected if no secrets exist yet)${NC}"
fi

echo ""
echo -e "${GREEN}🚀 Next steps:${NC}"
echo "1. Add the above secrets to your GitHub repository settings"
echo "2. Set up GitHub environments (dev, stage, prod) with protection rules"
echo "3. Run the secrets setup script: ./scripts/setup-secrets.sh"
echo "4. Push your code to trigger the CI/CD pipeline"
echo ""
echo -e "${BLUE}📚 For detailed instructions, see docs/prerequisites.md${NC}"
