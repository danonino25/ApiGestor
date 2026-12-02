<#
  Redespliega los dos servicios de Render (ultimo commit) con la API de Render,
  para que tomen las variables nuevas del Environment Group.
  Uso (desde devops\terraform):  .\render-redeploy.ps1
#>
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($env:RENDER_API_KEY)) {
    $seguro = Read-Host -Prompt 'RENDER_API_KEY' -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro)
    try { $env:RENDER_API_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim() } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

$headers = @{ Authorization = "Bearer $env:RENDER_API_KEY"; Accept = 'application/json' }
$servicios = [ordered]@{
    'apigestor'      = 'srv-dc2e4i6k1f9s73fn0sv0'
    'gestor-cliente' = 'srv-dc2e4i6k1f9s73fn0t00'
}

foreach ($nombre in $servicios.Keys) {
    $id = $servicios[$nombre]
    $r = Invoke-RestMethod -Method Post -Uri "https://api.render.com/v1/services/$id/deploys" -Headers $headers -ContentType 'application/json' -Body '{"clearCache":"do_not_clear"}'
    Write-Host ("{0}: despliegue {1} -> estado {2}" -f $nombre, $r.id, $r.status) -ForegroundColor Green
}
Write-Host 'Render tardara unos 5-8 minutos en dejar ambos servicios en Live.'
