/*==============================================================================
  Script:  04_data_profiling_and_uat_validation.sql
  Purpose: Pre-BI data quality profiling and UAT reconciliation baseline queries.
           Compare these outputs directly against Power BI cards and tables.
==============================================================================*/

-- ============================================================================
-- CHECK 1: Referential Integrity & Leading-Zero Preservation (UAT-01)
-- Expected: Malformed_IDs = 0, Orphan_Facility_Rows = 0
-- ============================================================================
SELECT
    COUNT(*) AS Total_HRRP_Staged_Rows,
    SUM(CASE WHEN LEN(LTRIM(RTRIM(h.Facility_ID))) <> 6 THEN 1 ELSE 0 END) AS Malformed_IDs,
    SUM(CASE WHEN f.Facility_ID IS NULL THEN 1 ELSE 0 END)                 AS Orphan_Facility_Rows
FROM stg.HRRP_Readmissions h
LEFT JOIN dw.Dim_Facility f
    ON RIGHT('000000' + LTRIM(RTRIM(h.Facility_ID)), 6) = f.Facility_ID;

-- ============================================================================
-- CHECK 2: Suppressed / Non-Numeric Footnote Audit (UAT-02)
-- Confirms NULLs are preserved rather than coerced to 0.0000
-- ============================================================================
SELECT
    Outreach_Priority_Tier,
    COUNT(*) AS Measure_Rows,
    COUNT(Excess_Readmission_Ratio) AS NonNull_ERR_Rows,
    MIN(Excess_Readmission_Ratio)   AS Min_ERR,
    MAX(Excess_Readmission_Ratio)   AS Max_ERR
FROM dw.Fact_HRRP_Readmissions
GROUP BY Outreach_Priority_Tier
ORDER BY Outreach_Priority_Tier;

-- ============================================================================
-- CHECK 3: Exact Boundary Verification (ERR = 1.0000 MUST NOT be penalized) (UAT-03)
-- Expected: Zero rows where ERR = 1.0000 AND Penalty_Exposure_Flag = 1
-- ============================================================================
SELECT
    Facility_ID,
    Measure_Code,
    Excess_Readmission_Ratio,
    Penalty_Exposure_Flag,
    Outreach_Priority_Tier
FROM dw.Fact_HRRP_Readmissions
WHERE Excess_Readmission_Ratio = 1.0000;

-- ============================================================================
-- CHECK 4: Condition-Level Rollup Reconciliation vs. Power BI Page 1 (UAT-04)
-- ============================================================================
SELECT
    m.Measure_Short_Name                                    AS Condition,
    COUNT(*)                                                AS Total_Rows,
    COUNT(f.Excess_Readmission_Ratio)                       AS Evaluated_Rows,
    SUM(CAST(f.Penalty_Exposure_Flag AS INT))               AS Penalized_Rows,
    CAST(AVG(f.Excess_Readmission_Ratio) AS DECIMAL(10,4))  AS Avg_ERR,
    SUM(f.Number_of_Discharges)                             AS Total_Discharges,
    CAST(SUM(f.Est_Excess_Readmissions) AS DECIMAL(10,1))   AS Est_Excess_Readmissions
FROM dw.Fact_HRRP_Readmissions f
INNER JOIN dw.Dim_Measure m ON f.Measure_Code = m.Measure_Code
GROUP BY m.Measure_Short_Name
ORDER BY Avg_ERR DESC;

-- ============================================================================
-- CHECK 5: Executive Network KPI Reconciliation (Page 1 Top Cards)
-- ============================================================================
SELECT
    COUNT(DISTINCT CASE WHEN Excess_Readmission_Ratio IS NOT NULL THEN Facility_ID END) AS Evaluated_Facilities,
    COUNT(DISTINCT CASE WHEN Excess_Readmission_Ratio > 1.0000    THEN Facility_ID END) AS Penalized_Facilities,
    CAST(
        100.0 * COUNT(DISTINCT CASE WHEN Excess_Readmission_Ratio > 1.0000 THEN Facility_ID END)
        / NULLIF(COUNT(DISTINCT CASE WHEN Excess_Readmission_Ratio IS NOT NULL THEN Facility_ID END), 0)
    AS DECIMAL(5,2)) AS Pct_Facilities_At_Risk,
    CAST(AVG(Excess_Readmission_Ratio) AS DECIMAL(10,4)) AS Network_Avg_ERR,
    CAST(SUM(Est_Excess_Readmissions)  AS DECIMAL(10,1)) AS Total_Est_Excess_Readmissions
FROM dw.Fact_HRRP_Readmissions;

-- ============================================================================
-- CHECK 6: Combined HRRP ERR vs. EDAC Outlier Watchlist (Page 2 Scatter Plot)
-- ============================================================================
SELECT
    fac.Facility_ID,
    fac.Facility_Name,
    fac.State_Code,
    m_hrrp.Condition_Group,
    h.Number_of_Discharges,
    h.Excess_Readmission_Ratio AS HRRP_ERR,
    h.Outreach_Priority_Tier,
    u.Score                    AS EDAC_Return_Days_Per_100,
    u.Compared_To_National     AS EDAC_National_Benchmark
FROM dw.Fact_HRRP_Readmissions h
INNER JOIN dw.Dim_Facility fac   ON h.Facility_ID = fac.Facility_ID
INNER JOIN dw.Dim_Measure m_hrrp ON h.Measure_Code = m_hrrp.Measure_Code
LEFT JOIN (
    SELECT uv.Facility_ID, dm.Condition_Group, uv.Score, uv.Compared_To_National
    FROM dw.Fact_Unplanned_Visits uv
    INNER JOIN dw.Dim_Measure dm ON uv.Measure_Code = dm.Measure_Code
    WHERE dm.Program_Type = 'EDAC'
) u
    ON h.Facility_ID = u.Facility_ID
   AND m_hrrp.Condition_Group = u.Condition_Group
WHERE h.Excess_Readmission_Ratio > 1.0000
ORDER BY h.Excess_Readmission_Ratio DESC, u.Score DESC;
