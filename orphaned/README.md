# Orphaned files

Files moved from the book repo (`aml4td/website`) on 2026-12-04, when the book switched to this repo's results. Nothing uses them; they are kept in case they are needed later.

| File | Book path | Replaced by |
|---|---|---|
| `forested_data.RData` | `RData/forested_data.RData` | `processed-data/forested_data.RData` |
| `forested_split_examples.RData` | `RData/forested_split_examples.RData` | `results/forested_split_examples.RData` (CatBoost gain now uses the cosine score) |
| `all_penalties.RData` | `RData/all_penalties.RData` | `results/forested_penalized.RData` (identical objects) |
| `forested_continuous_splits.R` | `R/forested_continuous_splits.R` | `R/demo-split-examples.R` |
| `forested_penalized.R` | `R/forested_penalized.R` | `R/demo-penalized.R` |

The scripts use the book's paths (e.g. `RData/forested_data.RData`) and won't run here as is.
