# Architecture Diagrams & Visual Assets

This folder contains the repository's native Azure monitoring architecture diagrams (with official Microsoft Azure Architecture Icons) and workbook screenshots.

## Diagram files

| File | Purpose |
| --- | --- |
| `azure-monitoring-architecture.template.svg` | Editable SVG source for the high-level monitoring architecture (references `azure-icons/*.svg`) |
| `azure-monitoring-architecture.svg` | Compiled, self-contained **light-mode** SVG (committed, rendered on GitHub) |
| `azure-monitoring-architecture-dark.svg` | Compiled, self-contained **dark-mode** SVG (generated automatically for GitHub dark theme) |
| `build-architecture.ps1` | Compiler script that inlines official Azure icons and generates light + dark SVG outputs |
| `azure-icons/*.svg` | Unmodified official [Microsoft Azure Architecture Icons](https://learn.microsoft.com/azure/architecture/icons/) (V25) |
| `workbook-ptu-deployments-monitoring.png` | Section 1 — PTU deployments & utilization |
| `workbook-hourly-allocation.png` | Section 2 — Hourly allocation by APIM subscription |
| `workbook-who-uses-deployment.png` | Section 3 — Per-minute deployment use & headroom |
| `workbook-billed-vs-peak.png` | Section 4 — Billed PTUs vs. peak per-minute |

## Rebuilding the architecture SVGs

Edit `azure-monitoring-architecture.template.svg`, then run:

```powershell
pwsh -NoProfile -File docs/images/build-architecture.ps1
```

The build script:

1. Inlines every `<image href="azure-icons/<name>.svg" .../>` as a self-contained nested `<svg>` with unique `iconN-` ID prefixes (required because GitHub serves SVGs with `Content-Security-Policy: default-src 'none'`, blocking external `<image>` loads and `data:` URIs).
2. Generates the paired `*-dark.svg` using a deterministic light-to-dark hex color palette, verifying that every hex color in the template is mapped so no unreadable dark-on-dark or bright-white patches slip through.

## Icon sourcing & usage

Icons under `docs/images/azure-icons/` are unmodified SVGs from the official Microsoft Azure Architecture Icons pack (V25) and are embedded purely to depict native Azure services in architecture diagrams. Workbook screenshots never contain customer data.
