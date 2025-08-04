#!/bin/bash

# Google Cloud Secret Manager Setup Script
# This script creates all required secrets in Secret Manager for the CI/CD pipeline

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}🔐 Setting up Google Secret Manager for CI/CD Pipeline${NC}"
echo "=============================================================="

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

# Enable Secret Manager API
echo -e "${YELLOW}🔧 Enabling Secret Manager API...${NC}"
gcloud services enable secretmanager.googleapis.com

# Function to create secret
create_secret() {
    local secret_name=$1
    local secret_value=$2
    local description=$3
    
    echo -e "${YELLOW}📝 Creating secret: ${secret_name}${NC}"
    
    # Check if secret already exists
    if gcloud secrets describe "$secret_name" --project="$PROJECT_ID" &>/dev/null; then
        echo -e "${YELLOW}⚠️  Secret '$secret_name' already exists. Adding new version...${NC}"
        echo -n "$secret_value" | gcloud secrets versions add "$secret_name" --data-file=-
    else
        echo -n "$secret_value" | gcloud secrets create "$secret_name" \
            --data-file=- \
            --labels=managed-by=terraform,environment=multi \
            --project="$PROJECT_ID"
    fi
    
    echo -e "${GREEN}✅ Secret '$secret_name' created/updated${NC}"
}

# Prompt user for values
echo ""
echo -e "${YELLOW}📋 Please provide the following values:${NC}"

read -p "🌍 Domain name (e.g., example.com): " DOMAIN_NAME
read -p "📧 Notification email: " NOTIFICATION_EMAIL
read -p "🏗️  Dev project ID (or press Enter to use current: $PROJECT_ID): " DEV_PROJECT_ID
read -p "🎭 Staging project ID (or press Enter to use current: $PROJECT_ID): " STAGE_PROJECT_ID
read -p "🚀 Production project ID (or press Enter to use current: $PROJECT_ID): " PROD_PROJECT_ID

# Set defaults if empty
DEV_PROJECT_ID=${DEV_PROJECT_ID:-$PROJECT_ID}
STAGE_PROJECT_ID=${STAGE_PROJECT_ID:-$PROJECT_ID}
PROD_PROJECT_ID=${PROD_PROJECT_ID:-$PROJECT_ID}

echo ""
echo -e "${YELLOW}🔐 Creating secrets in Secret Manager...${NC}"

# Create secrets
create_secret "domain-name" "$DOMAIN_NAME" "Domain name for the application"
create_secret "notification-email" "$NOTIFICATION_EMAIL" "Email for notifications"
create_secret "project-id-dev" "$DEV_PROJECT_ID" "Google Cloud Project ID for dev environment"
create_secret "project-id-stage" "$STAGE_PROJECT_ID" "Google Cloud Project ID for staging environment"
create_secret "project-id-prod" "$PROD_PROJECT_ID" "Google Cloud Project ID for production environment"

# Create database passwords
echo -e "${YELLOW}🔐 Generating secure database passwords...${NC}"
DB_PASSWORD_DEV=$(openssl rand -base64 32)
DB_PASSWORD_STAGE=$(openssl rand -base64 32)
DB_PASSWORD_PROD=$(openssl rand -base64 32)

create_secret "db-password-dev" "$DB_PASSWORD_DEV" "Database password for dev environment"
create_secret "db-password-stage" "$DB_PASSWORD_STAGE" "Database password for staging environment"
create_secret "db-password-prod" "$DB_PASSWORD_PROD" "Database password for production environment"

# Create API keys and other sensitive values
echo -e "${YELLOW}🔑 Generating API keys...${NC}"
API_KEY_DEV=$(openssl rand -hex 32)
API_KEY_STAGE=$(openssl rand -hex 32)
API_KEY_PROD=$(openssl rand -hex 32)

create_secret "api-key-dev" "$API_KEY_DEV" "API key for dev environment"
create_secret "api-key-stage" "$API_KEY_STAGE" "API key for staging environment"
create_secret "api-key-prod" "$API_KEY_PROD" "API key for production environment"

# JWT secrets
JWT_SECRET_DEV=$(openssl rand -base64 64)
JWT_SECRET_STAGE=$(openssl rand -base64 64)
JWT_SECRET_PROD=$(openssl rand -base64 64)

create_secret "jwt-secret-dev" "$JWT_SECRET_DEV" "JWT secret for dev environment"
create_secret "jwt-secret-stage" "$JWT_SECRET_STAGE" "JWT secret for staging environment"
create_secret "jwt-secret-prod" "$JWT_SECRET_PROD" "JWT secret for production environment"

echo ""
echo -e "${GREEN}🎉 All secrets have been created successfully!${NC}"
echo ""
echo -e "${YELLOW}📋 Summary of created secrets:${NC}"
echo "• domain-name"
echo "• notification-email"
echo "• project-id-dev"
echo "• project-id-stage"
echo "• project-id-prod"
echo "• db-password-dev"
echo "• db-password-stage"
echo "• db-password-prod"
echo "• api-key-dev"
echo "• api-key-stage"
echo "• api-key-prod"
echo "• jwt-secret-dev"
echo "• jwt-secret-stage"
echo "• jwt-secret-prod"

echo ""
echo -e "${YELLOW}🔧 Next steps:${NC}"
echo "1. Set up Workload Identity Federation for GitHub Actions"
echo "2. Configure GitHub repository secrets (WIF_PROVIDER, WIF_SERVICE_ACCOUNT)"
echo "3. Grant the GitHub service account access to these secrets"
echo ""
echo -e "${GREEN}📚 For detailed setup instructions, see docs/prerequisites.md${NC}"
