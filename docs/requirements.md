# Requirements: Motor Insurance Analysis

## Message
"We've seen claims rising in some segments and I suspect we're underpricing them. I need to know which customer and vehicle segments are riskiest, whether our bonus-malus score really predicts claims, and what you'd recommend we change. I'd like a dashboard I can open each month and a short written summary. Data is the policy and claims files from our system."

## Business problem
Claims costs are rising in some parts of the motor portfolio, and underwriting suspects some segments are underpriced. Identify which customer and vehicle segments carry the most risk, and review pricing.

## Stakeholder
Priya Nair, Head of Underwriting. She will open the dashboard monthly and read a short written summary to decide which segments to reprice first.

## Questions
1. Which driver age bands, regions, and vehicle ages have the highest claim frequency?
2. Which segments have the highest average claim cost (severity)?
3. Does a higher bonus-malus score actually predict more claims?
4. Which segments have the highest expected cost per policy-year (pure premium)?
5. Which segments should be reviewed for repricing first?

## KPI definitions
- **Claim frequency** = number of claims / total exposure (policy-years)
- **Claim severity** = total claim cost / number of claims
- **Pure premium** = frequency x severity

## Scope
**In scope:** policy and claims data (about 678,000 policies, 26,000 claims),
SQL pipeline, Power BI dashboard, written recommendations.
**Out of scope:** premium data (not available, so no loss ratio), real-time
data, individual pricing decisions. 

## Assumptions and risks
- Exposure is measured in years and must be used, not policy counts.
- Some records may contain invalid values, to be flagged during cleaning.
- Using age or region in pricing raises fairness questions, to be discussed in the final summary.

## User stories
- As the Head of Underwriting, I want claim frequency by driver age band, so that I can see which age groups are most expensive. 
    Age bands are 18-25, 26-40, 41-60, 61+. 
    Frequency is calculated per exposure year, not per policy. 
    The result appears as a chart in the dashboard.

- I want average claim cost per group, so I can see if older or newer vehicles are more expensive to insure. 
    Vehicle age groups are 0-2, 3-9, and 10+ years
    Severity is total claim cost divided by claim count
    Groups with fewer than 30 claims are flagged as low volume

- I want a dashboard I can open and refresh myself, so that I don't have to request a new report each month.
    Data refreshes with one click, with no manual steps from the analyst
    Filters for age band, region, and vehicle brand
    Key figures appear on the first page

- I want to know which records were excluded or corrected, so that I can trust the numbers.
    Every cleaning rule is documented, such as "exposure over 1 year is capped at 1"
    The count of affected records is reported per rule
    Raw data is never modified