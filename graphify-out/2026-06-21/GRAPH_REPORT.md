# Graph Report - agents-setup  (2026-06-21)

## Corpus Check
- 37 files · ~19,713 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 76 nodes · 65 edges · 23 communities (4 shown, 19 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `4828c7d8`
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
- [[_COMMUNITY_Community 15|Community 15]]
- [[_COMMUNITY_Community 16|Community 16]]
- [[_COMMUNITY_Community 17|Community 17]]
- [[_COMMUNITY_Community 18|Community 18]]
- [[_COMMUNITY_Community 19|Community 19]]
- [[_COMMUNITY_Community 20|Community 20]]
- [[_COMMUNITY_Community 21|Community 21]]
- [[_COMMUNITY_Community 22|Community 22]]

## God Nodes (most connected - your core abstractions)
1. `export-pptx.sh script` - 4 edges
2. `review.sh script` - 4 edges
3. `build.sh script` - 3 edges
4. `collect_images_json()` - 3 edges
5. `setup.sh script` - 3 edges
6. `info()` - 2 edges
7. `ok()` - 2 edges
8. `err()` - 2 edges
9. `is_webloc_cache()` - 2 edges
10. `extract_page_images()` - 2 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (23 total, 19 thin omitted)

### Community 1 - "Build & Crawler"
Cohesion: 0.23
Nodes (6): attach_setup_data(), collect_images_json(), extract_page_images(), fetch_search_images(), is_webloc_cache(), build.sh script

### Community 2 - "Review CLI"
Cohesion: 0.53
Nodes (4): update_review_md(), update_setup_md_review_table(), usage_review(), review.sh script

### Community 3 - "Setup Scaffolding"
Cohesion: 0.83
Nodes (3): create_setup(), list_missing(), setup.sh script

### Community 16 - "Community 16"
Cohesion: 0.70
Nodes (4): err(), info(), ok(), export-pptx.sh script

## Knowledge Gaps
- **20 isolated node(s):** `start-browser-tools.sh script`, `setup.sh script`, `setup.sh script`, `setup.sh script`, `setup.sh script` (+15 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **19 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **What connects `start-browser-tools.sh script`, `setup.sh script`, `setup.sh script` to the rest of the system?**
  _20 weakly-connected nodes found - possible documentation gaps or missing edges._