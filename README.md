# Azure PTU and APIM Monitoring

[![Release](https://img.shields.io/github/v/release/michael-rechani/azure-ptu-apim-monitoring?label=release)](https://github.com/michael-rechani/azure-ptu-apim-monitoring/releases/latest)
[![Validate](https://github.com/michael-rechani/azure-ptu-apim-monitoring/actions/workflows/validate.yml/badge.svg)](https://github.com/michael-rechani/azure-ptu-apim-monitoring/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Native Azure Monitor Workbooks for understanding **Azure OpenAI** and
**Microsoft Foundry** Provisioned Throughput (PTU) utilization alongside
**Azure API Management (APIM)** traffic.

Azure reports PTU utilization per deployment, not per client, while APIM knows
which subscription made each call. The workbook connects the two to **estimate**
PTU use per APIM subscription.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fmichael-rechani%2Fazure-ptu-apim-monitoring%2Fv1.2.2%2Fdeploy%2Fazuredeploy.json)

[Setup guide](docs/setup.md) · [Architecture](#high-level-monitoring-architecture) · [Screenshots](#see-it-in-action) · [How to read the numbers](#how-to-read-the-numbers) · [Quick start](#quick-start) · [Limitations](#important-limitations)

> **Note:** Subscription PTU figures are **token-share estimates**, not a
> billing report. Validate results in your environment before operational or
> financial use.

![Estimated PTU allocation by APIM subscription: a table with the measured deployment total, estimated average PTU, Deployment PTUs, Avg % of capacity and Share of usage per subscription, plus a stacked hourly chart](docs/images/workbook-hourly-allocation.png)

## What the workbook shows

**PTU usage by APIM subscription** ([v1.2.2](https://github.com/michael-rechani/azure-ptu-apim-monitoring/releases/tag/v1.2.2) · [all releases](https://github.com/michael-rechani/azure-ptu-apim-monitoring/releases)) connects your model deployments to APIM subscriptions across four sections:

| Section | Question answered | Time window & grain | Measured vs. estimated |
| --- | --- | --- | --- |
| **1. PTU deployments & utilization** | How utilized is each PTU deployment (avg/peak %, PTU-hours used vs. capacity, calls, tokens)? | Full **Time range** (`PT1H`) | Deployment utilization **measured**; APIM-attributed vs. unattributed totals **estimated** |
| **2. Hourly allocation by APIM subscription** | Over the full range, how many PTUs is each subscription consuming out of **Deployment PTUs**, and what share of usage is it? | Full **Time range** (`PT1H`) | Top row **measured** deployment total; per-subscription rows **estimated** |
| **3. Who is using each PTU deployment** | During short bursts, how many peak per-minute PTUs did each subscription consume out of **Deployment PTUs**, and how much headroom remained? | Last **Per-minute window** (default `24h`, `PT1M`) | Top row **measured** deployment total; per-subscription rows **estimated** |
| **4. Billed PTUs vs. peak per-minute** | How does each subscription's peak per-minute PTU compare against its billed PTU allocation (`Over` / `OK` / `Under`)? | Last **Per-minute window** (default `24h`, `PT1M`) | **Estimated** peak vs. user-entered billed PTUs |

Select up to five Azure OpenAI or Foundry **resources** (not a Foundry project
or PTU reservation) and every APIM instance serving their deployments. Existing
saved workbooks do not update automatically — see the [setup guide](docs/setup.md)
for prerequisites and upgrades.

## How to read the numbers

- **Reading "X of Y PTUs":** Sections 2 and 3 place each subscription's estimated PTU (`Estimated avg PTU` in Section 2; `Peak per-minute PTU (est.)` in Section 3) right next to **Deployment PTUs** (provisioned capacity) and a **`(deployment total, measured)`** top row, with the selected deployment's capacity shown in the **PTU deployment** picker and section headers.
- **`% of capacity` vs. `Share of usage %`:** `Avg % of capacity` (Section 2) and `Peak % of capacity` (Section 3) divide a subscription's estimated PTUs by **Deployment PTUs** (provisioned capacity). `Share of usage %` divides by **total PTUs actually consumed** (summing to 100% with `(unattributed)`) — not raw PTU counts.
- **`(unattributed)`:** PTU that Azure measured in an hour or minute where APIM logged no tokens for that deployment, so there was nothing to split it across. It is not a client, and it does not by itself prove traffic bypassed APIM. Common causes are calls made directly to the model endpoint, long or streaming requests that APIM logs in a later minute, and APIM instances or workspaces that are not selected. **Data check** counts the minutes in the per-minute window that had PTU in use but no APIM tokens.
- **Average vs. burst peaks:** A subscription can average under 1 PTU over 30 days while spiking much higher during a single busy minute.
- **Full range vs. last 24h:** Sections 1–2 cover the full selected **Time range** at hourly grain; Sections 3–4 default to the **last 24 hours** at 1-minute grain so queries stay within Azure Monitor payload and chart limits. Because the windows differ, the 30-day leader in Section 2 can differ from the 24-hour leader in Section 3. To inspect an earlier day at 1-minute grain, set **Time range** to a **Custom** 24-hour window and leave **Per-minute window (hours)** at `24`.

## High-level monitoring architecture

Inside your Azure subscription, the saved Workbook (`Microsoft.Insights/workbooks`)
correlates three native Azure data sources live under least-privilege Microsoft
Entra ID Reader permissions:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/azure-monitoring-architecture-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/azure-monitoring-architecture.svg">
  <img alt="Azure monitoring architecture showing an Azure Subscription boundary containing Azure API Management, Azure OpenAI and Microsoft Foundry, Azure Monitor (Log Analytics Workspace, Azure Monitor Metrics, and Azure Monitor Workbook), Azure Resource Graph and ARM, and Microsoft Entra ID RBAC" src="docs/images/azure-monitoring-architecture.svg">
</picture>

1. **Client traffic through APIM:** AI clients call one or more **Azure API Management** (`Microsoft.ApiManagement/service`) instances with subscription keys, routing inference traffic to PTU deployments on **Azure OpenAI / Microsoft Foundry** (`Microsoft.CognitiveServices/accounts`).
2. **APIM diagnostic logs → Log Analytics:** Diagnostic settings stream resource-specific `ApiManagementGatewayLogs` and `ApiManagementGatewayLlmLog` (100% sampling; prompt/completion bodies not required) to a **Log Analytics Workspace** (`Microsoft.OperationalInsights/workspaces`).
3. **Platform utilization metrics:** Each Azure OpenAI / Foundry resource natively emits `Provisioned-managed Utilization V2` split by `ModelDeploymentName` to **Azure Monitor Metrics** (no Foundry diagnostic setting required).
4. **Live KQL token-share queries:** The **Azure Monitor Workbook** queries Log Analytics to compute each APIM subscription's share of logged tokens per deployment and time bucket.
5. **Live platform metric reads:** The Workbook reads `Provisioned-managed Utilization V2` via ARM (`PT1H` for Sections 1–2; `PT1M` for Sections 3–4) and allocates measured deployment utilization by logged token share.
6. **Dynamic discovery & RBAC:** **Azure Resource Graph & ARM** discover workspaces, APIM instances, model accounts, and deployment `sku.capacity` live under the viewer's **Microsoft Entra ID** Reader access.

## See it in action

### 1. PTU deployments & utilization (full time range)

Summarizes every selected PTU deployment over the full **Time range** (`PT1H`)
— measured average/peak utilization %, average PTU in use, PTU-hours used vs.
capacity, calls, and tokens. Use the **PTU deployment** dropdown to filter
Sections 2–3.

![Section 1 showing Azure Portal Workbook parameters, PTU deployment summary table with PTU-hours and utilization bars, and average vs. peak utilization over 30 days](docs/images/workbook-ptu-deployments-monitoring.png)

<details>
<summary><strong>View Section 2 — Hourly allocation by APIM subscription (full time range)</strong></summary>

Breaks down the selected deployment(s) by APIM subscription across the full **Time range** at hourly grain — with a `(deployment total, measured)` top row, **Estimated avg PTU** alongside **Deployment PTUs**, **Avg % of capacity**, **Share of usage %**, **Peak hourly PTU (est.)**, estimated PTU-hours, calls, and tokens. Notice how `sub-a` leads over 30 days while the rightmost 24-hour slice (examined at 1-minute grain in Section 3) has a different short-term leader.

![Section 2 showing full-range 30-day subscription totals table with measured total row, Deployment PTUs, Avg % of capacity, and Share of usage %, plus stacked hourly PTU allocation chart with the rightmost 24-hour window highlighted](docs/images/workbook-hourly-allocation.png)

</details>

### 3. Who is using each PTU deployment (per-minute — last 24h)

Zooms in at 1-minute grain (`PT1M`) over the last **Per-minute window (hours)**
(default 24) for a shared deployment — showing each subscription's average and
peak per-minute PTU right next to **Deployment PTUs**, **Peak % of capacity**,
and **Share of usage %**, below the measured deployment total row and above the
stacked headroom chart.

![Section 3 showing the per-minute time-window callout, per-subscription peak PTUs against Deployment PTUs with Peak % of capacity and Share of usage %, and a stacked per-minute chart with unused capacity headroom](docs/images/workbook-who-uses-deployment.png)

<details>
<summary><strong>View Section 4 — Billed PTUs vs. peak per-minute (last 24h)</strong></summary>

Compares each subscription's estimated peak per-minute PTU against its billed PTU allocation (**Default billed PTUs** plus per-subscription overrides), highlighting **Over**, **OK**, and **Under** status, minutes over billed, headroom (`billed - peak`), and dashed billed reference lines with shaded overage bursts.

![Section 4 showing billed PTU parameters, Over/OK/Under status comparison table, and per-minute chart with dashed billed flat lines and shaded overage peak](docs/images/workbook-billed-vs-peak.png)

</details>

## Quick start

1. **Check prerequisites** in the [setup guide](docs/setup.md) (APIM gateway + LLM diagnostic logs at 100% sampling, `Provisioned-managed Utilization V2` metric, and read access + Monitoring Contributor to save). If APIM logging is not on yet, the guide also has an [optional Bicep template](deploy/enable-apim-logging.bicep) and [Terraform configuration](deploy/terraform) that enable it.
2. **Deploy the workbook** using the **Deploy to Azure** button at the top of this page. Saving creates only the `Microsoft.Insights/workbooks` resource (`PTU usage by APIM subscription (v1.2.2)`) and does not touch APIM, Azure OpenAI, or Foundry resources; each release uses a versioned name so older copies stay intact, and redeploying the same version updates that copy.
   - *Manual paste option:* Import [`workbooks/PTU-usage-by-APIM-subscription.workbook.json`](https://github.com/michael-rechani/azure-ptu-apim-monitoring/blob/v1.2.2/workbooks/PTU-usage-by-APIM-subscription.workbook.json) in **Azure portal > Monitor > Workbooks > + New > Advanced editor** and save.
3. **Open and select resources:** pick your Log Analytics workspace, Azure OpenAI / Foundry resources, APIM instances, and time range, then inspect **Data check** before sharing numbers.

**Upgrading from an earlier version:** If APIM logging and the PTU metric are already set up, skip the prerequisite checks and use the [Deploy to Azure (v1.2.2)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fmichael-rechani%2Fazure-ptu-apim-monitoring%2Fv1.2.2%2Fdeploy%2Fazuredeploy.json) link (or re-import the JSON above). Once you have verified the new copy, you can remove the older saved workbook from **Monitor > Workbooks**.

## How the estimate works

Azure Monitor reports utilization per deployment, not per APIM subscription.
For each deployment and time bucket, the workbook allocates measured
utilization across APIM subscriptions in proportion to their share of logged
tokens.

## Important limitations

- **Attribution & accuracy:**
  - Token share is an estimate, not a direct measurement of capacity use. Direct, unlogged, or incompletely sampled traffic can skew splits — include every APIM instance serving the deployment and review **Data check** (hourly buckets missing > 5% of token usage or failing safety checks are excluded).
  - The backend URL must identify a selected model resource, and either the URL or APIM LLM log (`DeploymentName` / `ModelName`) must identify the deployment. Foundry agent routes rely on the LLM log; proxies, custom backends, or rewritten paths may show as `<unmapped>`. LLM rows with no deployment, model, or tokens (e.g., speech or file APIs) are ignored.
  - APIM logs are stamped at request completion, so long or streaming calls can land in a neighboring minute; minutes with utilization but no logged tokens appear under `(unattributed)`. APIM subscription IDs may not be friendly customer names.
- **Time windows & Azure limits:**
  - Sections 3–4 default to the last 24 hours at 1-minute grain to stay within Azure Monitor's 1 MB Log Analytics query payload and 10,000 chart-point limits (use a **Custom** 24-hour **Time range** to inspect earlier days).
  - Supports up to five Azure OpenAI or Foundry resources; workbook dropdowns are limited to 1,000 items.
- **Scope & deployment changes:**
  - Deployments must expose **Provisioned-managed Utilization V2**; not every Foundry model or endpoint is verified.
  - Historical capacity and deployment-change completion times cannot be reliably reconstructed — verify independently around scaling events or deleted deployments.

## Repository layout

| Path | Contents |
| --- | --- |
| `workbooks/` | Source Azure Monitor Workbook JSON (`PTU-usage-by-APIM-subscription.workbook.json`) |
| `deploy/` | Generated ARM template (`azuredeploy.json`) used by **Deploy to Azure**, plus optional Bicep (`enable-apim-logging.bicep`) and Terraform (`terraform/`) that turn on the APIM logging the workbook reads |
| `tools/` | `build_arm_template.py` script that rebuilds `deploy/azuredeploy.json` from the workbook |
| `docs/` | [Setup & validation guide](docs/setup.md) and [architecture diagram pipeline](docs/images/README.md) |

## Data handling, contributing, and license

- **Read-only:** The workbook only reads Azure Monitor metrics and Log Analytics logs.
- **Contributing & releases:** See [CONTRIBUTING.md](CONTRIBUTING.md) for workbook edits, ARM template builds, SVG compilation, and release steps.
- **Support & license:** Community project, not a Microsoft-supported product. Report issues or suggest changes via [GitHub Issues](https://github.com/michael-rechani/azure-ptu-apim-monitoring/issues). Released under the [MIT License](LICENSE).
