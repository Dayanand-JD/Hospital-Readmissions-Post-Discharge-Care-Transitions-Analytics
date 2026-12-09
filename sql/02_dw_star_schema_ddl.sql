/*==============================================================================
  Script:  02_dw_star_schema_ddl.sql
  Purpose: Create Data Warehouse Star Schema tables (dw schema) with enforced
           primary keys, foreign keys, check constraints, and analytical indexes.
==============================================================================*/

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dw')
    EXEC('CREATE SCHEMA dw');
GO

-- Drop Fact tables first due to FK dependencies
DROP TABLE IF EXISTS dw.Fact_HRRP_Readmissions;
DROP TABLE IF EXISTS dw.Fact_Unplanned_Visits;
DROP TABLE IF EXISTS dw.Dim_Facility;
DROP TABLE IF EXISTS dw.Dim_Measure;
DROP TABLE IF EXISTS dw.Dim_Geography;
GO

-- 1. Dimension: Geography
CREATE TABLE dw.Dim_Geography (
    State_Code       CHAR(2)      NOT NULL,
    State_Name       VARCHAR(60)  NOT NULL,
    Census_Region    VARCHAR(20)  NOT NULL,
    Census_Division  VARCHAR(35)  NOT NULL,
    CONSTRAINT PK_Dim_Geography PRIMARY KEY CLUSTERED (State_Code)
);
GO

-- 2. Dimension: Facility
CREATE TABLE dw.Dim_Facility (
    Facility_ID              CHAR(6)       NOT NULL,
    Facility_Name            VARCHAR(150)  NOT NULL,
    Address                  VARCHAR(150)  NULL,
    City                     VARCHAR(80)   NULL,
    State_Code               CHAR(2)       NOT NULL,
    ZIP_Code                 VARCHAR(10)   NULL,
    County_Name              VARCHAR(80)   NULL,
    Phone_Number             VARCHAR(20)   NULL,
    Hospital_Type            VARCHAR(80)   NULL,
    Hospital_Ownership       VARCHAR(100)  NULL,
    Emergency_Services_Flag  BIT           NULL,
    Overall_Star_Rating      TINYINT       NULL CHECK (Overall_Star_Rating BETWEEN 1 AND 5),
    Star_Rating_Group        VARCHAR(20)   NOT NULL,
    READM_Measures_Count     INT           NULL,
    READM_Measures_Better    INT           NULL,
    READM_Measures_No_Diff   INT           NULL,
    READM_Measures_Worse     INT           NULL,
    Load_Timestamp           DATETIME2(0)  NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Dim_Facility PRIMARY KEY CLUSTERED (Facility_ID),
    CONSTRAINT FK_Dim_Facility_Geo FOREIGN KEY (State_Code) REFERENCES dw.Dim_Geography (State_Code)
);
GO

-- 3. Dimension: Measure (Conformed across HRRP and Unplanned Visits / EDAC)
CREATE TABLE dw.Dim_Measure (
    Measure_Code               VARCHAR(40)   NOT NULL,
    Measure_Short_Name         VARCHAR(60)   NOT NULL,
    Measure_Full_Description   VARCHAR(255)  NOT NULL,
    Program_Type               VARCHAR(30)   NOT NULL,
    Clinical_Domain            VARCHAR(40)   NOT NULL,
    Condition_Group            VARCHAR(40)   NOT NULL,
    Default_Outreach_SLA_Hours INT           NULL,
    Is_HRRP_Penalty_Measure    BIT           NOT NULL DEFAULT 0,
    CONSTRAINT PK_Dim_Measure PRIMARY KEY CLUSTERED (Measure_Code)
);
GO

-- 4. Fact: HRRP Readmissions
CREATE TABLE dw.Fact_HRRP_Readmissions (
    HRRP_Fact_Key              BIGINT         IDENTITY(1,1) NOT NULL,
    Facility_ID                CHAR(6)        NOT NULL,
    Measure_Code               VARCHAR(40)    NOT NULL,
    Number_of_Discharges       INT            NULL,
    Number_of_Readmissions     INT            NULL,
    Excess_Readmission_Ratio   DECIMAL(10,4)  NULL,
    Predicted_Readmission_Rate DECIMAL(10,4)  NULL,
    Expected_Readmission_Rate  DECIMAL(10,4)  NULL,
    Est_Excess_Readmissions    DECIMAL(10,2)  NULL,
    Penalty_Exposure_Flag      BIT            NOT NULL,
    Outreach_Priority_Tier     VARCHAR(40)    NOT NULL,
    Footnote_Code              VARCHAR(20)    NULL,
    Start_Date                 DATE           NOT NULL,
    End_Date                   DATE           NOT NULL,
    Load_Timestamp             DATETIME2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Fact_HRRP PRIMARY KEY CLUSTERED (HRRP_Fact_Key),
    CONSTRAINT FK_Fact_HRRP_Facility FOREIGN KEY (Facility_ID) REFERENCES dw.Dim_Facility (Facility_ID),
    CONSTRAINT FK_Fact_HRRP_Measure  FOREIGN KEY (Measure_Code) REFERENCES dw.Dim_Measure (Measure_Code),
    CONSTRAINT UQ_Fact_HRRP_Grain    UNIQUE (Facility_ID, Measure_Code, Start_Date, End_Date)
);
CREATE NONCLUSTERED INDEX IX_Fact_HRRP_Facility ON dw.Fact_HRRP_Readmissions (Facility_ID) INCLUDE (Excess_Readmission_Ratio, Penalty_Exposure_Flag);
CREATE NONCLUSTERED INDEX IX_Fact_HRRP_Measure  ON dw.Fact_HRRP_Readmissions (Measure_Code) INCLUDE (Excess_Readmission_Ratio, Number_of_Discharges);
GO

-- 5. Fact: Unplanned Hospital Visits & EDAC
CREATE TABLE dw.Fact_Unplanned_Visits (
    Visit_Fact_Key        BIGINT         IDENTITY(1,1) NOT NULL,
    Facility_ID           CHAR(6)        NOT NULL,
    Measure_Code          VARCHAR(40)    NOT NULL,
    Compared_To_National  VARCHAR(80)    NULL,
    Denominator           INT            NULL,
    Score                 DECIMAL(10,2)  NULL,
    Lower_Estimate        DECIMAL(10,2)  NULL,
    Higher_Estimate       DECIMAL(10,2)  NULL,
    Footnote_Code         VARCHAR(20)    NULL,
    Start_Date            DATE           NOT NULL,
    End_Date              DATE           NOT NULL,
    Load_Timestamp        DATETIME2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Fact_Visits PRIMARY KEY CLUSTERED (Visit_Fact_Key),
    CONSTRAINT FK_Fact_Visits_Facility FOREIGN KEY (Facility_ID) REFERENCES dw.Dim_Facility (Facility_ID),
    CONSTRAINT FK_Fact_Visits_Measure  FOREIGN KEY (Measure_Code) REFERENCES dw.Dim_Measure (Measure_Code),
    CONSTRAINT UQ_Fact_Visits_Grain    UNIQUE (Facility_ID, Measure_Code, Start_Date, End_Date)
);
CREATE NONCLUSTERED INDEX IX_Fact_Visits_Facility ON dw.Fact_Unplanned_Visits (Facility_ID) INCLUDE (Measure_Code, Score);
GO
