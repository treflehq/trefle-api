# Roadmap

Where Trefle is going, in order of priority. Each line points to the issue that
carries the work; the issue is the source of truth for its status.

## 1. A stable, up-to-date, quality codebase

CI (RSpec, RuboCop, Brakeman) stays green on `master`, and dependency
advisories are fixed as they come: the weekly dependency audit is the signal.

- Pagination can skip or repeat rows on the default sort: #374
- `filter[x]=null` silently returns nothing: #353
- `filter` and `filter_not` accept different keys: #282
- Hybrid rank refused for the species of a nothogenus: #425
- Finish decoupling the public app from the private data pipeline: #223
- Attach the OpenAPI spec to GitHub releases: #221
- Move off the aging single-node cluster: #249

## 2. Corrected and complete data

Goal: every species field filled from a cited source, with the completion
ratio (`species.completion_ratio`) rising towards 100 %.

- Run the data-quality checks that exist but never run: #360
- Normalise scientific names: #361
- Measure and close the taxonomic coverage gap: #359
- Edibility and toxicity: make the fields honest, then fill them: #350
  (#351, #352, #354, #355, #356, #357, #358)
- Shade tolerance and the TRY ecological indices: #378, #373
- Help visitors find a species worth correcting: #341
- Let contributors suggest photos: #53

## 3. Sustainable funding for the servers

Goal: regular sponsorship that covers hosting over time.

- Channels today: [GitHub Sponsors](https://github.com/sponsors/treflehq) and
  [trefle.io/donate](https://trefle.io/donate).
- Make the data easy to cite, so the institutions that use it credit it: #319
  (citation in API responses), #322 (Zenodo DOI)
- Make attribution enforceable for heavy consumers: #479, #480, #481
- Publish a fresh, documented data dump: #287
- Missing: sponsor tiers and how sponsors are shown on the site have no issue
  yet.

## Later

Useful, not scheduled: hardiness zone (#218), full taxonomy in species payloads
(#219), partial-match filter (#220), official API clients (#224), an MCP server
(#225).

## Waiting for a decision

- Should accounts confirm their email? #286
