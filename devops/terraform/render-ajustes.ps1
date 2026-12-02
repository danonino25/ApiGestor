<#
  Ajusta los servicios de Render del plan gratuito directamente con la API de
  Render (health check y auto-deploy), para que coincidan con lo declarado en
  Terraform. Necesario por un fallo del provider render-oss/render v1.9.1:
  con ambos lados iguales, Terraform no tiene que actualizar el servicio.

  Uso (desde devops\terraform):  .\render-ajustes.ps1
#>
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($env:RENDER_API_KEY)) {
    $seguro = Read-Host -Prompt 'RENDER_API_KEY' -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro)
    try { $env:RENDER_API_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim() } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

$headers = @{ Authorization = "Bearer $env:RENDER_API_KEY"; Accept = 'application/json' }
$servicios = @{
    'apigestor'      = 'srv-dc2e4i6k1f9s73fn0sv0'
    'gestor-cliente' = 'srv-dc2e4i6k1f9s73fn0t00'
}
$cuerpo = @{ autoDeploy = 'no'; serviceDetails = @{ healthCheckPath = '/actuator/health' } } | ConvertTo-Json -Depth 3

foreach ($nombre in $servicios.Keys) {
    $id = $servicios[$nombre]
    $r = Invoke-RestMethod -Method Patch -Uri "https://api.render.com/v1/services/$id" -Headers $headers -ContentType 'application/json' -Body $cuerpo
    Write-Host ("{0}: autoDeploy={1} | healthCheckPath={2}" -f $nombre, $r.autoDeploy, $r.serviceDetails.healthCheckPath) -ForegroundColor Green
}
