#!/bin/bash

# Sandbox Environment Manager
# This script helps you create, test, and destroy sandbox environments locally

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

SANDBOX_DIR="environments/sandbox"

show_help() {
    echo -e "${GREEN}🧪 Sandbox Environment Manager${NC}"
    echo "=================================="
    echo ""
    echo "Usage: $0 [command]"
    echo ""
    echo "Commands:"
    echo "  create     - Create a new sandbox environment"
    echo "  test       - Test the sandbox environment"
    echo "  destroy    - Destroy the sandbox environment"
    echo "  status     - Check sandbox status"
    echo "  logs       - Show terraform logs"
    echo "  help       - Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 create"
    echo "  $0 test"
    echo "  $0 destroy"
}

check_prerequisites() {
    echo -e "${BLUE}🔍 Checking prerequisites...${NC}"
    
    # Check if we're in the right directory
    if [ ! -d "$SANDBOX_DIR" ]; then
        echo -e "${RED}❌ Sandbox directory not found. Run from project root.${NC}"
        exit 1
    fi
    
    # Check if terraform is installed
    if ! command -v terraform &> /dev/null; then
        echo -e "${RED}❌ Terraform not installed${NC}"
        exit 1
    fi
    
    # Check if gcloud is installed and authenticated
    if ! command -v gcloud &> /dev/null; then
        echo -e "${RED}❌ gcloud CLI not installed${NC}"
        exit 1
    fi
    
    if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | grep -q .; then
        echo -e "${RED}❌ gcloud not authenticated. Run: gcloud auth login${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}✅ Prerequisites OK${NC}"
}

create_sandbox() {
    echo -e "${GREEN}🚀 Creating sandbox environment...${NC}"
    
    cd "$SANDBOX_DIR"
    
    # Copy terraform.tfvars if it doesn't exist
    if [ ! -f "terraform.tfvars" ]; then
        if [ -f "terraform.tfvars.example" ]; then
            echo -e "${YELLOW}📋 Creating terraform.tfvars from example...${NC}"
            cp terraform.tfvars.example terraform.tfvars
            echo -e "${YELLOW}⚠️  Please edit terraform.tfvars with your actual values${NC}"
        else
            echo -e "${RED}❌ No terraform.tfvars.example found${NC}"
            exit 1
        fi
    fi
    
    # Initialize terraform
    echo -e "${BLUE}🔧 Initializing Terraform...${NC}"
    terraform init
    
    # Plan
    echo -e "${BLUE}📋 Creating plan...${NC}"
    terraform plan -out=tfplan
    
    # Apply
    echo -e "${BLUE}🚀 Applying changes...${NC}"
    terraform apply tfplan
    
    # Get outputs
    echo -e "${GREEN}📊 Sandbox created successfully!${NC}"
    echo ""
    terraform output -json sandbox_info | jq -r '
    "🎯 Sandbox Information:",
    "  Subdomain: " + .subdomain,
    "  Load Balancer IP: " + .load_balancer_ip,
    "  Created: " + .created_at,
    "",
    "🧪 Test URLs:"
    ' 2>/dev/null || echo "Run 'terraform output' to see details"
    
    terraform output -json test_urls 2>/dev/null | jq -r 'to_entries[] | "  " + .key + ": " + .value' || true
    
    echo ""
    echo -e "${YELLOW}💡 Test your sandbox with: $0 test${NC}"
    echo -e "${YELLOW}🧹 Cleanup with: $0 destroy${NC}"
    
    cd - > /dev/null
}

test_sandbox() {
    echo -e "${GREEN}🔬 Testing sandbox environment...${NC}"
    
    cd "$SANDBOX_DIR"
    
    # Check if sandbox exists
    if [ ! -f "terraform.tfstate" ]; then
        echo -e "${RED}❌ No sandbox environment found. Create one with: $0 create${NC}"
        exit 1
    fi
    
    # Get test URLs
    echo -e "${BLUE}📋 Getting test URLs...${NC}"
    test_urls=$(terraform output -json test_urls 2>/dev/null || echo '{}')
    
    if [ "$test_urls" = "{}" ]; then
        echo -e "${YELLOW}⚠️  No test URLs found in terraform output${NC}"
        cd - > /dev/null
        return
    fi
    
    # Test each URL
    echo "$test_urls" | jq -r 'to_entries[] | .key + "|" + .value' | while IFS='|' read -r name url; do
        echo -e "${BLUE}🧪 Testing $name: $url${NC}"
        
        response=$(curl -s -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")
        
        case $response in
            200)
                echo -e "${GREEN}✅ $name: OK (200)${NC}"
                ;;
            404)
                echo -e "${YELLOW}⚠️  $name: Not Found (404) - might be expected${NC}"
                ;;
            000)
                echo -e "${RED}❌ $name: Connection failed${NC}"
                ;;
            *)
                echo -e "${YELLOW}⚠️  $name: Unexpected response ($response)${NC}"
                ;;
        esac
    done
    
    echo ""
    echo -e "${GREEN}🎉 Testing complete!${NC}"
    
    cd - > /dev/null
}

destroy_sandbox() {
    echo -e "${YELLOW}🧹 Destroying sandbox environment...${NC}"
    
    cd "$SANDBOX_DIR"
    
    # Check if sandbox exists
    if [ ! -f "terraform.tfstate" ]; then
        echo -e "${YELLOW}⚠️  No sandbox environment found${NC}"
        cd - > /dev/null
        return
    fi
    
    # Confirm destruction
    read -p "Are you sure you want to destroy the sandbox environment? (y/N): " confirm
    if [[ $confirm != [yY] ]]; then
        echo "Cancelled."
        cd - > /dev/null
        return
    fi
    
    # Destroy
    echo -e "${BLUE}💥 Destroying resources...${NC}"
    terraform destroy -auto-approve
    
    echo -e "${GREEN}✅ Sandbox environment destroyed${NC}"
    
    cd - > /dev/null
}

show_status() {
    echo -e "${BLUE}📊 Sandbox Status${NC}"
    echo "=================="
    
    cd "$SANDBOX_DIR"
    
    if [ ! -f "terraform.tfstate" ]; then
        echo -e "${YELLOW}⚠️  No sandbox environment found${NC}"
    else
        echo -e "${GREEN}✅ Sandbox environment exists${NC}"
        
        # Show outputs if available
        if terraform output sandbox_info &>/dev/null; then
            echo ""
            echo -e "${BLUE}📋 Details:${NC}"
            terraform output -json sandbox_info | jq -r '
            "  Subdomain: " + .subdomain,
            "  Load Balancer IP: " + .load_balancer_ip,
            "  Created: " + .created_at
            ' 2>/dev/null
        fi
        
        if terraform output test_urls &>/dev/null; then
            echo ""
            echo -e "${BLUE}🧪 Test URLs:${NC}"
            terraform output -json test_urls | jq -r 'to_entries[] | "  " + .key + ": " + .value' 2>/dev/null
        fi
    fi
    
    cd - > /dev/null
}

show_logs() {
    echo -e "${BLUE}📜 Recent Terraform Logs${NC}"
    echo "========================="
    
    cd "$SANDBOX_DIR"
    
    if [ -f ".terraform/terraform.tfstate" ]; then
        echo "Terraform backend state:"
        cat .terraform/terraform.tfstate | jq -r '.backend.config' 2>/dev/null || echo "No backend config"
    fi
    
    if [ -f "terraform.tfstate" ]; then
        echo ""
        echo "Last applied:"
        stat -f "%Sm" terraform.tfstate 2>/dev/null || stat -c "%y" terraform.tfstate 2>/dev/null || echo "Unknown"
    fi
    
    cd - > /dev/null
}

# Main script logic
case "${1:-help}" in
    create)
        check_prerequisites
        create_sandbox
        ;;
    test)
        check_prerequisites
        test_sandbox
        ;;
    destroy)
        check_prerequisites
        destroy_sandbox
        ;;
    status)
        check_prerequisites
        show_status
        ;;
    logs)
        show_logs
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}❌ Unknown command: $1${NC}"
        echo ""
        show_help
        exit 1
        ;;
esac
