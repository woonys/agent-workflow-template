#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────────────
# Agent Workflow Template — Setup Script
#
# Usage:
#   ./scripts/setup.sh --config config.yaml --output /path/to/repo
#
# This script reads a config.yaml and generates all agent
# workflow files with placeholders replaced.
# ──────────────────────────────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# ── Parse arguments ──
CONFIG_FILE=""
OUTPUT_DIR=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --config|-c)
      CONFIG_FILE="$2"
      shift 2
      ;;
    --output|-o)
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: $0 --config <config.yaml> --output <target-dir>"
      echo ""
      echo "Options:"
      echo "  --config, -c   Path to config.yaml"
      echo "  --output, -o   Target directory (your repo root)"
      echo "  --help, -h     Show this help"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

if [[ -z "$CONFIG_FILE" ]]; then
  echo "Error: --config is required"
  exit 1
fi

if [[ -z "$OUTPUT_DIR" ]]; then
  echo "Error: --output is required"
  exit 1
fi

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: Config file not found: $CONFIG_FILE"
  exit 1
fi

# ── Check dependencies ──
if ! command -v yq &> /dev/null; then
  echo "Error: 'yq' is required but not installed."
  echo "Install with: brew install yq (macOS) or snap install yq (Linux)"
  exit 1
fi

# ── Read config ──
echo "Reading config from: $CONFIG_FILE"

GITHUB_OWNER=$(yq '.github_owner' "$CONFIG_FILE")
GITHUB_REPO=$(yq '.github_repo' "$CONFIG_FILE")
PROJECT_NAME=$(yq '.project_name' "$CONFIG_FILE")
LANGUAGE=$(yq '.language' "$CONFIG_FILE")
FRAMEWORK=$(yq '.framework' "$CONFIG_FILE")
LINT_COMMAND=$(yq '.lint_command' "$CONFIG_FILE")
TEST_COMMAND=$(yq '.test_command' "$CONFIG_FILE")
BUILD_COMMAND=$(yq '.build_command' "$CONFIG_FILE")
INSTALL_COMMAND=$(yq '.install_command' "$CONFIG_FILE")
DEFAULT_AGENT=$(yq '.default_agent' "$CONFIG_FILE")

# Build routing labels JSON array
ROUTING_LABELS=$(yq -o=json '.routing_labels[].label' "$CONFIG_FILE" | jq -sc '.')

# Build label-to-agent JS map
LABEL_TO_AGENT_MAP="{"
FIRST=true
for i in $(seq 0 $(($(yq '.routing_labels | length' "$CONFIG_FILE") - 1))); do
  LABEL=$(yq ".routing_labels[$i].label" "$CONFIG_FILE")
  AGENT=$(yq ".routing_labels[$i].agent" "$CONFIG_FILE")
  if [[ "$FIRST" == "true" ]]; then
    FIRST=false
  else
    LABEL_TO_AGENT_MAP+=","
  fi
  LABEL_TO_AGENT_MAP+=$'\n'"              '${LABEL}': '${AGENT}'"
done
LABEL_TO_AGENT_MAP+=$'\n'"            }"

# Build routing labels for setup-labels.yml
ROUTING_LABELS_SETUP=""
for i in $(seq 0 $(($(yq '.routing_labels | length' "$CONFIG_FILE") - 1))); do
  LABEL=$(yq ".routing_labels[$i].label" "$CONFIG_FILE")
  COLOR=$(yq ".routing_labels[$i].color // \"7057FF\"" "$CONFIG_FILE")
  DESC=$(yq ".routing_labels[$i].description // \"Route to agent\"" "$CONFIG_FILE")
  ROUTING_LABELS_SETUP+="              { name: '${LABEL}', color: '${COLOR}', description: '${DESC}' },"$'\n'
done

echo ""
echo "Configuration:"
echo "  Owner:     $GITHUB_OWNER"
echo "  Repo:      $GITHUB_REPO"
echo "  Project:   $PROJECT_NAME"
echo "  Language:  $LANGUAGE"
echo "  Framework: $FRAMEWORK"
echo "  Labels:    $ROUTING_LABELS"
echo ""

# ── Create output directories ──
mkdir -p "$OUTPUT_DIR/.claude/agents"
mkdir -p "$OUTPUT_DIR/.github/workflows"

# ── Helper: Replace placeholders in a file ──
replace_placeholders() {
  local file="$1"
  sed -i '' \
    -e "s|{{GITHUB_OWNER}}|${GITHUB_OWNER}|g" \
    -e "s|{{GITHUB_REPO}}|${GITHUB_REPO}|g" \
    -e "s|{{PROJECT_NAME}}|${PROJECT_NAME}|g" \
    -e "s|{{LANGUAGE}}|${LANGUAGE}|g" \
    -e "s|{{FRAMEWORK}}|${FRAMEWORK}|g" \
    -e "s|{{LINT_COMMAND}}|${LINT_COMMAND}|g" \
    -e "s|{{TEST_COMMAND}}|${TEST_COMMAND}|g" \
    -e "s|{{BUILD_COMMAND}}|${BUILD_COMMAND}|g" \
    -e "s|{{INSTALL_COMMAND}}|${INSTALL_COMMAND}|g" \
    -e "s|{{DEFAULT_AGENT_FILE}}|${DEFAULT_AGENT}|g" \
    "$file"

  # These contain special characters, use perl for safety
  perl -pi -e "s|\{\{ROUTING_LABELS\}\}|${ROUTING_LABELS}|g" "$file"
  perl -pi -e "s|\{\{LABEL_TO_AGENT_MAP\}\}|${LABEL_TO_AGENT_MAP}|g" "$file" 2>/dev/null || true
  perl -pi -e "s|\{\{ROUTING_LABELS_SETUP\}\}|${ROUTING_LABELS_SETUP}|g" "$file" 2>/dev/null || true
}

# ── Copy and process .template files ──
echo "Processing template files..."

# .claude/settings.json (copy as-is)
cp "$TEMPLATE_DIR/.claude/settings.json" "$OUTPUT_DIR/.claude/settings.json"
echo "  ✓ .claude/settings.json"

# .template files → remove .template suffix after copying
for template_file in $(find "$TEMPLATE_DIR" -name "*.template" -type f); do
  relative="${template_file#$TEMPLATE_DIR/}"
  output_file="$OUTPUT_DIR/${relative%.template}"

  mkdir -p "$(dirname "$output_file")"
  cp "$template_file" "$output_file"
  replace_placeholders "$output_file"
  echo "  ✓ ${relative%.template}"
done

# ── Copy and process workflow files (non-template) ──
for workflow_file in "$TEMPLATE_DIR/.github/workflows/"*.yml; do
  filename="$(basename "$workflow_file")"
  cp "$workflow_file" "$OUTPUT_DIR/.github/workflows/$filename"
  replace_placeholders "$OUTPUT_DIR/.github/workflows/$filename"
  echo "  ✓ .github/workflows/$filename"
done

echo ""
echo "✅ Setup complete! Files generated in: $OUTPUT_DIR"
echo ""
echo "Next steps:"
echo "  1. Review and customize the generated files"
echo "  2. Add framework-specific setup steps to agent-developer.yml and agent-qa.yml"
echo "  3. Customize ci.yml for your build pipeline"
echo "  4. Write your agent persona files (.claude/agents/*.md)"
echo "  5. Push to GitHub and run 'Setup Agent Labels' workflow"
echo "  6. Add ANTHROPIC_API_KEY and AGENT_PAT to GitHub Secrets"
