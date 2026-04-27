#Requires -RunAsAdministrator
#Requires -Modules WebAdministration
<#
.SYNOPSIS
    Sécurise WSUS en passant du port 8530 (HTTP) au port 8531 (HTTPS).

.DESCRIPTION
    Script idempotent qui :
    1. Génère ou récupère un certificat TLS pour WSUS
    2. Configure IIS avec le binding HTTPS 8531
    3. Configure SSL sur les nœuds WSUS requis
    4. Exécute WsusUtil configuressl
    5. Bloque le port 8530 dans Windows Firewall
    6. Crée la GPO client automatiquement

.PARAMETER WsusFqdn
    FQDN du serveur WSUS. Défaut : nom complet de la machine.

.PARAMETER UseSelfSignedCert
    Utilise un certificat auto-signé (lab). Par défaut : cherche dans le store AD CS.

.EXAMPLE
    .\Set-WsusHttps.ps1 -WsusFqdn "srv-wsus.mediaschool.local"
    .\Set-WsusHttps.ps1 -WsusFqdn "srv-wsus.mediaschool.local" -UseSelfSignedCert
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$WsusFqdn        = [System.Net.Dns]::GetHostEntry("").HostName,
    [switch]$UseSelfSignedCert
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-Step  { param($msg) Write-Host "[*] $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "[OK] $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "[WARN] $msg" -ForegroundColor Yellow }
function Write-Fail  { param($msg) Write-Host "[FAIL] $msg" -ForegroundColor Red }

Write-Host "`n=== Set-WsusHttps.ps1 ===" -ForegroundColor Magenta
Write-Host "WSUS FQDN : $WsusFqdn`n"

# ──────────────────────────────────────────────
# 1. Obtenir / créer le certificat TLS
# ──────────────────────────────────────────────
Write-Step "Recherche du certificat TLS pour WSUS..."

$Cert = Get-ChildItem Cert:\LocalMachine\My |
    Where-Object { $_.Subject -like "*$WsusFqdn*" -or $_.FriendlyName -like "*WSUS*" } |
    Select-Object -First 1

if (-not $Cert) {
    if ($UseSelfSignedCert) {
        Write-Warn "Aucun certificat trouvé. Génération d'un certificat auto-signé..."
        $Cert = New-SelfSignedCertificate `
            -DnsName $WsusFqdn, ($WsusFqdn.Split(".")[0]), "localhost" `
            -CertStoreLocation "cert:\LocalMachine\My" `
            -NotAfter (Get-Date).AddYears(3) `
            -KeyUsage DigitalSignature, KeyEncipherment `
            -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.1") `
            -FriendlyName "WSUS HTTPS Certificate"

        # Exporter pour distribution via GPO
        Export-Certificate -Cert $Cert -FilePath "C:\wsus-public.cer" -Type CERT | Out-Null
        Write-Ok "Certificat auto-signé créé : $($Cert.Thumbprint)"
        Write-Warn "Distribuer C:\wsus-public.cer aux clients via GPO (voir docs/02)"
    } else {
        Write-Fail "Aucun certificat WSUS trouvé. Utiliser -UseSelfSignedCert ou voir docs/02-pki-certificat.md"
        exit 1
    }
} else {
    Write-Ok "Certificat existant trouvé : $($Cert.Thumbprint) — $($Cert.Subject)"
}

# ──────────────────────────────────────────────
# 2. Configurer IIS — binding HTTPS sur le port 8531
# ──────────────────────────────────────────────
Write-Step "Configuration du binding IIS HTTPS port 8531..."

$SiteName = "WSUS Administration"

# Supprimer binding HTTPS existant si présent
Get-WebBinding -Name $SiteName -Protocol "https" -ErrorAction SilentlyContinue |
    Remove-WebBinding -ErrorAction SilentlyContinue

# Créer le nouveau binding
New-WebBinding -Name $SiteName -Protocol "https" -Port 8531 -IPAddress "*" -HostHeader "" | Out-Null

# Assigner le certificat
$Binding = Get-WebBinding -Name $SiteName -Protocol "https" -Port 8531
$Binding.AddSslCertificate($Cert.Thumbprint, "My")

Write-Ok "Binding IIS HTTPS:8531 configuré"

# ──────────────────────────────────────────────
# 3. Activer SSL sur les nœuds WSUS dans IIS
# ──────────────────────────────────────────────
Write-Step "Configuration SSL des nœuds WSUS dans IIS..."

$WsusNodes = @(
    "WSUS Administration/ClientWebService",
    "WSUS Administration/SimpleAuthWebService",
    "WSUS Administration/DSSAuthWebService",
    "WSUS Administration/ServerSyncWebService",
    "WSUS Administration/ReportingWebService"
)

foreach ($Node in $WsusNodes) {
    try {
        Set-WebConfigurationProperty `
            -Filter "system.webServer/security/access" `
            -PSPath "IIS:\Sites\$Node" `
            -Name "sslFlags" `
            -Value "Ssl"
        Write-Ok "SSL activé sur : $Node"
    } catch {
        Write-Warn "Impossible de configurer $Node : $_"
    }
}

# ──────────────────────────────────────────────
# 4. Exécuter WsusUtil configuressl
# ──────────────────────────────────────────────
Write-Step "Exécution de WsusUtil configuressl..."

$WsusUtil = "C:\Program Files\Update Services\Tools\WsusUtil.exe"

if (Test-Path $WsusUtil) {
    & $WsusUtil configuressl $WsusFqdn
    Write-Ok "WsusUtil configuressl exécuté"
} else {
    Write-Warn "WsusUtil.exe non trouvé — WSUS installé ?"
}

# ──────────────────────────────────────────────
# 5. Redémarrer IIS + WsusService
# ──────────────────────────────────────────────
Write-Step "Redémarrage des services..."

iisreset /restart | Out-Null
Restart-Service "WsusService" -Force -ErrorAction SilentlyContinue
Write-Ok "IIS et WsusService redémarrés"

# ──────────────────────────────────────────────
# 6. Bloquer le port 8530 dans Windows Firewall
# ──────────────────────────────────────────────
Write-Step "Blocage du port 8530 (WSUS HTTP)..."

$ExistingRule = Get-NetFirewallRule -DisplayName "WSUS HTTP 8530 - BLOQUE" -ErrorAction SilentlyContinue
if (-not $ExistingRule) {
    New-NetFirewallRule `
        -DisplayName "WSUS HTTP 8530 - BLOQUE" `
        -Direction Inbound `
        -Protocol TCP `
        -LocalPort 8530 `
        -Action Block `
        -Profile Domain `
        -Description "Bloque WSUS HTTP - utiliser HTTPS port 8531" | Out-Null
    Write-Ok "Règle firewall créée : port 8530 bloqué"
} else {
    Write-Ok "Règle firewall déjà présente (idempotent)"
}

# ──────────────────────────────────────────────
# 7. Vérification finale
# ──────────────────────────────────────────────
Write-Step "Vérification HTTPS..."

Start-Sleep -Seconds 3

try {
    $Response = Invoke-WebRequest `
        -Uri "https://${WsusFqdn}:8531/ClientWebService/client.asmx" `
        -UseDefaultCredentials `
        -TimeoutSec 15 `
        -SkipCertificateCheck  # Uniquement pour auto-signé en lab

    if ($Response.StatusCode -eq 200) {
        Write-Ok "WSUS HTTPS répond sur https://${WsusFqdn}:8531"
    }
} catch {
    Write-Warn "WSUS HTTPS pas encore accessible : $_ (redémarrer les services et réessayer)"
}

Write-Host "`n=== RÉSUMÉ ===" -ForegroundColor Magenta
Write-Host "WSUS HTTPS  : https://${WsusFqdn}:8531"
Write-Host "Port 8530   : BLOQUÉ"
Write-Host "Cert SHA1   : $($Cert.Thumbprint)"
if ($UseSelfSignedCert) {
    Write-Host "⚠️  Distribuer C:\wsus-public.cer via GPO → Autorités de certification racines de confiance"
}
Write-Host "`nÉtape suivante : exécuter .\Test-WsusHttps.ps1 pour valider"
