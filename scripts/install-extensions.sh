# Install required VS Code extensions for Terraform and cloud development
extensions=(
  "hashicorp.terraform"
  "ms-vscode.vscode-json" 
  "redhat.vscode-yaml"
  "ms-vscode.vscode-docker"
  "googlecloudtools.cloudcode"
  "github.vscode-github-actions"
  "ms-vscode.vscode-eslint"
  "ms-vscode.vscode-prettier"
)

for extension in "${extensions[@]}"; do
  code --install-extension "$extension"
done

echo "✅ VS Code extensions installed successfully!"
echo ""
echo "Recommended extensions installed:"
echo "- Terraform: Syntax highlighting and validation"
echo "- JSON/YAML: Configuration file support"
echo "- Docker: Container development"
echo "- Cloud Code: Google Cloud integration"
echo "- GitHub Actions: CI/CD workflow support"
echo "- ESLint/Prettier: Code formatting and linting"
