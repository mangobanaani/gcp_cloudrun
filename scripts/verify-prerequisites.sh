#!/bin/bash

# Prerequisites Verification Script
# This script checks if all prerequisites for the CI/CD pipeline are properly configured

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}Verifying CI/CD Pipeline Prerequisites${NC}"
echo "============================================="

# Initialize counters
PASSED=0
FAILED=0
WARNINGS=0

# Function to check status
check_status() {
    local test_name="$1"
    local status="$2"
    local message="$3"
    
    if [ "$status" = "pass" ]; then
        echo -e "${GREEN}OK: $test_name${NC}"
        ((PASSED++))
    elif [ "$status" = "fail" ]; then
        echo -e "${RED}FAIL: $test_name${NC}"
        if [ -n "$message" ]; then
            echo -e "${RED}   $message${NC}"
        fi
        ((FAILED++))
    elif [ "$status" = "warn" ]; then
        echo -e "${YELLOW}WARN: $test_name${NC}"
        if [ -n "$message" ]; then
            echo -e "${YELLOW}   $message${NC}"
        fi
        ((WARNINGS++))
    fi
}

# Check gcloud CLI
echo -e "${BLUE}Checking Google Cloud CLI...${NC}"
if command -v gcloud &> /dev/null; then
    check_status "gcloud CLI installed" "pass"
    
    # Check authentication
    if gcloud auth list --filter=status:ACTIVE --format="value(account)" | grep -q .; then
        check_status "gcloud authenticated" "pass"
        
        # Get project
        PROJECT_ID=$(gcloud config get-value project 2>/dev/null)
        if [ -n "$PROJECT_ID" ]; then
            check_status "Default project set: $PROJECT_ID" "pass"
        else
            check_status "Default project not set" "fail" "Run: gcloud config set project YOUR_PROJECT_ID"
        fi
    else
        check_status "gcloud not authenticated" "fail" "Run: gcloud auth login"
    fi
else
    check_status "gcloud CLI not installed" "fail" "Install from: https://cloud.google.com/sdk/docs/install"
fi

echo ""
echo -e "${BLUE}Checking Secret Manager...${NC}"

# Required secrets
REQUIRED_SECRETS=(
    "domain-name"
    "notification-email"
    "project-id-dev"
    "project-id-stage"
    "project-id-prod"
    "db-password-dev"
    "db-password-stage"
    "db-password-prod"
    "api-key-dev"
    "api-key-stage"
    "api-key-prod"
    "jwt-secret-dev"
    "jwt-secret-stage"
    "jwt-secret-prod"
)

if [ -n "$PROJECT_ID" ]; then
    # Check if Secret Manager API is enabled
    if gcloud services list --enabled --filter="name:secretmanager.googleapis.com" --format="value(name)" | grep -q secretmanager; then
        check_status "Secret Manager API enabled" "pass"
        
        # Check each required secret
        for secret in "${REQUIRED_SECRETS[@]}"; do
            if gcloud secrets describe "$secret" --project="$PROJECT_ID" &>/dev/null; then
                check_status "Secret exists: $secret" "pass"
            else
                check_status "Secret missing: $secret" "fail" "Run: ./scripts/setup-secrets.sh"
            fi
        done
    else
        check_status "Secret Manager API not enabled" "fail" "Run: gcloud services enable secretmanager.googleapis.com"
    fi
fi

echo ""
echo -e "${BLUE}Checking Workload Identity Federation...${NC}"

if [ -n "$PROJECT_ID" ]; then
    # Check if IAM API is enabled
    if gcloud services list --enabled --filter="name:iam.googleapis.com" --format="value(name)" | grep -q iam; then
        check_status "IAM API enabled" "pass"
    else
        check_status "IAM API not enabled" "fail" "Run: gcloud services enable iam.googleapis.com"
    fi
    
    # Check workload identity pool
    if gcloud iam workload-identity-pools describe github-pool --location="global" --project="$PROJECT_ID" &>/dev/null; then
        check_status "Workload Identity Pool exists" "pass"
    else
        check_status "Workload Identity Pool missing" "fail" "Run: ./scripts/setup-wif.sh"
    fi
    
    # Check workload identity provider
    if gcloud iam workload-identity-pools providers describe github-provider --workload-identity-pool=github-pool --location="global" --project="$PROJECT_ID" &>/dev/null; then
        check_status "Workload Identity Provider exists" "pass"
    else
        check_status "Workload Identity Provider missing" "fail" "Run: ./scripts/setup-wif.sh"
    fi
    
    # Check service account
    SA_EMAIL="github-actions@$PROJECT_ID.iam.gserviceaccount.com"
    if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" &>/dev/null; then
        check_status "GitHub Actions service account exists" "pass"
    else
        check_status "GitHub Actions service account missing" "fail" "Run: ./scripts/setup-wif.sh"
    fi
fi

echo ""
echo -e "${BLUE}Checking required APIs...${NC}"

REQUIRED_APIS=(
    "cloudbuild.googleapis.com"
    "run.googleapis.com"
    "sqladmin.googleapis.com"
    "secretmanager.googleapis.com"
    "artifactregistry.googleapis.com"
    "cloudscheduler.googleapis.com"
    "pubsub.googleapis.com"
    "cloudfunctions.googleapis.com"
    "compute.googleapis.com"
    "dns.googleapis.com"
    "monitoring.googleapis.com"
    "logging.googleapis.com"
    "storage-api.googleapis.com"
    "iam.googleapis.com"
    "cloudresourcemanager.googleapis.com"
    "servicenetworking.googleapis.com"
    "vpcaccess.googleapis.com"
)

if [ -n "$PROJECT_ID" ]; then
    for api in "${REQUIRED_APIS[@]}"; do
        if gcloud services list --enabled --filter="name:$api" --format="value(name)" | grep -q "$(echo $api | cut -d'.' -f1)"; then
            check_status "API enabled: $api" "pass"
        else
            check_status "API not enabled: $api" "fail" "Run: gcloud services enable $api"
        fi
    done
fi

echo ""
echo -e "${BLUE}Checking Terraform backend...${NC}"

if [ -n "$PROJECT_ID" ]; then
    BUCKET_NAME="$PROJECT_ID-terraform-state"
    if gsutil ls -b "gs://$BUCKET_NAME" &>/dev/null; then
        check_status "Terraform state bucket exists" "pass"
        
        # Check versioning
        if gsutil versioning get "gs://$BUCKET_NAME" | grep -q "Enabled"; then
            check_status "Bucket versioning enabled" "pass"
        else
            check_status "Bucket versioning not enabled" "warn" "Run: gsutil versioning set on gs://$BUCKET_NAME"
        fi
    else
        check_status "Terraform state bucket missing" "fail" "Run: gsutil mb gs://$BUCKET_NAME"
    fi
fi

echo ""
echo -e "${BLUE}Checking directory structure...${NC}"

# Check if we're in the right directory
if [ -f "terraform.tfvars.example" ] && [ -d "environments" ] && [ -d "modules" ]; then
    check_status "Project structure correct" "pass"
else
    check_status "Project structure incorrect" "fail" "Run from project root directory"
fi

# Check environments
ENVIRONMENTS=("common" "dev" "stage" "prod" "sandbox")
for env in "${ENVIRONMENTS[@]}"; do
    if [ -d "environments/$env" ] && [ -f "environments/$env/main.tf" ]; then
        check_status "Environment exists: $env" "pass"
    else
        if [ "$env" = "sandbox" ]; then
            check_status "Environment missing: $env" "warn" "Sandbox is optional for testing"
        else
            check_status "Environment missing: $env" "fail"
        fi
    fi
done

# Check modules
MODULES=("networking" "cloud-run" "database" "storage" "security" "monitoring")
for module in "${MODULES[@]}"; do
    if [ -d "modules/$module" ] && [ -f "modules/$module/main.tf" ]; then
        check_status "Module exists: $module" "pass"
    else
        check_status "Module missing: $module" "warn"
    fi
done

echo ""
echo -e "${BLUE}Summary${NC}"
echo "=========="
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${YELLOW}Warnings: $WARNINGS${NC}"
echo -e "${RED}Failed: $FAILED${NC}"

echo ""
if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}All critical prerequisites are met!${NC}"
    echo -e "${GREEN}Your CI/CD pipeline should work correctly.${NC}"
    
    if [ $WARNINGS -gt 0 ]; then
        echo ""
        echo -e "${YELLOW}Consider addressing the warnings for optimal setup.${NC}"
    fi
else
    echo -e "${RED}Some prerequisites are missing.${NC}"
    echo -e "${RED}Please address the failed checks before running the CI/CD pipeline.${NC}"
    echo ""
    echo -e "${YELLOW}Quick fixes:${NC}"
    echo "1. Run: ./scripts/setup-secrets.sh"
    echo "2. Run: ./scripts/setup-wif.sh"
    echo "3. Enable missing APIs with: gcloud services enable [API_NAME]"
    echo "4. Create Terraform state bucket: gsutil mb gs/$PROJECT_ID-terraform-state"
fi

echo ""
echo -e "${BLUE}For detailed setup instructions, see docs/prerequisites.md${NC}"

exit $FAILED
