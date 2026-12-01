<#
  Ejecuta Terraform (en Docker) con las credenciales SOLO en memoria.

  Uso, desde devops\terraform:
    .\tf.ps1 init
    .\tf.ps1 plan
    .\tf.ps1 apply
    .\tf.ps1 output
    .\tf.ps1 token      # escribe el token de metricas para Prometheus

  Si RENDER_API_KEY, RENDER_OWNER_ID o AIVEN_TOKEN no estan definidas en esta
  terminal, el script las pide con la entrada oculta. No se guardan en disco.
#>
param([Parameter(Mandatory = $true)][string]$Comando, [Parameter(ValueFromRemainingArguments = $true)][string[]]$Resto)

$ErrorActionPreference = 'Stop'
Set-Location -Path $PSScriptRoot

function Read-Secreto([string]$nombre, [string]$ayuda) {
    if (-not [string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($nombre))) { return }
    Write-Host $ayuda -ForegroundColor Cyan
    $seguro = Read-Host -Prompt $nombre -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro)
    try { $valor = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
    [Environment]::SetEnvironmentVariable($nombre, $valor.Trim(), 'Process')
}

if ($Comando -ne 'init' -and $Comando -ne 'fmt' -and $Comando -ne 'validate') {
    Read-Secreto 'RENDER_API_KEY'  'API key de Render (Account Settings > API Keys):'
    Read-Secreto 'RENDER_OWNER_ID' 'ID del workspace de Render (Workspace Settings, empieza con tea- o usr-):'
    Read-Secreto 'AIVEN_TOKEN'     'Token de Aiven (User information > Tokens):'
}

$imagen = 'hashicorp/terraform:1.10'
$base = @('run', '--rm', '-i', '-v', "${PSScriptRoot}:/w", '-w', '/w',
          '-e', 'RENDER_API_KEY', '-e', 'RENDER_OWNER_ID', '-e', 'AIVEN_TOKEN', '-e', 'TF_IN_AUTOMATION=1')

switch ($Comando) {
    'token' {
        $destino = Join-Path $PSScriptRoot '..\monitoring\prometheus\secrets\metrics_token'
        $token = (& docker @base $imagen output -raw metrics_token)
        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($token)) { throw 'No se pudo leer el token (haz apply primero)' }
        [IO.File]::WriteAllText($destino, $token.Trim())
        Write-Host "Token de metricas guardado en $destino (ignorado por Git)" -ForegroundColor Green
    }
    default {
        & docker @base $imagen $Comando @Resto
        exit $LASTEXITCODE
    }
}
