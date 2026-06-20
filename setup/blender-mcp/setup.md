# blender-mcp setup

Connect **Cursor** to a running **Blender 5.1+** session via [Blender Lab MCP](https://www.blender.org/lab/mcp-server/).

Three pieces work together:

| Piece | Where | Role |
|---|---|---|
| **Blender add-on** | Inside Blender | TCP bridge on `localhost:9876` — runs `bpy` code |
| **MCP server** | Cursor (stdio) | Relays MCP tool calls → add-on |
| **Cursor MCP config** | Cursor Settings | Launches the MCP server process |

Official docs: https://www.blender.org/lab/mcp-server/  
Source (MCP server): https://projects.blender.org/lab/blender_mcp

## Repo layout

```
setup/blender-mcp/
├── mcp-1.0.0.zip      # Blender Lab add-on (drag into Blender)
├── setup.sh           # Installs MCP server + skill/rule/config → ~/.agents
├── setup.md
├── review.json
└── review.md

~/.agents/               # created by setup.sh
├── blender_mcp/         # official MCP server (git clone)
├── skills/blender-mcp/SKILL.md
├── rules/blender-mcp.mdc
└── config/cursor-blender-mcp.json
```

## Quick start (verified on Blender 5.1.2 + Cursor)

### 1. MCP server + Cursor config

```bash
brew install uv          # if missing
./setup/blender-mcp/setup.sh
```

Paste `mcpServers` from `~/.agents/config/cursor-blender-mcp.json` into **Cursor → Settings → MCP → Add new global MCP server**, then **restart Cursor**.

### 2. Blender add-on (one-time)

Add-on zip is bundled in this repo:

`setup/blender-mcp/mcp-1.0.0.zip`

(or download again from https://www.blender.org/lab/mcp-server/)

1. Open **Blender 5.1+**
2. **Drag & drop** `mcp-1.0.0.zip` into the Blender window **twice**
   - First drop → adds Blender Lab extension repository
   - Second drop → installs the **MCP** add-on
3. **Edit → Preferences → Extensions** → enable **MCP**
4. Open add-on **Preferences** (gear icon):
   - Optional: enable **Auto Start**
   - Default port: `9876`, host: `localhost`

### 3. Enable network access (required)

The add-on refuses to start without this:

1. **Edit → Preferences → System → Network**
2. Enable **Allow Online Access**
3. Restart Blender if the checkbox was off before

> This only grants permission for local socket/network use inside Blender — not sending your files anywhere. See the [security note](https://www.blender.org/lab/mcp-server/) on the official page.

### 4. Start the bridge in Blender

1. **Edit → Preferences → Extensions → MCP → Preferences**
2. Click **Start MCP Bridge Server**
3. Confirm status shows **Server is running**

Check from terminal:

```bash
lsof -i :9876   # should list Blender
```

### 5. Verify end-to-end

1. Blender open, bridge **running**
2. Cursor restarted with MCP config
3. In chat: *"List objects in my Blender scene"*

Agent should call Blender MCP tools (`get_objects_summary`, `execute_blender_code`, …).

## Which stack?

| | Official (Blender Lab) | Community (ahujasid) |
|---|---|---|
| Blender | **5.1+** | 3.0+ |
| Add-on | `mcp-1.0.0.zip` / Lab repo | `addon.py` from GitHub |
| MCP server | `~/.agents/blender_mcp/mcp` | `uvx blender-mcp` |
| Default | **`setup.sh`** (no flags) | `setup.sh --community` |

Default: **official** (Blender Lab).

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Online access must be enabled…` | Preferences → System → Network → **Allow Online Access** |
| `Cannot connect to Blender at localhost:9876` | Start bridge in add-on prefs; keep Blender open |
| MCP tools missing in Cursor | Restart Cursor after adding MCP config |
| Connection flaky | Only one MCP client at a time (Cursor *or* Claude Desktop) |
| Checkbox greyed out | Blender launched with `--offline-mode` — reopen normally or use `--online-mode` |

## What MCP enables (vs external scripts)

- Edit the **open** `.blend` live — no reload
- **Screenshot / render** viewport for visual feedback
- **Inspect** scene hierarchy, materials, poly counts before writing `bpy`
- Iterative modeling: measure → adjust → preview in one loop

Example session: minigun model + beach environment + first-person camera — all driven through MCP in the active Blender session.

## Security

LLM-generated Python runs **inside Blender without sandbox**. Use a VM or non-sensitive files. Details: https://www.blender.org/lab/mcp-server/
