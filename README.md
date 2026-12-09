# Hospital Readmissions & Post-Discharge Care Transitions Analytics

![Power BI](https://img.shields.io/badge/Power%20BI-Desktop-F2C811?style=for-the-badge&logo=powerbi&logoColor=black)
![SQL Server](https://img.shields.io/badge/MSSQL-Data%20Warehouse-CC2927?style=for-the-badge&logo=microsoftsqlserver&logoColor=white)
![DAX](https://img.shields.io/badge/DAX-Semantic%20Layer-0F766E?style=for-the-badge)
![Python](https://img.shields.io/badge/Python-CMS%20Data%20Pipeline-3776AB?style=for-the-badge&logo=python&logoColor=white)
![Domain](https://img.shields.io/badge/Domain-US%20Healthcare%20Payer%20(CM%20%26%20UM)-1B365D?style=for-the-badge)

An end-to-end **Healthcare Business Analysis & Power BI** portfolio project built on official **Centers for Medicare & Medicaid Services (CMS)** public hospital datasets. This project bridges regulatory quality reporting with operational **Care Management (CM)** and **Utilization Management (UM)** workflows—combining a formal Business Requirements Document (BRD), an MSSQL Star Schema data warehouse, an interactive 4-page Power BI dashboard with What-If ROI simulation, and an 18-case UAT sign-off matrix.

---

## Business Problem

Avoidable 30-day hospital readmissions represent one of the highest preventable cost drivers for US healthcare payers and Medicare Advantage plans, directly impacting **Medical Loss Ratio (MLR)** and **CMS Star Ratings**. Under the federal **Hospital Readmissions Reduction Program (HRRP)**, hospitals with an Excess Readmission Ratio (`ERR`) greater than `1.0000` across six target clinical conditions face Medicare reimbursement penalties.

Care Management and Utilization Management teams need a unified analytics solution to:
1. **Benchmark Network Risk:** Identify hospitals, states, ownership groups, and clinical conditions driving excess 30-day readmissions.
2. **Surface Dual-Risk Outliers:** Cross-compare 30-day inpatient readmission ratios (`ERR`) against **Excess Days in Acute Care (`EDAC`)** to catch facilities with high emergency department and observation return visits.
3. **Standardize Post-Discharge Outreach:** Stratify facilities into actionable Transition of Care Management (TCM) priority tiers (24-hour vs. 48-hour RN follow-up SLAs).
4. **Simulate Financial ROI & Staffing:** Forecast gross medical cost avoidance and monthly Care Manager RN FTE requirements under adjustable clinical thresholds.

---

## Dashboard Preview


| Page 1 — Executive Network Overview | Page 2 — Facility Outliers & EDAC Comparison |
| :---: | :---: |
| ![Executive Network Overview](assets/page1_executive_overview.png) | ![Facility Outliers and EDAC](assets/page2_outliers_edac.png) |
| **Audience:** VP of Population Health<br>State-level risk map, 6-condition ERR benchmark (`1.00` cutoff line), and CMS Star Rating correlation. | **Audience:** Utilization Management Director<br>Four-quadrant ERR vs. EDAC scatter plot, ownership tier breakdown, and drill-through watchlist table. |

| Page 3 — TCM ROI & Caseload Simulator | Page 4 — Facility Clinical Profile (Drill-Through) |
| :---: | :---: |
| ![TCM ROI Simulator](assets/page3_roi_simulator.png) | ![Facility Clinical Profile](assets/page4_facility_profile.png) |
| **Audience:** Care Management Director<br>What-If sliders for ERR cutoff, reduction %, unit cost, and RN capacity driving live savings and FTE sizing. | **Audience:** Care Manager (RN)<br>Hidden single-hospital profile showing all 6 HRRP conditions, CMS footnotes, Star Rating, and EDAC detail. |

---

## Real-World Data Sources (CMS Provider Data Catalog)

All schemas, SQL transformations, Power Query scripts, and UAT baselines align with official CMS public datasets (HIPAA Safe Harbor compliant—zero PHI/PII):

| Dataset | CMS ID | Granularity (1 Row =) | Source Link |
| :--- | :--- | :--- | :--- |
| **Hospital Readmissions Reduction Program (HRRP)** | `9n3s-kdb3` | Facility × HRRP Condition Measure | [CMS HRRP Dataset](https://data.cms.gov/provider-data/dataset/9n3s-kdb3) |
| **Unplanned Hospital Visits - Hospital** | `632h-zaca` | Facility × Visit / EDAC Measure | [CMS Unplanned Visits](https://data.cms.gov/provider-data/dataset/632h-zaca) |
| **Hospital General Information** | `xubh-q36u` | 1 Medicare-Registered Facility | [CMS General Info](https://data.cms.gov/provider-data/dataset/xubh-q36u) |

---

## Data Architecture & Star Schema

The semantic layer enforces a strict **Star Schema** with **single-direction `1:*` relationships**—no bi-directional filters and no direct fact-to-fact joins.

![Star Schema ERD](assets/star_schema_erd.png)

### Key Data Hygiene & Modeling Decisions
* **Leading-Zero Key Preservation:** CMS Certification Numbers (`Facility_ID`, e.g., `010001`) are strictly typed as `CHAR(6)` / Text across SQL staging, data warehouse, and Power Query so joins never silently break.
* **CMS Suppression Integrity:** Non-numeric suppression tokens (`"N/A"`, `"Not Available"`, `"Too Few to Report"`) are converted to true `NULL`s rather than coerced to `0.00`, while retaining `Footnote_Code` for clinical auditability.
* **Conformed Cross-Program Linking:** `Dim_Measure` maps shared `Condition_Group` keys (`AMI`, `HF`, `PN`, `COPD`, `CABG`, `HIP-KNEE`) so HRRP readmission ratios and EDAC acute return days align cleanly on the same visual.
* **Normalized Text & Star Grouping:** ALL-CAPS facility names and cities are formatted to Title Case; missing CMS Star Ratings are explicitly grouped as `"Unrated"` instead of `(Blank)`.

---

## Core Business Logic & DAX Highlights

| Business Rule / KPI | Implementation Logic |
| :--- | :--- |
| **Penalty Exposure Flag** | Strictly `Excess_Readmission_Ratio > 1.0000` (an exact `1.0000` evaluates as non-penalized). |
| **Outreach Priority Tier** | `ERR >= 1.10` → **Tier 1 - Critical (24h RN Call)**<br>`1.00 < ERR < 1.10` → **Tier 2 - High (48h TCM Outreach)**<br>`ERR <= 1.00` → **Tier 3 - Standard Monitoring**<br>`ERR IS NULL` → **Insufficient Volume** |
| **Est. Avoidable Readmissions** | `((Predicted_Rate - Expected_Rate) / 100.0) * Discharges` strictly where `Predicted_Rate > Expected_Rate`. |
| **TCM ROI & Staffing Simulator** | Driven by 4 What-If parameters: `ERR Trigger Threshold` (`1.00–1.15`), `Target Reduction %` (`0–35%`), `Avg Readmission Cost` (`$10k–$25k`, default `$15,200`), and `Monthly Cases per RN` (`20–60`, default `35`). |

```dax
// Sample DAX — Estimated Excess (Avoidable) Readmissions
Est Excess Readmissions =
SUMX (
    FILTER (
        Fact_HRRP_Readmissions,
        NOT ISBLANK ( Fact_HRRP_Readmissions[Number_of_Discharges] )
            && Fact_HRRP_Readmissions[Predicted_Readmission_Rate] > Fact_HRRP_Readmissions[Expected_Readmission_Rate]
    ),
    ( Fact_HRRP_Readmissions[Predicted_Readmission_Rate] - Fact_HRRP_Readmissions[Expected_Readmission_Rate] )
        / 100.0
        * Fact_HRRP_Readmissions[Number_of_Discharges]
)
```

---

## Business Analyst Lifecycle Deliverables

Beyond the Power BI visuals, this repository documents the full BA software delivery lifecycle:

* **Business Requirements Document (`docs/BRD_*.docx` & `.md`):** Executive summary, scope boundaries, 4 healthcare personas, `FR-01` through `FR-10`, NFRs, automated HL7 ADT A03 Care Management trigger rules (`RULE-TCM-01` to `03`), and stakeholder sign-off criteria.
* **Data Dictionary & ERD (`docs/Data_Dictionary.md`, `data_model/star_schema.dbml`):** Field-level source-to-target mappings and ready-to-render `dbdiagram.io` DBML code.
* **MSSQL Validation & Reconciliation (`sql/04_data_profiling_and_uat_validation.sql`):** Six baseline profiling queries verifying zero orphan joins, exact boundary behavior (`ERR = 1.0000`), and `<= 0.01%` SQL-to-Power BI KPI parity.
* **UAT Test Case Matrix & RTM (`qa_uat/UAT_Test_Case_Matrix.xlsx`):** 3-tab Excel workbook with a formula-driven UAT Summary Dashboard, 18 test scenarios (covering leading zeros, Footnote 5 suppression, What-If zero resets, and performance benchmarks), and a Requirements Traceability Matrix.

---

## Repository Structure

```text
Hospital_Readmissions_Care_Transitions_Portfolio/
├── README.md                                                     # Project overview & documentation
├── assets/                                                       # Exported dashboard & ERD screenshots
│   ├── page1_executive_overview.png                              # dashboard page 1 photo
│   ├── page2_outliers_edac.png                                   # dashboard page 2 photo
│   ├── page3_roi_simulator.png                                   # dashboard page 3 photo
│   ├── page4_facility_profile.png                                # dashboard page 4 photo
│   └── star_schema_erd.png                                       # ERD Screnshoots
├── data_model/
│   └── star_schema.dbml                                          # dbdiagram.io Entity-Relationship code
├── docs/
│   ├── BRD_Hospital_Readmissions_Care_Transitions.docx           # Executive Business Requirements Document
│   ├── BRD_Hospital_Readmissions_Care_Transitions.md             # Markdown BRD
│   ├── Data_Dictionary.md                                        # Source-to-target column mapping
│   ├── PowerBI_Dashboard_Design_Spec.md                          # 4-page layout & visual specification
│   └── PowerBI_Dashboard_Setup_Guide_Hospital_Readmissions.docx  # Illustrated step-by-step build playbook
├── sql/
│   ├── 01_staging_ddl.sql                                        # Raw NVARCHAR staging DDL
│   ├── 02_dw_star_schema_ddl.sql                                 # Star Schema DDL with keys & indexes
│   ├── 03_etl_transform_load.sql                                 # Cleaning, Title-Case & tiering ETL
│   └── 04_data_profiling_and_uat_validation.sql                  # UAT reconciliation baseline queries
├── powerbi/
│   ├── Hospital_Readmissions_Care_Transitions.pbix               # Completed Power BI report
│   ├── DAX_Measures.dax                                          # 21 organized DAX measures (5 folders)
│   ├── PowerQuery_M_Transformations.m                            # Direct-from-CSV Power Query M scripts
│   └── Healthcare_Payer_Theme.json                               # Clinical palette JSON theme
├── qa_uat/
│   └── UAT_Test_Case_Matrix.xlsx                                 # UAT Dashboard, 18 Test Cases & RTM
├──sample_data/
│    ├── sample_FY2026_HRRP_9n3s-kdb3.csv                          # Sample HRRP data (with UAT edge cases)
│    ├── sample_Hospital_General_Info_xubh-q36u.csv                # Sample Facility metadata
│    └── sample_Unplanned_Hospital_Visits_632h-zaca.csv            # Sample EDAC & Unplanned Visits data
└── scripts/
    └── download_cms_data.py                                      # Live CMS API CSV downloader

```

---

## How to Run Locally

### 1. Clone the Repository & Pull Data
```bash
git clone [https://github.com/](https://github.com/)<your-username>/hospital-readmissions-care-transitions-powerbi.git
cd hospital-readmissions-care-transitions-powerbi

# Optional: Download full live national CMS datasets (~85,000+ rows)
python scripts/download_cms_data.py --out ./live_data
```
*(To test immediately without downloading live files, use the preloaded CSVs in `sample_data/`, which include deliberate UAT edge cases such as leading-zero Facility ID `010001`, suppressed Critical Access Hospital `041301`, and exact boundary `ERR = 1.0000`.)*

### 2. Choose Your Ingestion Path
* **Option A — MSSQL Server Data Warehouse:** Create database `Healthcare_Readmissions_DW`, execute `sql/01_staging_ddl.sql` and `sql/02_dw_star_schema_ddl.sql`, bulk-load the CSVs into `stg.*`, run `sql/03_etl_transform_load.sql`, and connect Power BI Desktop to the five `dw.*` tables.
* **Option B — Direct CSV via Power Query (Zero Database Setup):** Open Power BI Desktop → **Transform Data**, create a Text parameter named `pDataFolderPath` pointing to your `sample_data` (or `live_data`) folder, and paste the queries from `powerbi/PowerQuery_M_Transformations.m`.

### 3. Build & Validate Power BI Report
1. Import `powerbi/Healthcare_Payer_Theme.json` via **View → Themes → Browse for themes**.
2. Create the 4 What-If Numeric Range parameters and paste all measures from `powerbi/DAX_Measures.dax` into a `_Measures` table.
3. Follow `docs/PowerBI_Dashboard_Setup_Guide_Hospital_Readmissions.docx` for exact page layouts and visual field mappings.
4. Reconcile totals against `sql/04_data_profiling_and_uat_validation.sql` and log sign-off results in `qa_uat/UAT_Test_Case_Matrix.xlsx`.

---

## Author

**Dayanand Jola Dinakar**  
*Business & Data Analyst | MS in Computer Science (AI Systems & ML Engineering) | MSc in Computing & IT Management*  
* **Email:** imdayanandjd@gmail.com  
* **LinkedIn:** [linkedin.com/in/dayanand_jd](https://www.linkedin.com/in/dayanandjd/)  
* **GitHub:** [github.com/Dayanand-JD](https://github.com/Dayanand-JD)