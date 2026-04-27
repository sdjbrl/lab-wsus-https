#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Valide la configuration WSUS HTTPS.
.EXAMPLE
    .\Test-WsusHttps.ps1 -WsusFqdn "srv-wsus.mediaschool.local"
#>
param([string]$WsusFqdn = [System.Net.Dns]::GetHostEntry("").HostName)

$Pass = 0; $Fail = 0

function Test-Result {
    param([bool]$OK, [string]$Msg)
    if ($OK) { Write-Host "[PASS] $Msg" -ForegroundColor Green; $script:Pass++ }
    else      { Write-Host "[FAIL] $Msg" -ForegroundColor Red;   $script:Fail++ }
}

Write-Host "`n=== Tests WSUS HTTPS ===" -ForegroundColor Cyan

# 1. Certificat présent
$Cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object {$_.Subject -like "*$WsusFqdn*"} | Select-Object -First 1
Test-Result ($null -ne $Cert) "Certificat TLS présent dans le store Machine ($($Cert.Thumbprint))"

# 2. Binding IIS HTTPS:8531
$Binding = Get-WebBinding -Name "WSUS Administration" -Protocol "https" -Port 8531 -ErrorAction SilentlyContinue
Test-Result ($null -ne $Binding) "Binding IIS HTTPS:8531 configuré"

# 3. WSUS répond en HTTPS
try {
    $r = Invoke-WebRequest "https://${WsusFqdn}:8531/ClientWebService/client.asmx" -UseDefaultCredentials -TimeoutSec 10 -SkipCertificateCheck
    Test-Result ($r.StatusCode -eq 200) "WSUS répond HTTPS 200 sur port 8531"
} catch { Test-Result $false "WSUS HTTPS non accessible : $_" }

# 4. Port 8530 bloqué
$Port8530 = netstat -an | Select-String "8530" | Select-String "LISTENING"
Test-Result ($null -eq $Port8530) "Port 8530 non en écoute (HTTP désactivé)"

# 5. Règle firewall 8530
$FwRule = Get-NetFirewallRule -DisplayName "WSUS HTTP 8530 - BLOQUE" -ErrorAction SilentlyContinue
Test-Result ($null -ne $FwRule -and $FwRule.Enabled) "Règle Firewall blocage port 8530 active"

# 6. Registre client (si sur un client)
$WuServer = (Get-ItemProperty "HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate" -ErrorAction SilentlyContinue).WUServer
Test-Result ($WuServer -like "https://*:8531*") "Registre WUServer pointe vers HTTPS:8531 ($WuServer)"

Write-Host "`n=== BILAN : PASS=$Pass | FAIL=$Fail ===" -ForegroundColor $(if ($Fail -eq 0) {"Green"} else {"Red"})
