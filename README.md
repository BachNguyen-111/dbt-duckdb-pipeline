# Automated Job Postings Pipeline (v1)

![dbt Pipeline Diagram](img/dbt_pipeline.png)

A public **dbt** and **DuckDB** data pipeline. It ingests over 840,000 real-world tech job postings from Parquet files, cleans and transforms them into analytical models, and runs data quality tests on them. **GitHub Actions** then publishes the result as a live, queryable DuckDB warehouse.

> **Note:** This is **v1** of the pipeline. It runs locally with DuckDB and is automated with GitHub Actions. **v2** scales it into a cloud production star schema on **Databricks**.

## Skills & Features Demonstrated

| Feature | What I Built | Where to Look |
| :--- | :--- | :--- |
| **dbt Pipeline** | A staging view and 3 analytical mart tables, built with Jinja `ref()` and `source()` | [`analytics/models/`](analytics/models/) |
| **Data Tests** | Schema tests (`not_null`, `unique`) enforced during `dbt build` | [`analytics/models/schema.yml`](analytics/models/schema.yml) |
| **Hosted dbt Docs** | Data catalog and interactive lineage graph, rebuilt by CI and deployed to GitHub Pages | [Live Docs Site](https://bachnguyen-111.github.io/dbt-duckdb-pipeline/) |
| **CI/CD Automation** | GitHub Actions workflow that rebuilds and tests the warehouse on every push and weekly | [`.github/workflows/dbt_build.yml`](.github/workflows/dbt_build.yml) |
| **Environment Separation** | Separate `dev` (1 thread, `dev.duckdb`) and `prod` (4 threads, `prod.duckdb`) targets; CI always builds `prod` | [`ci/profiles.yml`](ci/profiles.yml) |
| **Published Warehouse** | The `prod.duckdb` file, published to GitHub Releases after every successful build | [Releases](https://github.com/BachNguyen-111/dbt-duckdb-pipeline/releases/tag/warehouse) |

## Pipeline Overview

The raw monthly Parquet files are downloaded from GitHub Releases. A staging view cleans them, and downstream analytical tables aggregate the cleaned data.

![dbt Lineage DAG](img/dag_pipeline.png)

| Model | Materialization | Description |
| :--- | :--- | :--- |
| `job_postings` | View | Cleaned postings. Drops rows where the scrape returned an error (~692K rows kept). |
| `jobs_per_month` | Table | Posting counts by month and search role |
| `top_locations` | Table | Top 10 job locations by posting volume |
| `monthly_summary` | Table | Total postings, remote postings, and remote share (%) per month |

### Core dbt Implementation
* **Declared sources:** The external Parquet files are declared in `sources.yml` and referenced with `{{ source('raw', 'job_postings') }}`. DuckDB reads them in place, with no load step.
* **Model dependencies:** The downstream models (`jobs_per_month`, `top_locations`, `monthly_summary`) use `{{ ref() }}`, so dbt builds them in the right order, even with multiple threads.
* **Materializations:** `dbt_project.yml` sets every model to build as a **table** for fast querying. The cleaning layer (`job_postings`) overrides this and builds as a **view**, so the full dataset isn't stored twice.
* **Tests & documentation:** `persist_docs` writes the model and column descriptions into DuckDB as table and column comments. If an upstream test fails, `dbt build` skips the models that depend on it.

## Production Automation (GitHub Actions)

[`.github/workflows/dbt_build.yml`](.github/workflows/dbt_build.yml) runs the whole pipeline in the cloud.

* **Triggers:** every `push` to `master`, a weekly schedule (Mondays at 06:17 UTC), or a manual run with `workflow_dispatch`.
* **Steps:**
  1. Start an Ubuntu runner and restore the exact Python environment with `uv sync`.
  2. Download the 12 monthly raw Parquet files with `scripts/download_data.py`.
  3. Run `dbt build --profiles-dir ../ci` against the 4-thread `prod` target.
  4. Publish the tested `prod.duckdb` file to the `warehouse` GitHub Release, replacing the previous build.
  5. Run `dbt docs generate` and deploy the docs site to [GitHub Pages](https://bachnguyen-111.github.io/dbt-duckdb-pipeline/).

## Query the Live Warehouse Yourself

The production database is published to GitHub Releases, so you can attach it and query it from DuckDB without cloning this repo:

```sql
-- start the DuckDB CLI with: duckdb
INSTALL httpfs;
LOAD httpfs;

ATTACH 'https://github.com/BachNguyen-111/dbt-duckdb-pipeline/releases/download/warehouse/prod.duckdb' AS jobs (READ_ONLY);
USE jobs;

SHOW TABLES;
SELECT * FROM monthly_summary;
```

## Running It Locally

To build the pipeline on your own machine, you need [uv](https://docs.astral.sh/uv/).

```bash
# 1. Restore the Python environment
uv sync

# 2. Download the raw Parquet dataset into data/raw/
uv run python scripts/download_data.py

# 3. Build and test the whole dbt pipeline (prod target)
cd analytics
uv run dbt build --profiles-dir ../ci

# 4. (Optional) Generate the docs and open them locally
uv run dbt docs generate --profiles-dir ../ci
uv run dbt docs serve --profiles-dir ../ci
```

## Acknowledgements

The dataset and download script come from Luke Barousse's [dbt Analytics Engineering course](https://github.com/lukebarousse/dbt_Analytics_Engineering_Course).
