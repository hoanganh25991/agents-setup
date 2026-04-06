#!/bin/bash
# Pixel Agents Demo Launcher
# This script launches the multi-agent demo with pixel visualization config

export CLAUDE_LOCAL_CONFIG="./.claude/settings.json"
export PIXEL_AGENTS_CONFIG="./.claude/pixel-agents.json"
export PIXEL_AGENTS_ENABLED="true"

echo "🎮 Pixel Agents Demo Starting..."
echo "Config: $CLAUDE_LOCAL_CONFIG"
echo "Agents: 11 unique characters"
echo ""

# Check if configs exist
if [ ! -f "$CLAUDE_LOCAL_CONFIG" ]; then
    echo "❌ Local config not found!"
    exit 1
fi

if [ ! -f "$PIXEL_AGENTS_CONFIG" ]; then
    echo "❌ Pixel agents config not found!"
    exit 1
fi

echo "✅ Configuration files loaded"
echo "📁 Log file: report-$(date +%Y%m%d).log"
echo ""
echo "To run the demo with pixel agents:"
echo "  1. Make sure pixel-agents plugin is installed:"
echo "     claude plugins search pixel-agents"
echo "  2. Run this demo with:"
echo "     cat demo.text | claude --config ./.claude/settings.json"
echo ""
echo "Or manually:"
echo "  export CLAUDE_LOCAL_CONFIG=./.claude/settings.json"
echo "  claude --prompt demo.text"
