# Power BI Dashboard Design Specification (16:9 Canvas)

## 1. Visual Identity & Theme
- **Theme File:** Import `powerbi/Healthcare_Payer_Theme.json`
- **Canvas Size:** 1280 × 720 px (16:9), subtle cool gray background (`#F1F5F9`) with crisp white rounded cards (`#FFFFFF`, 6px radius, `#E2E8F0` border).
- **Color Semantics (Strict Healthcare Hierarchy):**
  - Primary Brand / Headers: Deep Clinical Navy (`#1B365D`)
  - Favorable / At or Below Expected (`ERR <= 1.00`): Muted Teal (`#0F766E`)
  - Tier 2 High Alert (`1.00 < ERR < 1.10`): Warm Amber (`#D97706`)
  - Tier 1 Critical Alert (`ERR >= 1.10`): Deep Crimson (`#B91C1C`)
  - Suppressed / Neutral Baseline: Slate Gray (`#94A3B8`)

---

## 2. Page-by-Page Blueprint

### Page 1 — Executive Network Overview (Audience: VP of Population Health)
- **Header Bar:** Title + `[Dynamic Network Subtitle]` card + Global Slicers (`Census_Region`, `State_Name`, `Condition_Group`, `Hospital_Ownership`, `Star_Rating_Group`).
- **Top KPI Row (5 Cards):**
  1. `Evaluated Facilities`
  2. `% Facilities at Risk` (formatted `0.0%`)
  3. `Avg ERR` (formatted `0.0000`, conditional color via `[ERR Conditional Color]`)
  4. `Est Excess Readmissions` (formatted `#,##0`)
  5. `Projected Payer Savings ($)` (formatted `$#,##0`)
- **Main Visual Grid:**
  - **Left (50%):** US Filled Map (`Dim_Geography[State_Name]`) shaded by `% Facilities at Risk` (teal-to-crimson diverging gradient).
  - **Top Right (50%):** Clustered Bar Chart — `Dim_Measure[Measure_Short_Name]` (filtered to `Program_Type = "HRRP"`) vs. `[Avg ERR]`, featuring a dashed vertical **Constant Reference Line at `1.0000`** labeled `"CMS Penalty Threshold"`.
  - **Bottom Right (50%):** Clustered Column Chart — `Dim_Facility[Star_Rating_Group]` vs. `[% Facilities at Risk]` with data labels.

### Page 2 — Facility Outliers & EDAC Comparison (Audience: Utilization Management Lead)
- **Top Left (55%):** **Scatter Plot** — Details: `Dim_Facility[Facility_Name]`; X-Axis: `[Avg ERR]`; Y-Axis: `[Avg EDAC Score]`; Bubble Size: `[Total Discharges]`; Legend: `[Outreach Priority Tier]`. Add reference lines at `X = 1.00` and `Y = 0.0` to form four clinical performance quadrants (Top-Right = Dual Readmission + EDAC High-Risk Outliers).
- **Top Right (45%):** Stacked Bar Chart — Count of Facilities by `Hospital_Ownership` broken down by `Outreach_Priority_Tier`.
- **Bottom (100%):** **Actionable Care-Transitions Watchlist Table** (`Facility_ID`, `Facility_Name`, `State_Code`, `Measure_Short_Name`, `Total Discharges`, `Avg ERR`, `Avg EDAC Score`, `Est Excess Readmissions`, `Overall_Star_Rating`, `Outreach Priority Tier`). Enable conditional background color on `Avg ERR` and configure right-click **Drill-Through** to Page 4.

### Page 3 — Transition-of-Care (TCM) ROI & Caseload Simulator (Audience: Care Management Director)
- **Left Control Panel (25% width, shaded `#E2E8F0` sidebar):**
  - What-If Slider 1: `ERR Trigger Threshold` (`1.00` to `1.15`, default `1.05`)
  - What-If Slider 2: `Target Readmission Reduction %` (`0%` to `35%`, default `15%`)
  - What-If Slider 3: `Avg Cost per Readmission ($)` (`$10,000` to `$25,000`, default `$15,200`)
  - What-If Slider 4: `Monthly Cases per Care Manager RN` (`20` to `60`, default `35`)
  - Slicer: `Condition_Group` (allow targeting Heart Failure & COPD first)
- **Right Canvas (75%):**
  - **KPI Strip:** `Triggered Facilities (Dynamic)`, `Projected Avoided Readmissions`, `Projected Payer Savings ($)`, `Est Monthly Care Manager FTEs Needed`.
  - **Center Visual:** Clustered Column / Waterfall Breakdown comparing `Baseline Readmission Exposure ($)`, `Projected Payer Savings ($)`, and `Post-Intervention Net Exposure ($)`.
  - **Bottom Visual:** Matrix showing `Condition_Group` × (`Triggered Facilities`, `Triggered Est Excess Readmissions`, `Projected Payer Savings ($)`, `Est Monthly Care Manager FTEs Needed`).

### Page 4 — Facility Clinical Profile (Hidden Drill-Through Page)
- **Drill-Through Field:** `Dim_Facility[Facility_ID]`
- **Content:** Back button, Hospital Profile Card (`Facility_Name`, `City`, `State_Code`, `Hospital_Type`, `Hospital_Ownership`, `Overall_Star_Rating`, `Emergency_Services_Flag`), Complete 6-Condition HRRP Table (showing exact `Predicted_Readmission_Rate`, `Expected_Readmission_Rate`, `ERR`, and `Footnote_Code`), and EDAC Benchmark Comparison Table.
