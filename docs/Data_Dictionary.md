# Data Dictionary — Hospital Readmissions & Care Transitions Star Schema

## 1. Source-to-Target Mapping Summary

| Target Table | Source CMS Dataset | Refresh Cadence | Grain |
| :--- | :--- | :--- | :--- |
| `dw.Dim_Geography` | Static US Census Reference | Static | 1 Row = US State / Territory |
| `dw.Dim_Measure` | Static Conformed CMS Lookup | Annual | 1 Row = CMS Measure Code |
| `dw.Dim_Facility` | `xubh-q36u` (Hospital General Info) | Quarterly | 1 Row = Medicare Facility (CCN) |
| `dw.Fact_HRRP_Readmissions` | `9n3s-kdb3` (HRRP) | Annual (FY Cycle) | 1 Row = Facility × HRRP Condition × Period |
| `dw.Fact_Unplanned_Visits` | `632h-zaca` (Unplanned Visits) | Annual / Quarterly | 1 Row = Facility × Visit/EDAC Measure × Period |

---

## 2. Detailed Table Specifications

### `dw.Dim_Facility`
| Column Name | Data Type | Source Column | Transformation / Business Rule |
| :--- | :--- | :--- | :--- |
| `Facility_ID` | `CHAR(6)` (PK) | `Facility ID` | Left-padded to 6 chars (`'000000'`); never cast to integer. |
| `Facility_Name` | `VARCHAR(150)` | `Facility Name` | Trimmed and converted from ALL CAPS to Title Case. |
| `State_Code` | `CHAR(2)` (FK) | `State` | Uppercase 2-letter postal code linked to `Dim_Geography`. |
| `Hospital_Ownership` | `VARCHAR(100)` | `Hospital Ownership` | Preserved verbatim (e.g., *Voluntary non-profit - Private*, *Proprietary*). |
| `Emergency_Services_Flag` | `BIT` | `Emergency Services` | `'Yes'` → `1`, `'No'` → `0`, else `NULL`. |
| `Overall_Star_Rating` | `TINYINT` | `Hospital overall rating` | Integer `1`–`5`; `'Not Available'` mapped to `NULL`. |
| `Star_Rating_Group` | `VARCHAR(20)` | Derived | `'1 Star'` through `'5 Stars'`, or `'Unrated'` when `NULL`. |

### `dw.Fact_HRRP_Readmissions`
| Column Name | Data Type | Source Column | Transformation / Business Rule |
| :--- | :--- | :--- | :--- |
| `Facility_ID` | `CHAR(6)` (FK) | `Facility ID` | 6-char text key joined to `Dim_Facility`. |
| `Measure_Code` | `VARCHAR(40)` (FK) | `Measure Name` | Joined to `Dim_Measure` (6 HRRP measures). |
| `Number_of_Discharges` | `INT` | `Number of Discharges` | `'N/A'` / `'Too Few to Report'` → `NULL`. |
| `Number_of_Readmissions` | `INT` | `Number of Readmissions` | `'Too Few to Report'` → `NULL`. |
| `Excess_Readmission_Ratio` | `DECIMAL(10,4)` | `Excess Readmission Ratio` | Predicted / Expected ratio; `NULL` when suppressed. |
| `Predicted_Readmission_Rate` | `DECIMAL(10,4)` | `Predicted Readmission Rate` | Risk-adjusted predicted 30-day readmission rate (%). |
| `Expected_Readmission_Rate` | `DECIMAL(10,4)` | `Expected Readmission Rate` | Risk-adjusted expected 30-day readmission rate (%). |
| `Est_Excess_Readmissions` | `DECIMAL(10,2)` | Derived | `((Predicted - Expected) / 100.0) * Discharges` if `Predicted > Expected`, else `0`. |
| `Penalty_Exposure_Flag` | `BIT` | Derived | `1` strictly when `ERR > 1.0000`; `0` when `ERR <= 1.0000` or `NULL`. |
| `Outreach_Priority_Tier` | `VARCHAR(40)` | Derived | `NULL` → Insufficient Volume; `>= 1.10` → Tier 1; `> 1.00` → Tier 2; `<= 1.00` → Tier 3. |
| `Footnote_Code` | `VARCHAR(20)` | `Footnote` | Retained verbatim (e.g., `1`, `5`, `19`) for compliance auditability. |

### `dw.Fact_Unplanned_Visits`
| Column Name | Data Type | Source Column | Transformation / Business Rule |
| :--- | :--- | :--- | :--- |
| `Facility_ID` | `CHAR(6)` (FK) | `Facility ID` | 6-char text key joined to `Dim_Facility`. |
| `Measure_Code` | `VARCHAR(40)` (FK) | `Measure ID` | Includes `EDAC_30_AMI`, `EDAC_30_HF`, `EDAC_30_PN`, `READM_30_*`, `OP_*`. |
| `Compared_To_National` | `VARCHAR(80)` | `Compared to National` | CMS benchmark bucket (e.g., *More Days Than Average per 100 Discharges*). |
| `Score` | `DECIMAL(10,2)` | `Score` | Excess acute return days per 100 discharges (EDAC) or risk-standardized rate. |
| `Lower_Estimate` / `Higher_Estimate` | `DECIMAL(10,2)` | Interval Columns | 95% confidence interval bounds used to evaluate statistical significance. |
