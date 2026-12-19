# Contributing & Releases

Thanks for helping improve **Azure Foundry and APIM Monitoring**.

## Editing the workbook

1. Make changes in `workbooks/PTU-usage-by-APIM-subscription.workbook.json`.
2. Regenerate the ARM deployment template so **Deploy to Azure** stays in sync:

   ```bash
   python tools/build_arm_template.py
   ```

3. CI (`.github/workflows/validate.yml`) verifies valid JSON, confirms `deploy/azuredeploy.json` matches the workbook, and rejects unexpected binary or data files outside `docs/images/`.

## Editing architecture diagrams

Architecture diagrams use editable templates and unmodified official Microsoft Azure Architecture Icons (V25). After editing `docs/images/azure-monitoring-architecture.template.svg`, rebuild both light and dark SVGs:

```powershell
pwsh -NoProfile -File docs/images/build-architecture.ps1
```

See [docs/images/README.md](docs/images/README.md) for icon rules and dark-mode palette details.

## Preparing a new release

Each release is tagged (`vX.Y.Z`) and deploys to its own workbook display name (`PTU usage by APIM subscription (vX.Y.Z)`), so existing user copies are never overwritten.

1. Update `Workbook version: vX.Y.Z` in `workbooks/PTU-usage-by-APIM-subscription.workbook.json`.
2. Update versioned links in `README.md` and `docs/setup.md`.
3. Run `python tools/build_arm_template.py` and verify `deploy/azuredeploy.json` updates cleanly.
4. Commit, merge via PR, tag `vX.Y.Z`, and publish a GitHub Release that includes the versioned **Deploy to Azure** link.
