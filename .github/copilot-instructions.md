<!-- Use this file to provide workspace-specific custom instructions to Copilot. For more details, visit https://code.visualstudio.com/docs/copilot/copilot-customization#_use-a-githubcopilotinstructionsmd-file -->

# Google Cloud Infrastructure Project

This is a Terraform-based Google Cloud infrastructure project following Google Cloud best practices.

## Key Guidelines:
- Use Terraform modules for reusable infrastructure components
- Follow Google Cloud naming conventions and resource organization
- Implement proper IAM with principle of least privilege
- Use Workload Identity Federation for CI/CD
- Separate environments (dev/stage/prod/common) with appropriate variable files
- Include proper monitoring, alerting, and security configurations
- Use Cloud Run for containerized workloads with proper scaling and security
- Implement Cloud Armor for DDoS protection and WAF capabilities
- Use Cloud SQL for managed PostgreSQL with proper backup and HA configuration
