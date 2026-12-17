$ErrorActionPreference = 'Stop'
& python (Join-Path $PSScriptRoot 'tools\engine_updater.py') check --models
exit $LASTEXITCODE
