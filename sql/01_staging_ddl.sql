/*==============================================================================
  Script:  01_staging_ddl.sql
  Purpose: Create MSSQL Staging schema and raw landing tables matching exact
           CMS Provider Data Catalog CSV structures (9n3s-kdb3, 632h-zaca, xubh-q36u).
  Notes:   All numeric/date fields are staged as NVARCHAR to prevent BULK INSERT
           failures on CMS suppression text ("N/A", "Not Available", "Too Few to Report")
           and to preserve leading zeros in 6-character Facility IDs.
==============================================================================*/

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'stg')
    EXEC('CREATE SCHEMA stg');
GO

-- 1. Staging: Hospital General Information (CMS Dataset ID: xubh-q36u)
DROP TABLE IF EXISTS stg.Hospital_General_Info;
CREATE TABLE stg.Hospital_General_Info (
    Facility_ID                           NVARCHAR(20)   NULL,
    Facility_Name                         NVARCHAR(200)  NULL,
    Address                               NVARCHAR(200)  NULL,
    City_Town                             NVARCHAR(100)  NULL,
    State                                 NVARCHAR(10)   NULL,
    ZIP_Code                              NVARCHAR(20)   NULL,
    County_Parish                         NVARCHAR(100)  NULL,
    Telephone_Number                      NVARCHAR(30)   NULL,
    Hospital_Type                         NVARCHAR(100)  NULL,
    Hospital_Ownership                    NVARCHAR(120)  NULL,
    Emergency_Services                    NVARCHAR(10)   NULL,
    Birthing_Friendly_Designation         NVARCHAR(10)   NULL,
    Hospital_Overall_Rating               NVARCHAR(30)   NULL,
    Hospital_Overall_Rating_Footnote      NVARCHAR(30)   NULL,
    MORT_Group_Measure_Count              NVARCHAR(30)   NULL,
    Count_of_Facility_MORT_Measures       NVARCHAR(30)   NULL,
    Count_of_MORT_Measures_Better         NVARCHAR(30)   NULL,
    Count_of_MORT_Measures_No_Different   NVARCHAR(30)   NULL,
    Count_of_MORT_Measures_Worse          NVARCHAR(30)   NULL,
    MORT_Group_Footnote                   NVARCHAR(30)   NULL,
    Safety_Group_Measure_Count            NVARCHAR(30)   NULL,
    Count_of_Facility_Safety_Measures     NVARCHAR(30)   NULL,
    Count_of_Safety_Measures_Better       NVARCHAR(30)   NULL,
    Count_of_Safety_Measures_No_Different NVARCHAR(30)   NULL,
    Count_of_Safety_Measures_Worse        NVARCHAR(30)   NULL,
    Safety_Group_Footnote                 NVARCHAR(30)   NULL,
    READM_Group_Measure_Count             NVARCHAR(30)   NULL,
    Count_of_Facility_READM_Measures      NVARCHAR(30)   NULL,
    Count_of_READM_Measures_Better        NVARCHAR(30)   NULL,
    Count_of_READM_Measures_No_Different  NVARCHAR(30)   NULL,
    Count_of_READM_Measures_Worse         NVARCHAR(30)   NULL,
    READM_Group_Footnote                  NVARCHAR(30)   NULL,
    Pt_Exp_Group_Measure_Count            NVARCHAR(30)   NULL,
    Count_of_Facility_Pt_Exp_Measures     NVARCHAR(30)   NULL,
    Pt_Exp_Group_Footnote                 NVARCHAR(30)   NULL,
    TE_Group_Measure_Count                NVARCHAR(30)   NULL,
    Count_of_Facility_TE_Measures         NVARCHAR(30)   NULL,
    TE_Group_Footnote                     NVARCHAR(30)   NULL,
    Ingested_At_UTC                       DATETIME2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

-- 2. Staging: Hospital Readmissions Reduction Program (CMS Dataset ID: 9n3s-kdb3)
DROP TABLE IF EXISTS stg.HRRP_Readmissions;
CREATE TABLE stg.HRRP_Readmissions (
    Facility_Name              NVARCHAR(200)  NULL,
    Facility_ID                NVARCHAR(20)   NULL,
    State                      NVARCHAR(10)   NULL,
    Measure_Name               NVARCHAR(60)   NULL,
    Number_of_Discharges       NVARCHAR(40)   NULL,
    Footnote                   NVARCHAR(30)   NULL,
    Excess_Readmission_Ratio   NVARCHAR(40)   NULL,
    Predicted_Readmission_Rate NVARCHAR(40)   NULL,
    Expected_Readmission_Rate  NVARCHAR(40)   NULL,
    Number_of_Readmissions     NVARCHAR(40)   NULL,
    Start_Date                 NVARCHAR(30)   NULL,
    End_Date                   NVARCHAR(30)   NULL,
    Ingested_At_UTC            DATETIME2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

-- 3. Staging: Unplanned Hospital Visits - Hospital (CMS Dataset ID: 632h-zaca)
DROP TABLE IF EXISTS stg.Unplanned_Hospital_Visits;
CREATE TABLE stg.Unplanned_Hospital_Visits (
    Facility_ID                NVARCHAR(20)   NULL,
    Facility_Name              NVARCHAR(200)  NULL,
    Address                    NVARCHAR(200)  NULL,
    City_Town                  NVARCHAR(100)  NULL,
    State                      NVARCHAR(10)   NULL,
    ZIP_Code                   NVARCHAR(20)   NULL,
    County_Parish              NVARCHAR(100)  NULL,
    Telephone_Number           NVARCHAR(30)   NULL,
    Measure_Name               NVARCHAR(200)  NULL,
    Measure_ID                 NVARCHAR(50)   NULL,
    Compared_to_National       NVARCHAR(100)  NULL,
    Denominator                NVARCHAR(40)   NULL,
    Score                      NVARCHAR(40)   NULL,
    Lower_Estimate             NVARCHAR(40)   NULL,
    Higher_Estimate            NVARCHAR(40)   NULL,
    Number_of_Patients         NVARCHAR(40)   NULL,
    Number_of_Patients_Returned NVARCHAR(40)  NULL,
    Footnote                   NVARCHAR(30)   NULL,
    Start_Date                 NVARCHAR(30)   NULL,
    End_Date                   NVARCHAR(30)   NULL,
    Ingested_At_UTC            DATETIME2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);
GO
