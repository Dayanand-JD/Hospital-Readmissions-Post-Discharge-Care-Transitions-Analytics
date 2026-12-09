/*==============================================================================
  Script:  03_etl_transform_load.sql
  Purpose: Seed conformed dimensions (Dim_Geography, Dim_Measure) and transform/
           load staged CMS CSV data into dw.Dim_Facility, dw.Fact_HRRP_Readmissions,
           and dw.Fact_Unplanned_Visits.
==============================================================================*/

SET NOCOUNT ON;
GO

-- Helper Scalar Function: Normalize ALL-CAPS text to Clean Title Case
CREATE OR ALTER FUNCTION dw.fn_ToTitleCase (@Input NVARCHAR(200))
RETURNS VARCHAR(200)
AS
BEGIN
    IF @Input IS NULL RETURN NULL;
    DECLARE @Index INT = 1,
            @Char  CHAR(1),
            @Prev  CHAR(1) = ' ',
            @Out   VARCHAR(200) = LOWER(LTRIM(RTRIM(@Input)));

    WHILE @Index <= LEN(@Out)
    BEGIN
        SET @Char = SUBSTRING(@Out, @Index, 1);
        IF @Prev IN (' ', '-', '/', '(')
            SET @Out = STUFF(@Out, @Index, 1, UPPER(@Char));
        SET @Prev = @Char;
        SET @Index += 1;
    END
    RETURN @Out;
END;
GO

-- ============================================================================
-- STEP 1: Seed Dim_Geography (50 States + DC + US Territories)
-- ============================================================================
MERGE dw.Dim_Geography AS T
USING (VALUES
    ('AL','Alabama','South','East South Central'),('AK','Alaska','West','Pacific'),
    ('AZ','Arizona','West','Mountain'),('AR','Arkansas','South','West South Central'),
    ('CA','California','West','Pacific'),('CO','Colorado','West','Mountain'),
    ('CT','Connecticut','Northeast','New England'),('DE','Delaware','South','South Atlantic'),
    ('DC','District of Columbia','South','South Atlantic'),('FL','Florida','South','South Atlantic'),
    ('GA','Georgia','South','South Atlantic'),('HI','Hawaii','West','Pacific'),
    ('ID','Idaho','West','Mountain'),('IL','Illinois','Midwest','East North Central'),
    ('IN','Indiana','Midwest','East North Central'),('IA','Iowa','Midwest','West North Central'),
    ('KS','Kansas','Midwest','West North Central'),('KY','Kentucky','South','East South Central'),
    ('LA','Louisiana','South','West South Central'),('ME','Maine','Northeast','New England'),
    ('MD','Maryland','South','South Atlantic'),('MA','Massachusetts','Northeast','New England'),
    ('MI','Michigan','Midwest','East North Central'),('MN','Minnesota','Midwest','West North Central'),
    ('MS','Mississippi','South','East South Central'),('MO','Missouri','Midwest','West North Central'),
    ('MT','Montana','West','Mountain'),('NE','Nebraska','Midwest','West North Central'),
    ('NV','Nevada','West','Mountain'),('NH','New Hampshire','Northeast','New England'),
    ('NJ','New Jersey','Northeast','Middle Atlantic'),('NM','New Mexico','West','Mountain'),
    ('NY','New York','Northeast','Middle Atlantic'),('NC','North Carolina','South','South Atlantic'),
    ('ND','North Dakota','Midwest','West North Central'),('OH','Ohio','Midwest','East North Central'),
    ('OK','Oklahoma','South','West South Central'),('OR','Oregon','West','Pacific'),
    ('PA','Pennsylvania','Northeast','Middle Atlantic'),('RI','Rhode Island','Northeast','New England'),
    ('SC','South Carolina','South','South Atlantic'),('SD','South Dakota','Midwest','West North Central'),
    ('TN','Tennessee','South','East South Central'),('TX','Texas','South','West South Central'),
    ('UT','Utah','West','Mountain'),('VT','Vermont','Northeast','New England'),
    ('VA','Virginia','South','South Atlantic'),('WA','Washington','West','Pacific'),
    ('WV','West Virginia','South','South Atlantic'),('WI','Wisconsin','Midwest','East North Central'),
    ('WY','Wyoming','West','Mountain'),('PR','Puerto Rico','Territory','US Territory'),
    ('VI','Virgin Islands','Territory','US Territory'),('GU','Guam','Territory','US Territory'),
    ('AS','American Samoa','Territory','US Territory'),('MP','Northern Mariana Islands','Territory','US Territory')
) AS S(State_Code, State_Name, Census_Region, Census_Division)
ON T.State_Code = S.State_Code
WHEN NOT MATCHED THEN
    INSERT (State_Code, State_Name, Census_Region, Census_Division)
    VALUES (S.State_Code, S.State_Name, S.Census_Region, S.Census_Division);
GO

-- ============================================================================
-- STEP 2: Seed Conformed Dim_Measure (HRRP + Unplanned Visits + EDAC)
-- ============================================================================
MERGE dw.Dim_Measure AS T
USING (VALUES
    ('READM-30-AMI-HRRP',      'Heart Attack (AMI)',     'HRRP 30-Day Acute Myocardial Infarction Readmission', 'HRRP', 'Cardiac',     'AMI',      24, 1),
    ('READM-30-CABG-HRRP',     'CABG Surgery',           'HRRP 30-Day Coronary Artery Bypass Graft Readmission','HRRP', 'Cardiac',     'CABG',     24, 1),
    ('READM-30-COPD-HRRP',     'COPD',                   'HRRP 30-Day Chronic Obstructive Pulmonary Disease',   'HRRP', 'Respiratory', 'COPD',     48, 1),
    ('READM-30-HF-HRRP',       'Heart Failure (HF)',     'HRRP 30-Day Heart Failure Readmission',               'HRRP', 'Cardiac',     'HF',       24, 1),
    ('READM-30-HIP-KNEE-HRRP', 'Hip/Knee Replacement',   'HRRP 30-Day Elective Primary THA/TKA Readmission',    'HRRP', 'Orthopedic',  'HIP-KNEE', 72, 1),
    ('READM-30-PN-HRRP',       'Pneumonia (PN)',         'HRRP 30-Day Pneumonia Readmission',                   'HRRP', 'Respiratory', 'PN',       48, 1),
    ('EDAC_30_AMI',            'EDAC - Heart Attack',    'Hospital Return Days for Heart Attack Patients',      'EDAC', 'Cardiac',     'AMI',      24, 0),
    ('EDAC_30_HF',             'EDAC - Heart Failure',   'Hospital Return Days for Heart Failure Patients',     'EDAC', 'Cardiac',     'HF',       24, 0),
    ('EDAC_30_PN',             'EDAC - Pneumonia',       'Hospital Return Days for Pneumonia Patients',         'EDAC', 'Respiratory', 'PN',       48, 0),
    ('READM_30_AMI',           'RSRR - Heart Attack',    'AMI 30-Day Unplanned Readmission Rate',               'Unplanned Readmission', 'Cardiac',     'AMI',      24, 0),
    ('READM_30_CABG',          'RSRR - CABG Surgery',    'CABG 30-Day Unplanned Readmission Rate',              'Unplanned Readmission', 'Cardiac',     'CABG',     24, 0),
    ('READM_30_COPD',          'RSRR - COPD',            'COPD 30-Day Unplanned Readmission Rate',              'Unplanned Readmission', 'Respiratory', 'COPD',     48, 0),
    ('READM_30_HF',            'RSRR - Heart Failure',   'Heart Failure 30-Day Unplanned Readmission Rate',     'Unplanned Readmission', 'Cardiac',     'HF',       24, 0),
    ('READM_30_HIP_KNEE',      'RSRR - Hip/Knee',        'Hip/Knee Replacement 30-Day Readmission Rate',        'Unplanned Readmission', 'Orthopedic',  'HIP-KNEE', 72, 0),
    ('READM_30_PN',            'RSRR - Pneumonia',       'Pneumonia 30-Day Unplanned Readmission Rate',         'Unplanned Readmission', 'Respiratory', 'PN',       48, 0),
    ('Hybrid_HWR',             'Hospital-Wide Readm',    'Hybrid Hospital-Wide All-Cause Readmission Measure',  'Unplanned Readmission', 'General',     'HWR',      48, 0),
    ('OP_32',                  'Outpatient Colonoscopy', 'Unplanned Visits After Colonoscopy (per 1,000)',      'Outpatient Visit',      'Outpatient',  'OP',       72, 0),
    ('OP_35_ADM',              'Chemo Inpatient Adm',    'Inpatient Admissions After Outpatient Chemotherapy',  'Outpatient Visit',      'Oncology',    'OP',       24, 0),
    ('OP_35_ED',               'Chemo ED Visits',        'ED Visits After Outpatient Chemotherapy',             'Outpatient Visit',      'Oncology',    'OP',       24, 0),
    ('OP_36',                  'Outpatient Surgery',     'Ratio of Unplanned Visits After Outpatient Surgery',  'Outpatient Visit',      'Outpatient',  'OP',       72, 0)
) AS S(Measure_Code, Measure_Short_Name, Measure_Full_Description, Program_Type, Clinical_Domain, Condition_Group, Default_Outreach_SLA_Hours, Is_HRRP_Penalty_Measure)
ON T.Measure_Code = S.Measure_Code
WHEN MATCHED THEN
    UPDATE SET Measure_Short_Name = S.Measure_Short_Name,
               Program_Type = S.Program_Type,
               Condition_Group = S.Condition_Group
WHEN NOT MATCHED THEN
    INSERT (Measure_Code, Measure_Short_Name, Measure_Full_Description, Program_Type, Clinical_Domain, Condition_Group, Default_Outreach_SLA_Hours, Is_HRRP_Penalty_Measure)
    VALUES (S.Measure_Code, S.Measure_Short_Name, S.Measure_Full_Description, S.Program_Type, S.Clinical_Domain, S.Condition_Group, S.Default_Outreach_SLA_Hours, S.Is_HRRP_Penalty_Measure);
GO

-- ============================================================================
-- STEP 3: Load Dim_Facility from Staging
-- ============================================================================
;WITH CleanedFacility AS (
    SELECT
        RIGHT('000000' + LTRIM(RTRIM(Facility_ID)), 6) AS Facility_ID,
        dw.fn_ToTitleCase(Facility_Name)               AS Facility_Name,
        dw.fn_ToTitleCase(Address)                     AS Address,
        dw.fn_ToTitleCase(City_Town)                   AS City,
        UPPER(LTRIM(RTRIM(State)))                     AS State_Code,
        LEFT(LTRIM(RTRIM(ZIP_Code)), 10)               AS ZIP_Code,
        dw.fn_ToTitleCase(County_Parish)               AS County_Name,
        LTRIM(RTRIM(Telephone_Number))                 AS Phone_Number,
        LTRIM(RTRIM(Hospital_Type))                    AS Hospital_Type,
        LTRIM(RTRIM(Hospital_Ownership))               AS Hospital_Ownership,
        CASE UPPER(LTRIM(RTRIM(Emergency_Services)))
            WHEN 'YES' THEN CAST(1 AS BIT)
            WHEN 'NO'  THEN CAST(0 AS BIT)
            ELSE NULL
        END                                            AS Emergency_Services_Flag,
        TRY_CAST(NULLIF(LTRIM(RTRIM(Hospital_Overall_Rating)), 'Not Available') AS TINYINT) AS Overall_Star_Rating,
        CASE TRY_CAST(NULLIF(LTRIM(RTRIM(Hospital_Overall_Rating)), 'Not Available') AS TINYINT)
            WHEN 1 THEN '1 Star'
            WHEN 2 THEN '2 Stars'
            WHEN 3 THEN '3 Stars'
            WHEN 4 THEN '4 Stars'
            WHEN 5 THEN '5 Stars'
            ELSE 'Unrated'
        END                                            AS Star_Rating_Group,
        TRY_CAST(Count_of_Facility_READM_Measures AS INT)     AS READM_Measures_Count,
        TRY_CAST(Count_of_READM_Measures_Better AS INT)       AS READM_Measures_Better,
        TRY_CAST(Count_of_READM_Measures_No_Different AS INT) AS READM_Measures_No_Diff,
        TRY_CAST(Count_of_READM_Measures_Worse AS INT)        AS READM_Measures_Worse
    FROM stg.Hospital_General_Info
    WHERE NULLIF(LTRIM(RTRIM(Facility_ID)), '') IS NOT NULL
)
MERGE dw.Dim_Facility AS T
USING CleanedFacility AS S
ON T.Facility_ID = S.Facility_ID
WHEN MATCHED THEN
    UPDATE SET
        Facility_Name           = S.Facility_Name,
        Address                 = S.Address,
        City                    = S.City,
        State_Code              = S.State_Code,
        ZIP_Code                = S.ZIP_Code,
        County_Name             = S.County_Name,
        Phone_Number            = S.Phone_Number,
        Hospital_Type           = S.Hospital_Type,
        Hospital_Ownership      = S.Hospital_Ownership,
        Emergency_Services_Flag = S.Emergency_Services_Flag,
        Overall_Star_Rating     = S.Overall_Star_Rating,
        Star_Rating_Group       = S.Star_Rating_Group,
        READM_Measures_Count    = S.READM_Measures_Count,
        READM_Measures_Better   = S.READM_Measures_Better,
        READM_Measures_No_Diff  = S.READM_Measures_No_Diff,
        READM_Measures_Worse    = S.READM_Measures_Worse,
        Load_Timestamp          = SYSUTCDATETIME()
WHEN NOT MATCHED THEN
    INSERT (Facility_ID, Facility_Name, Address, City, State_Code, ZIP_Code, County_Name, Phone_Number,
            Hospital_Type, Hospital_Ownership, Emergency_Services_Flag, Overall_Star_Rating, Star_Rating_Group,
            READM_Measures_Count, READM_Measures_Better, READM_Measures_No_Diff, READM_Measures_Worse)
    VALUES (S.Facility_ID, S.Facility_Name, S.Address, S.City, S.State_Code, S.ZIP_Code, S.County_Name, S.Phone_Number,
            S.Hospital_Type, S.Hospital_Ownership, S.Emergency_Services_Flag, S.Overall_Star_Rating, S.Star_Rating_Group,
            S.READM_Measures_Count, S.READM_Measures_Better, S.READM_Measures_No_Diff, S.READM_Measures_Worse);
GO

-- ============================================================================
-- STEP 4: Load Fact_HRRP_Readmissions (with Suppression Cleaning & Risk Tiers)
-- ============================================================================
TRUNCATE TABLE dw.Fact_HRRP_Readmissions;

;WITH ParsedHRRP AS (
    SELECT
        RIGHT('000000' + LTRIM(RTRIM(h.Facility_ID)), 6) AS Facility_ID,
        LTRIM(RTRIM(h.Measure_Name))                     AS Measure_Code,
        TRY_CAST(h.Number_of_Discharges AS INT)          AS Number_of_Discharges,
        TRY_CAST(h.Number_of_Readmissions AS INT)        AS Number_of_Readmissions,
        TRY_CAST(h.Excess_Readmission_Ratio AS DECIMAL(10,4))   AS ERR_Val,
        TRY_CAST(h.Predicted_Readmission_Rate AS DECIMAL(10,4)) AS Pred_Rate,
        TRY_CAST(h.Expected_Readmission_Rate AS DECIMAL(10,4))  AS Exp_Rate,
        NULLIF(LTRIM(RTRIM(h.Footnote)), '')             AS Footnote_Code,
        TRY_CONVERT(DATE, h.Start_Date, 101)             AS Start_Date,
        TRY_CONVERT(DATE, h.End_Date, 101)               AS End_Date
    FROM stg.HRRP_Readmissions h
    INNER JOIN dw.Dim_Facility f
        ON RIGHT('000000' + LTRIM(RTRIM(h.Facility_ID)), 6) = f.Facility_ID
    INNER JOIN dw.Dim_Measure m
        ON LTRIM(RTRIM(h.Measure_Name)) = m.Measure_Code
)
INSERT INTO dw.Fact_HRRP_Readmissions (
    Facility_ID, Measure_Code, Number_of_Discharges, Number_of_Readmissions,
    Excess_Readmission_Ratio, Predicted_Readmission_Rate, Expected_Readmission_Rate,
    Est_Excess_Readmissions, Penalty_Exposure_Flag, Outreach_Priority_Tier,
    Footnote_Code, Start_Date, End_Date
)
SELECT
    Facility_ID,
    Measure_Code,
    Number_of_Discharges,
    Number_of_Readmissions,
    ERR_Val,
    Pred_Rate,
    Exp_Rate,
    CASE
        WHEN Number_of_Discharges IS NOT NULL AND Pred_Rate > Exp_Rate
        THEN CAST(((Pred_Rate - Exp_Rate) / 100.0) * Number_of_Discharges AS DECIMAL(10,2))
        ELSE CAST(0.00 AS DECIMAL(10,2))
    END AS Est_Excess_Readmissions,
    CASE WHEN ERR_Val > 1.0000 THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS Penalty_Exposure_Flag,
    CASE
        WHEN ERR_Val IS NULL    THEN 'Insufficient Volume'
        WHEN ERR_Val >= 1.1000  THEN 'Tier 1 - Critical (24h RN Call)'
        WHEN ERR_Val >  1.0000  THEN 'Tier 2 - High (48h TCM Outreach)'
        ELSE                         'Tier 3 - Standard Monitoring'
    END AS Outreach_Priority_Tier,
    Footnote_Code,
    Start_Date,
    End_Date
FROM ParsedHRRP
WHERE Start_Date IS NOT NULL AND End_Date IS NOT NULL;
GO

-- ============================================================================
-- STEP 5: Load Fact_Unplanned_Visits (EDAC & Unplanned Return Rates)
-- ============================================================================
TRUNCATE TABLE dw.Fact_Unplanned_Visits;

INSERT INTO dw.Fact_Unplanned_Visits (
    Facility_ID, Measure_Code, Compared_To_National, Denominator,
    Score, Lower_Estimate, Higher_Estimate, Footnote_Code, Start_Date, End_Date
)
SELECT
    RIGHT('000000' + LTRIM(RTRIM(u.Facility_ID)), 6) AS Facility_ID,
    LTRIM(RTRIM(u.Measure_ID))                       AS Measure_Code,
    LTRIM(RTRIM(u.Compared_to_National))             AS Compared_To_National,
    TRY_CAST(u.Denominator AS INT)                   AS Denominator,
    TRY_CAST(u.Score AS DECIMAL(10,2))               AS Score,
    TRY_CAST(u.Lower_Estimate AS DECIMAL(10,2))      AS Lower_Estimate,
    TRY_CAST(u.Higher_Estimate AS DECIMAL(10,2))     AS Higher_Estimate,
    NULLIF(LTRIM(RTRIM(u.Footnote)), '')             AS Footnote_Code,
    TRY_CONVERT(DATE, u.Start_Date, 101)             AS Start_Date,
    TRY_CONVERT(DATE, u.End_Date, 101)               AS End_Date
FROM stg.Unplanned_Hospital_Visits u
INNER JOIN dw.Dim_Facility f
    ON RIGHT('000000' + LTRIM(RTRIM(u.Facility_ID)), 6) = f.Facility_ID
INNER JOIN dw.Dim_Measure m
    ON LTRIM(RTRIM(u.Measure_ID)) = m.Measure_Code
WHERE TRY_CONVERT(DATE, u.Start_Date, 101) IS NOT NULL
  AND TRY_CONVERT(DATE, u.End_Date, 101) IS NOT NULL;
GO
