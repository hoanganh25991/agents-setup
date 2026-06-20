# Graph Report - agents-setup  (2026-06-20)

## Corpus Check
- 17 files · ~11,660 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 57 nodes · 51 edges · 15 communities (3 shown, 12 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `8c1b0c7c`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- [[_COMMUNITY_Webloc Shared Library|Webloc Shared Library]]
- [[_COMMUNITY_Build & Crawler|Build & Crawler]]
- [[_COMMUNITY_Review CLI|Review CLI]]
- [[_COMMUNITY_Setup Scaffolding|Setup Scaffolding]]
- [[_COMMUNITY_Deep Plan Setup|Deep Plan Setup]]
- [[_COMMUNITY_Site Branding|Site Branding]]
- [[_COMMUNITY_Git Secret Scan|Git Secret Scan]]
- [[_COMMUNITY_Graphify Setup|Graphify Setup]]
- [[_COMMUNITY_Add Command|Add Command]]
- [[_COMMUNITY_List Command|List Command]]
- [[_COMMUNITY_Search Command|Search Command]]
- [[_COMMUNITY_Serve Command|Serve Command]]
- [[_COMMUNITY_CLI Router|CLI Router]]
- [[_COMMUNITY_Community 13|Community 13]]
- [[_COMMUNITY_Community 14|Community 14]]

## God Nodes (most connected - your core abstractions)
1. `review.sh script` - 4 edges
2. `build.sh script` - 3 edges
3. `collect_images_json()` - 3 edges
4. `setup.sh script` - 3 edges
5. `is_webloc_cache()` - 2 edges
6. `extract_page_images()` - 2 edges
7. `fetch_search_images()` - 2 edges
8. `attach_setup_data()` - 2 edges
9. `usage_review()` - 2 edges
10. `update_review_md()` - 2 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (15 total, 12 thin omitted)

### Community 1 - "Build & Crawler"
Cohesion: 0.23
Nodes (6): attach_setup_data(), collect_images_json(), extract_page_images(), fetch_search_images(), is_webloc_cache(), build.sh script

### Community 2 - "Review CLI"
Cohesion: 0.53
Nodes (4): update_review_md(), update_setup_md_review_table(), usage_review(), review.sh script

### Community 3 - "Setup Scaffolding"
Cohesion: 0.83
Nodes (3): create_setup(), list_missing(), setup.sh script

## Knowledge Gaps
- **13 isolated node(s):** `setup.sh script`, `setup.sh script`, `UV_TOOL_DIR`, `setup.sh script`, `setup.sh script` (+8 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **12 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **What connects `setup.sh script`, `setup.sh script`, `UV_TOOL_DIR` to the rest of the system?**
  _13 weakly-connected nodes found - possible documentation gaps or missing edges._