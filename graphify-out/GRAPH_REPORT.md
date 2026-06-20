# Graph Report - agents-setup  (2026-06-20)

## Corpus Check
- 3 files · ~6,562 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 16 nodes · 17 edges · 4 communities (1 shown, 3 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `defd75e9`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- [[_COMMUNITY_Community 0|Community 0]]
- [[_COMMUNITY_Community 1|Community 1]]
- [[_COMMUNITY_Community 2|Community 2]]
- [[_COMMUNITY_Community 3|Community 3]]

## God Nodes (most connected - your core abstractions)
1. `collect_images_json()` - 3 edges
2. `add-setup.sh script` - 2 edges
3. `list_missing()` - 2 edges
4. `build.sh script` - 2 edges
5. `extract_page_images()` - 2 edges
6. `fetch_search_images()` - 2 edges
7. `attach_setup_data()` - 2 edges
8. `setup.sh script` - 1 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (4 total, 3 thin omitted)

### Community 2 - "Community 2"
Cohesion: 0.67
Nodes (3): collect_images_json(), extract_page_images(), fetch_search_images()

## Knowledge Gaps
- **1 isolated node(s):** `setup.sh script`
  These have ≤1 connection - possible missing edges or undocumented components.
- **3 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `collect_images_json()` connect `Community 2` to `Community 0`?**
  _High betweenness centrality (0.005) - this node is a cross-community bridge._
- **What connects `setup.sh script` to the rest of the system?**
  _1 weakly-connected nodes found - possible documentation gaps or missing edges._