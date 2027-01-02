# NHS Prescribing Costs: Spend & Generic Savings

An end-to-end analytics project on NHS England primary care prescribing. It covers **£21.69bn of spend over 24 months (Nov 2024 to Oct 2026)** and identifies a **realistic £97m a year** that could be saved by prescribing generic medicines instead of more expensive branded equivalents.

**Pipeline:** NHSBSA Open Data API → Python → BigQuery → dbt → Power BI

![Spending overview](images/page1_spending.png)
![Savings opportunities](images/page2_savings.png)

The full report is in [`powerbi/`](powerbi/) as a PDF, plus the `.pbix` file for Power BI Desktop. Public web publishing is disabled on my university tenant, so the report is shared as files.

---

## Key findings

| Metric | Value |
|---|---|
| Total prescribing spend (Nov 2024 to Oct 2026) | **£21.69bn** |
| Items prescribed | **2.56bn** |
| Average cost per item | **£8.48** |
| Latest month (Oct 2026) | **£1.10bn** across 114.8m items |
| Potential saving from generic switching (12 months) | **£141.0m** |
| Realistic saving, excluding medicines that need clinical review | **£97.3m** |

- **Endocrine, Central Nervous System, Respiratory and Cardiovascular** medicines account for the largest share of spend.
- Monthly spend moves with the number of working days in each month, but rises overall to about £1.1bn by October 2026.
- **Central Nervous System medicines hold £67m of the £141m potential saving.** Much of that comes from epilepsy medicines (Lamictal, Keppra), where switching brands is clinically sensitive.
- Top realistic opportunities include **Utrogestan 100mg (£5.7m)**, **Forxiga 10mg (£5.0m)**, **Dymista nasal spray (£5.0m)** and **Circadin 2mg MR (£3.7m)**.

### How the savings figure was refined

| Step | Saving | Why it changed |
|---|---|---|
| Raw calculation | £351.7m | Every branded product matched to a cheaper generic |
| Remove placeholder generics | **£141.0m** | Some "generics" were placeholder entries (e.g. *Generic Trimbow*, *Generic Trelegy*, *Generic Creon*) with no real generic price. They were inflating the total. |
| Exclude epilepsy medicines (BNF 4.8) | **£97.3m** | Antiepileptic brand switching can affect seizure control, so these are flagged `needs_clinical_review` rather than counted as easy wins |

I treat **£97m as the headline figure**, and it's likely still an upper bound (see Limitations).

---

## Pipeline

```
NHSBSA Open Data Portal (CKAN API, ~17m rows/month)
        │  Python: server-side SQL aggregation, retries
        ▼
CSV extracts  ──►  BigQuery (dataset: nhs_raw, EU)
                          │  dbt
                          ▼
              staging views  ──►  mart tables (dataset: dbt_nhs)
                                        │
                                        ▼
                               Power BI report (2 pages, DAX measures)
```

### 1. Extract (Python, Colab)
- Source: **English Prescribing Dataset (EPD) with SNOMED codes**, NHS Business Services Authority.
- Each month has about 17 million rows, so aggregation runs **on the server** through the CKAN `datastore_search_sql` endpoint rather than downloading raw files.
- Two extracts:
  - `epd_monthly`: spend, items and net ingredient cost by month × region × ICB × BNF chapter, Nov 2024 to Oct 2026 (**19,869 rows**)
  - `epd_products`: England-level totals by medicine presentation, Nov 2025 to Oct 2026 (**256,270 rows**)

### 2. Load (BigQuery)
The CSVs are loaded into the `nhs_raw` dataset.

### 3. Transform (dbt)

| Model | Type | Purpose |
|---|---|---|
| `stg_epd_monthly` | view | Standardises dates, splits BNF chapter code/name, flags unidentified ICBs |
| `stg_epd_products` | view | Flags generics and builds each brand's matching generic BNF code |
| `mart_monthly_spend` | table | Monthly spend with cost per item |
| `mart_generic_savings` | table | Brand vs generic unit cost, potential saving, clinical-review flag |

**Generic matching logic.** BNF presentation codes are 15 characters. Characters 10–11 are `AA` for a generic. A brand's equivalent generic code is:

```
first 9 characters + 'AA' + characters 14–15 + characters 14–15
```

**Saving per branded product:**

```
max((brand unit cost − generic unit cost) × brand quantity, 0)
```

### 4. Report (Power BI)
- **Page 1, Spending overview:** KPI cards, monthly trend, spend by BNF chapter and by NHS region, with month and region slicers.
- **Page 2, Savings opportunities:** potential vs realistic saving, top branded medicines table, saving by BNF chapter, clinical-review slicer.
- DAX measures:

```DAX
Total Spend = SUM(monthly_spend[actual_cost])
Total Items = SUM(monthly_spend[items])
Cost per Item = DIVIDE([Total Spend], [Total Items])
Potential Saving = SUM(generic_savings[potential_saving])
Realistic Saving = CALCULATE([Potential Saving], generic_savings[needs_clinical_review] = FALSE())
```

`Cost per Item` is a measure rather than a summed column. Adding up per-row costs gives a meaningless number, but dividing the totals stays correct under any filter.

---

## Data quality issues found and fixed

1. **March 2025 numbers stored as text.** The API returned an error when aggregating that month because the numeric fields were stored as text. Fixed with `CAST(... AS NUMERIC)` in the extraction query.
2. **Inconsistent date format.** `YEAR_MONTH` appears as both `YYYYMM` and `YYYY-MM` across months. Standardised in staging with `PARSE_DATE('%Y%m', REPLACE(YEAR_MONTH, '-', ''))`.
3. **ICB mergers in April 2026.** Integrated Care Boards merged partway through the period, so there are **36 ICBs plus an UNIDENTIFIED group** rather than the 42 often quoted, and rows per month drop from about 865 to about 740. Long-run trends therefore use the **7 NHS regions**, which stay stable.
4. **Placeholder generic entries.** Some products named *Generic …* are placeholders with no real generic price. They inflated the savings from £141m to £351.7m and are excluded in the savings mart.
5. **A misleading chart default.** Power BI first grouped the trend by year. 2024 only contains 2 months, which made spend look as if it jumped fourfold. The chart was switched to a monthly axis.

---

## Limitations

- **Some brand prescribing is deliberate.** Modified-release products (e.g. Concerta XL), inhaler devices and some hormone treatments are often prescribed by brand for clinical or consistency reasons. The realistic saving is still an upper bound.
- **Primary care only.** The EPD covers prescriptions dispensed in the community in England, not hospital medicines.
- **Annual average prices.** Unit costs are averaged over 12 months, so drug tariff changes, shortages and price concessions within the year aren't modelled.
- **England-level product view.** Savings are national and not broken down by ICB or practice.
- **Actual cost vs list price.** Spend uses `ACTUAL_COST` (after discounts), so figures differ slightly from net ingredient cost (NIC) reporting.

---

## Repository structure

```
nhs_prescribing_costs/
├── notebooks/
│   └── 01_fetch_epd.ipynb      # API extraction (Colab)
├── nhs_prescribing/            # dbt project
│   ├── dbt_project.yml
│   └── models/
│       ├── staging/            # sources.yml, stg_epd_monthly, stg_epd_products
│       └── marts/              # mart_monthly_spend, mart_generic_savings
├── powerbi/                    # report PDF and .pbix
├── images/                     # report screenshots
└── README.md
```

`data/` isn't on GitHub (see `.gitignore`). You can regenerate it with the notebook.

---

## How to reproduce

1. **Extract:** run `notebooks/01_fetch_epd.ipynb` in Google Colab to download the two CSVs.
2. **Load:** in BigQuery, create a dataset `nhs_raw` (location EU) and upload the CSVs as tables `epd_monthly` and `epd_products`.
3. **Transform:**
   ```bash
   python -m venv .venv && source .venv/bin/activate
   pip install dbt-bigquery
   cd nhs_prescribing
   dbt debug      # check the BigQuery connection (profiles.yml: oauth, location EU)
   dbt build      # builds staging views and mart tables in dbt_nhs
   ```
   Update the `database` in `models/staging/sources.yml` to your own GCP project ID.
4. **Report:** export the two mart tables to Excel and connect Power BI, or open the `.pbix` in Power BI Desktop.

---

## Tools

Python (requests, pandas) · Google BigQuery · dbt · SQL · Power BI / DAX · Git & GitHub

**Data source:** [NHSBSA Open Data Portal, English Prescribing Dataset](https://opendata.nhsbsa.net/), contains public sector information licensed under the Open Government Licence v3.0.

---

*Built by Ena Otuokon · [LinkedIn](https://www.linkedin.com/in/ena-otuokon-345b7a1b6)*
