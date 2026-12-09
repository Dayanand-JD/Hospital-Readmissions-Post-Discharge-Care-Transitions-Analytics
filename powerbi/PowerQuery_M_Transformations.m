// =============================================================================
// Power Query (M) Scripts — Direct CMS CSV Ingestion & Cleaning
// Update the 'pDataFolderPath' parameter in Power BI to point to your local CSV folder.
// =============================================================================

// -----------------------------------------------------------------------------
// QUERY 1: Dim_Facility (Source: Hospital General Information xubh-q36u)
// -----------------------------------------------------------------------------
let
    Source = Csv.Document(
        File.Contents(pDataFolderPath & "\sample_Hospital_General_Info_xubh-q36u.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    // CRITICAL: Force Facility ID to Text BEFORE any auto-type step to preserve leading zeros
    ForceTextID = Table.TransformColumnTypes(PromotedHeaders, {{"Facility ID", type text}, {"ZIP Code", type text}}),
    PadFacilityID = Table.TransformColumns(ForceTextID, {{"Facility ID", each Text.PadStart(Text.Trim(_), 6, "0"), type text}}),
    SelectColumns = Table.SelectColumns(PadFacilityID, {
        "Facility ID", "Facility Name", "Address", "City/Town", "State", "ZIP Code",
        "County/Parish", "Telephone Number", "Hospital Type", "Hospital Ownership",
        "Emergency Services", "Hospital overall rating",
        "Count of Facility READM Measures", "Count of READM Measures Better",
        "Count of READM Measures No Different", "Count of READM Measures Worse"
    }),
    ProperCaseText = Table.TransformColumns(SelectColumns, {
        {"Facility Name", each Text.Proper(Text.Trim(_)), type text},
        {"Address",       each Text.Proper(Text.Trim(_)), type text},
        {"City/Town",     each Text.Proper(Text.Trim(_)), type text},
        {"County/Parish", each Text.Proper(Text.Trim(_)), type text},
        {"State",         each Text.Upper(Text.Trim(_)),  type text}
    }),
    CleanSuppressed = Table.ReplaceValue(ProperCaseText, "Not Available", null, Replacer.ReplaceValue, {
        "Hospital overall rating", "Count of Facility READM Measures",
        "Count of READM Measures Better", "Count of READM Measures No Different",
        "Count of READM Measures Worse"
    }),
    TypedCols = Table.TransformColumnTypes(CleanSuppressed, {
        {"Hospital overall rating", Int64.Type},
        {"Count of Facility READM Measures", Int64.Type},
        {"Count of READM Measures Better", Int64.Type},
        {"Count of READM Measures No Different", Int64.Type},
        {"Count of READM Measures Worse", Int64.Type}
    }),
    AddStarGroup = Table.AddColumn(TypedCols, "Star_Rating_Group", each
        if [Hospital overall rating] = null then "Unrated"
        else if [Hospital overall rating] = 1 then "1 Star"
        else Text.From([Hospital overall rating]) & " Stars", type text
    ),
    AddEmergencyFlag = Table.AddColumn(AddStarGroup, "Emergency_Services_Flag", each
        if Text.Upper(Text.Trim([Emergency Services])) = "YES" then 1 else 0, Int64.Type
    ),
    RenamedCols = Table.RenameColumns(AddEmergencyFlag, {
        {"Facility ID", "Facility_ID"},
        {"Facility Name", "Facility_Name"},
        {"City/Town", "City"},
        {"State", "State_Code"},
        {"ZIP Code", "ZIP_Code"},
        {"County/Parish", "County_Name"},
        {"Telephone Number", "Phone_Number"},
        {"Hospital Type", "Hospital_Type"},
        {"Hospital Ownership", "Hospital_Ownership"},
        {"Hospital overall rating", "Overall_Star_Rating"},
        {"Count of Facility READM Measures", "READM_Measures_Count"},
        {"Count of READM Measures Better", "READM_Measures_Better"},
        {"Count of READM Measures No Different", "READM_Measures_No_Diff"},
        {"Count of READM Measures Worse", "READM_Measures_Worse"}
    })
in
    RenamedCols


// -----------------------------------------------------------------------------
// QUERY 2: Fact_HRRP_Readmissions (Source: CMS HRRP 9n3s-kdb3)
// -----------------------------------------------------------------------------
let
    Source = Csv.Document(
        File.Contents(pDataFolderPath & "\sample_FY2026_HRRP_9n3s-kdb3.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    ForceTextID = Table.TransformColumnTypes(PromotedHeaders, {{"Facility ID", type text}}),
    PadFacilityID = Table.TransformColumns(ForceTextID, {{"Facility ID", each Text.PadStart(Text.Trim(_), 6, "0"), type text}}),
    SuppressedTokens = {"N/A", "Not Available", "Too Few to Report", ""},
    NumericCols = {
        "Number of Discharges", "Number of Readmissions",
        "Excess Readmission Ratio", "Predicted Readmission Rate", "Expected Readmission Rate"
    },
    CleanTokens = Table.TransformColumns(PadFacilityID, List.Transform(NumericCols, (col) => {
        col,
        each if _ = null or List.Contains(SuppressedTokens, Text.Trim(Text.From(_))) then null else _,
        type any
    })),
    TypedCols = Table.TransformColumnTypes(CleanTokens, {
        {"Number of Discharges", Int64.Type},
        {"Number of Readmissions", Int64.Type},
        {"Excess Readmission Ratio", type number},
        {"Predicted Readmission Rate", type number},
        {"Expected Readmission Rate", type number},
        {"Start Date", type date},
        {"End Date", type date},
        {"Footnote", type text}
    }),
    AddPenaltyFlag = Table.AddColumn(TypedCols, "Penalty_Exposure_Flag", each
        if [Excess Readmission Ratio] <> null and [Excess Readmission Ratio] > 1.0 then 1 else 0, Int64.Type
    ),
    AddPriorityTier = Table.AddColumn(AddPenaltyFlag, "Outreach_Priority_Tier", each
        if [Excess Readmission Ratio] = null then "Insufficient Volume"
        else if [Excess Readmission Ratio] >= 1.10 then "Tier 1 - Critical (24h RN Call)"
        else if [Excess Readmission Ratio] > 1.00 then "Tier 2 - High (48h TCM Outreach)"
        else "Tier 3 - Standard Monitoring", type text
    ),
    RenamedCols = Table.RenameColumns(AddPriorityTier, {
        {"Facility ID", "Facility_ID"},
        {"Measure Name", "Measure_Code"},
        {"Number of Discharges", "Number_of_Discharges"},
        {"Number of Readmissions", "Number_of_Readmissions"},
        {"Excess Readmission Ratio", "Excess_Readmission_Ratio"},
        {"Predicted Readmission Rate", "Predicted_Readmission_Rate"},
        {"Expected Readmission Rate", "Expected_Readmission_Rate"},
        {"Footnote", "Footnote_Code"},
        {"Start Date", "Start_Date"},
        {"End Date", "End_Date"}
    }),
    KeepFactCols = Table.SelectColumns(RenamedCols, {
        "Facility_ID", "Measure_Code", "Number_of_Discharges", "Number_of_Readmissions",
        "Excess_Readmission_Ratio", "Predicted_Readmission_Rate", "Expected_Readmission_Rate",
        "Penalty_Exposure_Flag", "Outreach_Priority_Tier", "Footnote_Code", "Start_Date", "End_Date"
    })
in
    KeepFactCols


// -----------------------------------------------------------------------------
// QUERY 3: Fact_Unplanned_Visits (Source: Unplanned Hospital Visits 632h-zaca)
// -----------------------------------------------------------------------------
let
    Source = Csv.Document(
        File.Contents(pDataFolderPath & "\sample_Unplanned_Hospital_Visits_632h-zaca.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    ForceTextID = Table.TransformColumnTypes(PromotedHeaders, {{"Facility ID", type text}}),
    PadFacilityID = Table.TransformColumns(ForceTextID, {{"Facility ID", each Text.PadStart(Text.Trim(_), 6, "0"), type text}}),
    SuppressedTokens = {"N/A", "Not Available", "Too Few to Report", ""},
    NumericCols = {"Denominator", "Score", "Lower Estimate", "Higher Estimate"},
    CleanTokens = Table.TransformColumns(PadFacilityID, List.Transform(NumericCols, (col) => {
        col,
        each if _ = null or List.Contains(SuppressedTokens, Text.Trim(Text.From(_))) then null else _,
        type any
    })),
    TypedCols = Table.TransformColumnTypes(CleanTokens, {
        {"Denominator", Int64.Type},
        {"Score", type number},
        {"Lower Estimate", type number},
        {"Higher Estimate", type number},
        {"Start Date", type date},
        {"End Date", type date}
    }),
    RenamedCols = Table.RenameColumns(TypedCols, {
        {"Facility ID", "Facility_ID"},
        {"Measure ID", "Measure_Code"},
        {"Compared to National", "Compared_To_National"},
        {"Lower Estimate", "Lower_Estimate"},
        {"Higher Estimate", "Higher_Estimate"},
        {"Footnote", "Footnote_Code"},
        {"Start Date", "Start_Date"},
        {"End Date", "End_Date"}
    }),
    KeepFactCols = Table.SelectColumns(RenamedCols, {
        "Facility_ID", "Measure_Code", "Compared_To_National", "Denominator",
        "Score", "Lower_Estimate", "Higher_Estimate", "Footnote_Code", "Start_Date", "End_Date"
    })
in
    KeepFactCols
