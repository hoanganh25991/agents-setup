# blender-mcp setup (~/.agents)

**Repo:** https://github.com/ahujasid/blender-mcp

Install under **`~/.agents`** so Cursor (and other agents that read `~/.agents/skills`) can control Blender via MCP.

**Official (Blender Lab, recommended for Blender 5.1+):** https://www.blender.org/lab/mcp-server/  
**Official source:** https://projects.blender.org/lab/blender_mcp

## Which stack?

| | Official (Blender Lab) | Community (ahujasid) |
|---|---|---|
| Blender | **5.1+** | 3.0+ |
| Addon | Blender Lab extension | `addon.py` from GitHub |
| MCP server | clone → `~/.agents/blender_mcp/mcp` | `uvx blender-mcp` (PyPI) |
| Extras | API docs in MCP, scene analysis | Sketchfab, Poly Haven, Hyper3D, viewport screenshots |

Default: **`--official`** (you have Blender 5.1.2). Use **`--community`** for the older popular addon.

## Layout

```
~/.agents/
├── blender_mcp/              # official MCP server (git clone, --official only)
├── skills/blender-mcp/SKILL.md
├── rules/blender-mcp.mdc
└── config/cursor-blender-mcp.json   # paste into Cursor Settings → MCP
```

## Install

```bash
./setup/blender-mcp/setup.sh              # official + ~/.agents skill/rule + MCP config snippet
./setup/blender-mcp/setup.sh --community  # PyPI community server instead
```

## Blender addon (manual, one-time)

### Official (recommended)

1. Open Blender 5.1+
2. Download the add-on zip from https://www.blender.org/lab/mcp-server/
3. Drag & drop into Blender **twice** (first adds Blender Lab repo, second installs the add-on)
   - Or: Edit → Preferences → Extensions → add repo `https://lab.blender.org/` → install MCP add-on
4. Enable the add-on; optional: **Start at launch** in add-on preferences

### Community

1. Download `addon.py` from https://github.com/ahujasid/blender-mcp/releases
2. Blender → Edit → Preferences → Add-ons → Install → enable **Blender MCP**
3. In the 3D View sidebar (N panel), open **BlenderMCP** and click **Connect**

## Cursor MCP

After `./setup/blender-mcp/setup.sh`, open `~/.agents/config/cursor-blender-mcp.json` and paste into **Cursor → Settings → MCP → Add new global MCP server**.

Prerequisites on the Mac:

- Blender running with the MCP add-on enabled
- `uv` installed (`brew install uv`)
- Only **one** MCP server instance (Cursor *or* Claude Desktop, not both)

## Verify

1. Start Blender, enable MCP add-on (server listening)
2. Restart Cursor after adding MCP config
3. In chat: *"List objects in my Blender scene"* — agent should call Blender MCP tools

## Security

Both stacks execute **LLM-generated Python inside Blender** with no sandbox. Use a VM or non-sensitive files. See https://www.blender.org/lab/mcp-server/
