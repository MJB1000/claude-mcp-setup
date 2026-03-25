#!/bin/bash
# =============================================================================
# Claude Code MCP Setup — Bootstrap Script
# Run this on any new Mac to restore the full MCP toolchain
# Usage: curl -sL https://raw.githubusercontent.com/MJB1000/claude-mcp-setup/main/bootstrap.sh | bash
# =============================================================================

set -e

echo "========================================="
echo "  Claude Code MCP Bootstrap"
echo "  Setting up MCP servers..."
echo "========================================="

# --- 1. Install prerequisites ---
echo ""
echo "[1/6] Checking prerequisites..."

# Node.js
if ! command -v node &>/dev/null; then
  echo "  Installing Node.js via nvm..."
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
  export NVM_DIR="$HOME/.nvm"
  [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
  nvm install --lts
else
  echo "  ✓ Node.js $(node --version)"
fi

# Bun
if ! command -v bun &>/dev/null && [ ! -f "$HOME/.bun/bin/bun" ]; then
  echo "  Installing Bun..."
  curl -fsSL https://bun.sh/install | bash
else
  BUN_PATH="${HOME}/.bun/bin/bun"
  [ -f "$BUN_PATH" ] && echo "  ✓ Bun $($BUN_PATH --version)" || echo "  ✓ Bun $(bun --version)"
fi

# GitHub CLI
if ! command -v gh &>/dev/null && [ ! -f "$HOME/.local/bin/gh" ]; then
  echo "  Installing GitHub CLI..."
  curl -sS https://webi.sh/gh | sh
else
  echo "  ✓ GitHub CLI installed"
fi

# --- 2. Clone FigmaEdit MCP ---
echo ""
echo "[2/6] Setting up FigmaEdit MCP..."

FIGMA_EDIT_DIR="$HOME/Documents/CLAUDE/figma-edit-mcp"
if [ ! -d "$FIGMA_EDIT_DIR" ]; then
  mkdir -p "$HOME/Documents/CLAUDE"
  git clone https://github.com/neozhehan/figma-edit-mcp.git "$FIGMA_EDIT_DIR"
  cd "$FIGMA_EDIT_DIR"
  "$HOME/.bun/bin/bun" install
  "$HOME/.bun/bin/bun" run build
  echo "  ✓ FigmaEdit MCP cloned and built"
else
  echo "  ✓ FigmaEdit MCP already exists"
fi

# --- 3. Configure Claude Code MCP servers ---
echo ""
echo "[3/6] Configuring Claude Code MCP servers..."

MCP_CONFIG="$HOME/.claude/.mcp.json"
mkdir -p "$HOME/.claude"

cat > "$MCP_CONFIG" << 'MCPEOF'
{
  "mcpServers": {
    "figma-desktop": {
      "type": "http",
      "url": "http://127.0.0.1:3845/mcp"
    },
    "FigmaEdit": {
      "type": "stdio",
      "command": "BUN_PATH_PLACEHOLDER",
      "args": ["run", "FIGMA_EDIT_PATH_PLACEHOLDER"]
    },
    "replicate": {
      "type": "sse",
      "url": "https://mcp.replicate.com/sse"
    },
    "klaviyo-mcp": {
      "type": "stdio",
      "command": "npx",
      "args": ["-y", "klaviyo-mcp"],
      "env": {
        "KLAVIYO_API_KEY": "${KLAVIYO_API_KEY}"
      }
    }
  }
}
MCPEOF

# Fix paths for this machine
sed -i '' "s|BUN_PATH_PLACEHOLDER|$HOME/.bun/bin/bun|g" "$MCP_CONFIG"
sed -i '' "s|FIGMA_EDIT_PATH_PLACEHOLDER|$HOME/Documents/CLAUDE/figma-edit-mcp/dist/server.js|g" "$MCP_CONFIG"

echo "  ✓ MCP config written to $MCP_CONFIG"

# --- 4. Set up MJML email pipeline ---
echo ""
echo "[4/7] Setting up MJML email pipeline..."

MJML_DIR="$HOME/Documents/CLAUDE/email-mjml"
if [ ! -d "$MJML_DIR/node_modules" ]; then
  mkdir -p "$MJML_DIR/templates" "$MJML_DIR/output"
  cd "$MJML_DIR"
  npm init -y 2>/dev/null
  npm install mjml
  cat > "$MJML_DIR/build.sh" << 'BUILDEOF'
#!/bin/bash
MJML="./node_modules/.bin/mjml"
INPUT_DIR="./templates"
OUTPUT_DIR="./output"
mkdir -p "$OUTPUT_DIR"
if [ -n "$1" ]; then
  $MJML "$INPUT_DIR/$1.mjml" -o "$OUTPUT_DIR/$1.html"
  echo "Compiled: $1.html"
else
  for file in "$INPUT_DIR"/*.mjml; do
    [ -f "$file" ] || continue
    name=$(basename "$file" .mjml)
    $MJML "$file" -o "$OUTPUT_DIR/$name.html"
    echo "Compiled: $name.html"
  done
fi
echo "Done. Output in $OUTPUT_DIR/"
BUILDEOF
  chmod +x "$MJML_DIR/build.sh"
  echo "  ✓ MJML pipeline created"
else
  echo "  ✓ MJML pipeline already exists"
fi

# --- 5. Set up environment variables ---
echo ""
echo "[5/7] Checking environment variables..."

if [ -z "$KLAVIYO_API_KEY" ]; then
  echo "  ⚠ KLAVIYO_API_KEY not set. Add to your shell profile:"
  echo '    export KLAVIYO_API_KEY="your-key-here"'
else
  echo "  ✓ KLAVIYO_API_KEY is set"
fi

# --- 6. Replicate OAuth ---
echo ""
echo "[6/7] Replicate MCP..."
echo "  Replicate uses OAuth — authenticate in Claude Code on first use."
echo "  A browser window will open for authorization."

# --- 7. Summary ---
echo ""
echo "[7/7] Setup complete!"
echo ""
echo "========================================="
echo "  MCP Servers Configured:"
echo "  - figma-desktop    — Figma Desktop (local, port 3845)"
echo "  - FigmaEdit        — figma-edit-mcp (stdio via Bun)"
echo "  - replicate        — Replicate API (SSE, OAuth)"
echo "  - klaviyo-mcp      — Klaviyo templates/campaigns (stdio)"
echo ""
echo "  MJML Email Pipeline:"
echo "  - Templates: ~/Documents/CLAUDE/email-mjml/templates/*.mjml"
echo "  - Build:     cd ~/Documents/CLAUDE/email-mjml && ./build.sh"
echo "  - Output:    ~/Documents/CLAUDE/email-mjml/output/*.html"
echo ""
echo "  Next steps:"
echo "  1. Open Figma Desktop with Dev Mode + MCP Server enabled"
echo "  2. Set KLAVIYO_API_KEY in your shell profile"
echo "  3. Launch Claude Code — Replicate will prompt OAuth on first use"
echo "  4. Verify with /mcp in Claude Code"
echo "========================================="
