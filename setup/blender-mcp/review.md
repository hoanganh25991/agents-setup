# Review: blender-mcp

**Official:** https://www.blender.org/lab/mcp-server/  
**Community:** https://github.com/ahujasid/blender-mcp

## Verdict

**Adopted** — official Blender Lab stack on Blender 5.1.2 + Cursor. Live scene editing via MCP works well (modeling, environment, camera) once add-on bridge + Online Access are enabled.

## Notes

- Add-on zip bundled: `setup/blender-mcp/mcp-1.0.0.zip`
- Must enable **Allow Online Access** before **Start MCP Bridge Server**
- MCP server cloned to `~/.agents/blender_mcp/` by `setup.sh`

## Rating

Update `review.json` (or use the visualizer and export), then `./webloc.sh build` to persist.
