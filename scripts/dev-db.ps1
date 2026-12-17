[CmdletBinding()]
param(
    [ValidateSet('start', 'stop', 'status', 'shell', 'run')]
    [string]$Action = 'status',
    [string]$File
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$databaseRoot = Join-Path $projectRoot 'database'
$composePath = Join-Path $databaseRoot 'docker-compose.yaml'
$envPath = Join-Path $databaseRoot '.env'
$composeArgs = @('compose', '--project-directory', $databaseRoot, '--env-file', $envPath, '-f', $composePath)

if ($Action -eq 'run') {
    if ([string]::IsNullOrWhiteSpace($File)) {
        throw 'Specify -File database/src/migrations/001_schema.sql (or another SQL file inside database).'
    }
    $candidate = if ([IO.Path]::IsPathRooted($File)) { $File } else { Join-Path $projectRoot $File }
    $sqlPath = (Resolve-Path -LiteralPath $candidate).ProviderPath
    $dbRoot = (Resolve-Path -LiteralPath (Join-Path $projectRoot 'database')).ProviderPath
    $dbPrefix = $dbRoot + [IO.Path]::DirectorySeparatorChar
    if (-not $sqlPath.StartsWith($dbPrefix, [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetExtension($sqlPath) -ne '.sql' -or
        -not (Test-Path -LiteralPath $sqlPath -PathType Leaf)) {
        throw 'The SQL file must be inside the project database directory and end in .sql.'
    }
}

if ($Action -eq 'start' -and -not (Test-Path -LiteralPath $envPath)) {
    $random = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $bytes = New-Object byte[] 24
        $random.GetBytes($bytes)
        $password = [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
        $random.GetBytes($bytes)
        $pgadminPassword = [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
        $settings = [IO.File]::ReadAllText((Join-Path $databaseRoot '.env.example'))
        $settings = $settings -replace '(?m)^POSTGRES_PASSWORD=.*$', "POSTGRES_PASSWORD=$password"
        $settings = $settings -replace '(?m)^PGADMIN_DEFAULT_PASSWORD=.*$', "PGADMIN_DEFAULT_PASSWORD=$pgadminPassword"
        [IO.File]::WriteAllText($envPath, $settings, (New-Object Text.UTF8Encoding($false)))
    }
    finally {
        $random.Dispose()
    }
    Write-Host 'Created database/.env with generated development passwords.'
}

if (-not (Test-Path -LiteralPath $envPath)) {
    throw 'Run this script with -Action start first to create the local configuration.'
}
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw 'Docker CLI was not found. Install or open Docker Desktop first.'
}

switch ($Action) {
    'start' {
        & docker @composeArgs up -d --wait postgres
    }
    'stop' {
        & docker @composeArgs stop postgres
    }
    'status' {
        & docker @composeArgs ps -a postgres
    }
    'shell' {
        & docker @composeArgs exec postgres sh -c 'exec psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
    }
    'run' {
        Get-Content -Raw -Encoding UTF8 -LiteralPath $sqlPath |
            & docker @composeArgs exec -T postgres sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
    }
}
if ($LASTEXITCODE -ne 0) {
    throw "Docker command failed (exit code $LASTEXITCODE). See the output above."
}
