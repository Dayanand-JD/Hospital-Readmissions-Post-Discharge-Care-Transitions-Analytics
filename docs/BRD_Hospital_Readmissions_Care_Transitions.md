# Business Requirements Document (BRD)
**Project Title:** Hospital Readmissions & Post-Discharge Care Transitions Analytics Platform  
**Document Version:** 1.0  
**Status:** Final Baseline for Implementation & UAT  
**Domain:** US Healthcare Payer — Care Management (CM) & Utilization Management (UM)

---

## 1. Executive Summary
Avoidable 30-day hospital readmissions represent a major driver of preventable inpatient medical spend (Medical Loss Ratio) and Medicare Star Rating vulnerability for health plans. This document specifies the business objectives, stakeholder personas, data governance rules, functional requirements, and automated clinical workflow triggers required to deliver a **Hospital Readmissions & Post-Discharge Care Transitions Dashboard** powered by CMS public provider quality data.

## 2. Business Objectives & Success Metrics
1. **Facility Risk Visibility:** Benchmark 100% of Medicare-registered acute care facilities across six CMS Hospital Readmissions Reduction Program (HRRP) conditions (AMI, CABG, COPD, HF, Hip/Knee, Pneumonia) plus Excess Days in Acute Care (EDAC).
2. **Automated Post-Discharge Prioritization:** Stratify discharging hospitals into three actionable Care Management outreach tiers so clinical staff focus 24–48 hour Transition of Care Management (TCM) calls on the highest-risk discharges.
3. **Executive Financial Modeling:** Enable Care Management leadership to simulate payer cost avoidance and RN staffing requirements under adjustable ERR trigger thresholds and readmission reduction targets.
4. **Auditability & Data Parity:** Maintain <= `0.01%` variance between source SQL staging reconciliation queries and Power BI semantic layer KPIs.

## 3. Scope Definition
- **In Scope:** Ingestion and cleaning of CMS HRRP (`9n3s-kdb3`), Unplanned Hospital Visits/EDAC (`632h-zaca`), and Hospital General Information (`xubh-q36u`); MSSQL Star Schema; Power BI 3-page dashboard + drill-through profile; UAT test matrix.
- **Out of Scope (Phase 1):** Member-level PHI/claims ingestion, real-time HL7 ADT messaging broker setup (defined as integration specification only), and outpatient-only ambulatory surgery center contracting.

## 4. Target Stakeholders & User Personas

| Persona | Primary Responsibilities | Key Questions Answered by Solution |
| :--- | :--- | :--- |
| **VP of Population Health** | Network quality oversight, MLR management, Star Ratings strategy | Which states, hospital ownership groups, and conditions drive the highest readmission penalty exposure? |
| **Utilization Management (UM) Director** | Acute utilization review, provider network benchmarking, outlier audits | Which hospitals exhibit both elevated ERR (> 1.0) and excessive post-discharge ED/observation return days (EDAC)? |
| **Care Management (CM) Director** | TCM nurse staffing, outreach SLA governance, care plan ROI | If we trigger mandatory RN outreach for hospitals with ERR >= 1.05, how many nurse FTEs are required and what is the projected medical savings? |
| **Care Manager (RN)** | Post-discharge medication reconciliation, 7-day PCP scheduling | Which specific condition cohorts at a member's discharging hospital carry Tier 1 Critical readmission risk? |

## 5. Functional Requirements

| Req ID | Category | Requirement Specification | Priority |
| :--- | :--- | :--- | :--- |
| **FR-01** | Data Ingestion | The ETL pipeline shall ingest all three CMS CSV files while preserving leading zeros on 6-character `Facility_ID` keys (`VARCHAR/CHAR(6)`). | Must Have |
| **FR-02** | Data Hygiene | The system shall convert CMS suppression markers (`"N/A"`, `"Not Available"`, `"Too Few to Report"`) into true `NULL` values and retain the raw `Footnote_Code` column for audit review. | Must Have |
| **FR-03** | Penalty Flagging | The system shall classify a facility-condition record as `Penalty_Exposure_Flag = 1` strictly when `Excess_Readmission_Ratio > 1.0000`. A value equal to `1.0000` shall be classified as non-penalized (`0`). | Must Have |
| **FR-04** | Care-Transition Tiering | The system shall assign every facility-condition record an `Outreach_Priority_Tier`: `Tier 1 - Critical (24h RN Call)` if `ERR >= 1.1000`; `Tier 2 - High (48h TCM Outreach)` if `1.0000 < ERR < 1.1000`; `Tier 3 - Standard Monitoring` if `ERR <= 1.0000`; and `Insufficient Volume` if `ERR IS NULL`. | Must Have |
| **FR-05** | Clinical Rules Trigger Spec | For downstream Care Management platform integration, discharge events (ADT A03 feeds) for Heart Failure, AMI, or COPD members leaving a `Tier 1 - Critical` facility shall auto-open a Transition of Care episode with a 24-hour RN outreach SLA; `Tier 2 - High` discharges shall trigger a 48-hour outreach task. | Should Have |
| **FR-06** | Avoidable Volume Calculation | The semantic layer shall calculate `Est_Excess_Readmissions` as `((Predicted_Readmission_Rate - Expected_Readmission_Rate) / 100.0) * Number_of_Discharges` strictly where `Predicted > Expected` and discharge volume is non-null. | Must Have |
| **FR-07** | EDAC Integration | The dashboard shall support cross-comparing HRRP `ERR` against `EDAC` hospital return days per 100 discharges on a scatter plot by shared `Facility_ID` and conformed `Condition_Group` (`AMI`, `HF`, `PN`). | Must Have |
| **FR-08** | Interactive ROI Simulation | The dashboard shall provide What-If sliders for `ERR Trigger Threshold` (1.00–1.15), `Target Reduction %` (0%–35%), `Avg Readmission Cost` ($10k–$25k), and `Monthly RN Capacity` (20–60 cases) that dynamically recalculate savings and FTE demand. | Must Have |
| **FR-09** | Facility Drill-Through | Users shall be able to right-click any facility in the Watchlist Table to drill through to a single-hospital Clinical Profile page displaying all 6 HRRP conditions, Star Rating, and Footnote explanations. | Should Have |
| **FR-10** | Reconciliation & Audit | All aggregate Power BI metrics shall reconcile within `0.01%` of MSSQL UAT baseline validation queries (`04_data_profiling_and_uat_validation.sql`). | Must Have |

## 6. Non-Functional Requirements
- **NFR-01 (Model Performance):** Power BI must implement a strict Star Schema with single-direction `1:*` relationships (no bi-directional filters, no direct fact-to-fact joins). Page render times shall remain under 3 seconds across 85,000+ fact rows.
- **NFR-02 (Data Privacy):** Phase 1 uses publicly aggregated CMS facility datasets containing zero Protected Health Information (PHI) or Personally Identifiable Information (PII), ensuring full HIPAA Safe Harbor compliance.
- **NFR-03 (Maintainability):** All DAX formulas must reside in a centralized `_Measures` table with folder grouping and inline business comments.

## 7. Governance, Assumptions & Sign-Off Criteria
- **Assumption 1:** CMS HRRP 3-year rolling performance windows (`Start_Date` to `End_Date`) are annualized by dividing total discharges by `3` when estimating monthly RN staffing capacity.
- **Assumption 2:** Default average inpatient readmission cost is set to `$15,200` (aligned with HCUP/AHRQ Medicare all-cause readmission cost benchmarks) and remains user-configurable.
- **UAT Exit Criteria:** 100% of Critical and High priority test cases in `qa_uat/UAT_Test_Case_Matrix.xlsx` must achieve `Pass` status with zero unresolved Severity 1/2 defects.
