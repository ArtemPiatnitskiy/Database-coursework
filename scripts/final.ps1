$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    $envPath = Join-Path (Get-Location).Path '.env.final'
    if (-not (Test-Path -LiteralPath $envPath)) {
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        try {
            $bytes = New-Object byte[] 16
            $lines = foreach ($key in 'FINAL_DB_PASSWORD', 'FINAL_ADMIN_PASSWORD', 'FINAL_DEMO_PASSWORD') {
                $rng.GetBytes($bytes)
                $value = [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
                "$key=$value"
            }
            $lines | Out-File -LiteralPath $envPath -Encoding ascii -NoClobber
        } finally {
            $rng.Dispose()
        }
    }

    & docker compose --env-file .env.final -f compose.database.yaml -f compose.keycloak.yaml -f compose.app.yaml @args
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $code
