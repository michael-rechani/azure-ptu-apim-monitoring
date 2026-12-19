# Azure PTU and APIM Monitoring

[![Release](https://img.shields.io/github/v/release/michael-rechani/azure-ptu-apim-monitoring?label=release)](https://github.com/michael-rechani/azure-ptu-apim-monitoring/releases/latest)
[![Validate](https://github.com/michael-rechani/azure-ptu-apim-monitoring/actions/workflows/validate.yml/badge.svg)](https://github.com/michael-rechani/azure-ptu-apim-monitoring/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

An Azure Monitor workbook that estimates how much of a Provisioned Throughput
(PTU) deployment each Azure API Management (APIM) subscription is using.

## Why this exists

PTU is model capacity you buy ahead of time for an Azure OpenAI or Microsoft
Foundry deployment. When several teams or customers share one deployment
through APIM, you hit a gap:

- Azure Monitor reports PTU utilization for the deployment as a whole. It does
  not say who is driving it.
- APIM knows which subscription made each call, but not how much of the
  deployment's capacity that call used.

So it is hard to answer basic questions. Who is using the PTUs I'm paying for?
Is one client causing the spikes? Is each client staying within what it bought?

This workbook joins the two sources. It takes the deployment's measured
utilization and splits it across APIM subscriptions by each one's share of the
tokens APIM logged. The deployment total is measured. The per-subscription
numbers are estimates, so validate them in your environment before using them
for billing or capacity decisions.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fmichael-rechani%2Fazure-ptu-apim-monitoring%2Fv1.2.2%2Fdeploy%2Fazuredeploy.json)

![Estimated PTU allocation by APIM subscription: a table with the measured deployment total, estimated average PTU, Deployment PTUs, Avg % of capacity and Share of usage per subscription, plus a stacked hourly chart](docs/images/workbook-hourly-allocation.png)

[Prerequisites](#prerequisites) · [Quick start](#quick-start) · [What it shows](#what-it-shows) · [How the estimate works](#how-the-estimate-works) · [Reading the numbers](#reading-the-numbers) · [Screenshots](#screenshots) · [Limitations](#limitations) · [Setup guide](docs/setup.md)

## Prerequisites

The workbook reads data that Azure and APIM already produce. It does not set
any of that up, so you need this in place first:

- **A PTU deployment.** An Azure OpenAI or Microsoft Foundry resource with at
  least one provisioned-throughput deployment that reports the
  `Provisioned-managed Utilization V2` metric.
- **APIM in front of it.** One or more API Management instances that route
  inference calls to that deployment. The Consumption tier doesn't support
  resource logs, so it won't work. Clients need to call through APIM with
  APIM subscription keys, because that is how usage is attributed. Calls with no
  subscription show up as `<no subscription>`. Calls made straight to the model
  endpoint never reach APIM, so they land in `(unattributed)`.
- **APIM logs in Log Analytics.** Gateway logs and generative AI gateway (LLM)
  logs sent to the same workspace, using the resource-specific tables, with
  LLM logging on for each API and 100% sampling. The LLM log is what records
  token counts. Prompt and completion text is not needed. Microsoft documents
  the LLM log for language model APIs, such as a Foundry API imported into APIM.
- **A backend the workbook can map.** The backend URL contains the deployment
  name (`/deployments/<name>`), or the LLM log records the deployment or model
  name.
- **Access.** Reader on the APIM instances and model resources, Log Analytics
  Reader on the workspace, and permission to save a workbook in a resource
  group (Monitoring Contributor, for example).

The [setup guide](docs/setup.md) shows how to check each one.

## Quick start

1. **Turn on APIM logging if it isn't already.** The [setup guide](docs/setup.md)
   covers it in the portal and also has an
   [optional Bicep template](deploy/enable-apim-logging.bicep) and
   [Terraform configuration](deploy/terraform) that apply the same settings.
2. **Deploy the workbook** with the Deploy to Azure button above. It creates one
   `Microsoft.Insights/workbooks` resource, named `PTU usage by APIM subscription (v1.2.2)`,
   and does not touch your APIM, Azure OpenAI, or Foundry resources. Each
   release uses its own name, so older copies stay in place, and redeploying the
   same version updates that copy. To paste the JSON
   instead, import [`workbooks/PTU-usage-by-APIM-subscription.workbook.json`](https://github.com/michael-rechani/azure-ptu-apim-monitoring/blob/v1.2.2/workbooks/PTU-usage-by-APIM-subscription.workbook.json)
   under **Monitor > Workbooks > + New > Advanced editor**.
3. **Open it and pick your resources:** the Log Analytics workspace, the Azure
   OpenAI or Foundry resources, the APIM instances, and a time range. Read
   `Data check` before you share any numbers.

Upgrading? If APIM logging and the metric already work, skip step 1 and use the
Deploy to Azure link for the new version. Existing saved workbooks do not update
on their own. Once the new copy looks right, delete the old one from
**Monitor > Workbooks**.

## What it shows

The workbook has four sections. Select up to five Azure OpenAI or Foundry
resources (not a Foundry project or a PTU reservation), plus every APIM instance
that serves their deployments.

| Section | Question it answers | Window |
| --- | --- | --- |
| 1. PTU deployments and utilization | How busy is each PTU deployment (average and peak %, PTU-hours used vs. capacity, calls, tokens)? | Full time range, hourly |
| 2. Hourly allocation by APIM subscription | Over the whole range, how many PTUs is each subscription using, out of the deployment's PTUs? | Full time range, hourly |
| 3. Who is using each PTU deployment | During short bursts, what was each subscription's peak PTU, and how much headroom was left? | Last 24 hours (adjustable), per minute |
| 4. Billed PTUs vs. peak per-minute | How does each subscription's peak compare with the PTUs it bought (`Over`, `OK`, `Under`)? | Last 24 hours (adjustable), per minute |

Deployment utilization is measured. Per-subscription values in sections 2 to 4
are estimates, as is the split between APIM-attributed and unattributed PTU in
section 1.

## How the estimate works

For each deployment and time bucket, the workbook takes the measured
utilization and splits it across APIM subscriptions in proportion to their
share of logged tokens:

> estimated PTU = measured deployment PTU × subscription's token share

Everything is read live under the viewer's own Azure access:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/azure-monitoring-architecture-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/azure-monitoring-architecture.svg">
  <img alt="Azure monitoring architecture showing Azure API Management, Azure OpenAI and Microsoft Foundry, Azure Monitor (Log Analytics workspace, metrics and workbook), Azure Resource Graph and ARM, and Microsoft Entra ID RBAC" src="docs/images/azure-monitoring-architecture.svg">
</picture>

1. Clients call APIM with subscription keys, and APIM routes inference traffic
   to PTU deployments on Azure OpenAI or Foundry.
2. APIM diagnostic settings send `ApiManagementGatewayLogs` and
   `ApiManagementGatewayLlmLog` to a Log Analytics workspace. Prompt and
   completion text is not needed.
3. Each model resource emits `Provisioned-managed Utilization V2`, split by
   `ModelDeploymentName`, to Azure Monitor Metrics. No Foundry diagnostic
   setting is required.
4. The workbook queries Log Analytics for each subscription's token share and
   reads the metric through ARM (hourly for sections 1 and 2, per minute for 3
   and 4).
5. Azure Resource Graph and ARM supply the workspaces, APIM instances, model
   accounts, and each deployment's PTU capacity.

## Reading the numbers

- **Deployment total vs. subscription rows.** Sections 2 and 3 start with a
  `(deployment total, measured)` row. The rows below it are estimates, shown
  next to `Deployment PTUs` (the provisioned capacity).
- **`% of capacity` vs. `Share of usage %`.** `Avg % of capacity` (section 2)
  and `Peak % of capacity` (section 3) divide a subscription's estimated PTUs by
  the deployment's PTUs. `Share of usage %` divides by the PTUs actually used,
  so it adds up to 100% together with `(unattributed)`.
- **`(unattributed)`.** Azure measured PTU use in an hour or minute where APIM
  logged no tokens for that deployment, so there was nothing to split it across.
  It is not a client, and on its own it does not prove traffic bypassed APIM.
  Common causes are calls made straight to the model endpoint, long or
  streaming requests that APIM logs in a later minute, and APIM instances or
  workspaces you did not select. `Data check` counts the minutes with PTU in use
  but no APIM tokens.
- **Average vs. peak.** A subscription can average under 1 PTU over 30 days and
  still spike much higher in one busy minute.
- **Full range vs. last 24 hours.** Sections 1 and 2 cover the whole time range
  hourly. Sections 3 and 4 default to the last 24 hours per minute, to stay
  within Azure Monitor's query and chart limits, so the leader over 30 days can
  differ from the leader over the last day. To look at an earlier day, set the
  time range to a `Custom` 24-hour window and leave `Per-minute window (hours)`
  at `24`.
- **Subscription names.** APIM subscription IDs may not be friendly names.

## Screenshots

### Section 1: PTU deployments and utilization

Measured average and peak utilization, average PTU in use, PTU-hours used vs.
capacity, calls, and tokens for every selected deployment. The `PTU deployment`
dropdown filters sections 2 and 3.

![Section 1: workbook parameters, a PTU deployment summary table with PTU-hours and utilization bars, and average vs. peak utilization over 30 days](docs/images/workbook-ptu-deployments-monitoring.png)

### Section 2: Hourly allocation by APIM subscription

This is the image at the top of the page. In it, `sub-a` leads over 30 days
while the highlighted last 24 hours (section 3) has a different leader.

### Section 3: Who is using each PTU deployment

Each subscription's average and peak per-minute PTU next to `Deployment PTUs`,
`Peak % of capacity`, and `Share of usage %`, with a stacked chart that shows the
unused headroom.

![Section 3: the per-minute window callout, per-subscription peak PTUs against Deployment PTUs, and a stacked per-minute chart with unused capacity](docs/images/workbook-who-uses-deployment.png)

### Section 4: Billed PTUs vs. peak per-minute

Each subscription's estimated peak per-minute PTU against its billed PTUs
(`Default billed PTUs` plus per-subscription overrides), with `Over`, `OK`, and
`Under` status, minutes over billed, and headroom.

![Section 4: billed PTU parameters, an Over/OK/Under comparison table, and a per-minute chart with dashed billed lines and shaded overage](docs/images/workbook-billed-vs-peak.png)

## Limitations

- **Estimates, not measurements.** Direct, unlogged, or partly sampled traffic
  can skew the split. Include every APIM instance that serves the deployment and
  review `Data check`. Hourly buckets missing more than 5% of token usage, or
  failing a safety check, are excluded.
- **Mapping calls to deployments.** The backend URL must identify a selected
  model resource, and either the URL or the APIM LLM log (`DeploymentName` or
  `ModelName`) must identify the deployment. Foundry agent routes rely on the
  LLM log. Proxies, custom backends, and rewritten paths may show as
  `<unmapped>`. LLM rows with no deployment, model, or tokens (speech or file
  APIs, for example) are ignored.
- **Timing.** APIM stamps logs when a request finishes, so long or streaming
  calls can land in a neighboring minute.
- **Azure limits.** Sections 3 and 4 default to the last 24 hours to stay within
  the 1 MB Log Analytics query payload and 10,000 chart-point limits. The
  workbook supports up to five resources, and dropdowns hold 1,000 items.
- **Supported deployments.** A deployment must expose `Provisioned-managed
  Utilization V2`. Not every Foundry model or endpoint has been verified.
- **History.** Past capacity and deployment-change times cannot be reliably
  reconstructed. Check independently around scaling events and deleted
  deployments.

## Repository layout

| Path | Contents |
| --- | --- |
| `workbooks/` | The workbook source, `PTU-usage-by-APIM-subscription.workbook.json` |
| `deploy/` | The ARM template behind Deploy to Azure (`azuredeploy.json`), plus optional Bicep (`enable-apim-logging.bicep`) and Terraform (`terraform/`) that turn on the APIM logging the workbook reads |
| `tools/` | `build_arm_template.py`, which rebuilds `deploy/azuredeploy.json` from the workbook |
| `docs/` | The [setup and validation guide](docs/setup.md) and the [architecture diagram pipeline](docs/images/README.md) |

## Contributing and license

The workbook only reads Azure Monitor metrics and Log Analytics logs. See
[CONTRIBUTING.md](CONTRIBUTING.md) for workbook edits, ARM template builds, SVG
compilation, and releases. This is a community project, not a Microsoft-supported
product. Report issues or ideas through [GitHub Issues](https://github.com/michael-rechani/azure-ptu-apim-monitoring/issues).
Released under the [MIT License](LICENSE).
