# 03 — Configurer WSUS en HTTPS

## Vue d'ensemble

La configuration WSUS HTTPS implique 3 étapes :
1. **IIS** : lier le site WSUS au certificat TLS sur le port 8531
2. **WSUS** : configurer SSL sur les nœuds spécifiques
3. **WsusUtil** : exécuter `configuressl` pour finaliser

---

## Étape 1 — Configurer IIS pour HTTPS

```powershell
# Importer le module WebAdministration
Import-Module WebAdministration

# Récupérer le thumbprint du certificat WSUS
$Cert = Get-ChildItem Cert:\LocalMachine\My | 
    Where-Object {$_.Subject -like "*wsus*" -or $_.FriendlyName -like "*WSUS*"} |
    Select-Object -First 1

if (-not $Cert) {
    Write-Error "Certificat WSUS non trouvé. Voir docs/02-pki-certificat.md"
    exit 1
}

Write-Host "Certificat trouvé : $($Cert.Thumbprint) — $($Cert.Subject)"

# Créer le binding HTTPS sur le port 8531 pour le site WSUS Administration
$SiteName = "WSUS Administration"
$Port     = 8531
$Hostname = ""

# Supprimer le binding HTTPS existant s'il y en a un
Get-WebBinding -Name $SiteName -Protocol "https" | Remove-WebBinding

# Créer le nouveau binding HTTPS
New-WebBinding -Name $SiteName -Protocol "https" -Port $Port -IPAddress "*" -HostHeader $Hostname

# Assigner le certificat au binding
$Binding = Get-WebBinding -Name $SiteName -Protocol "https" -Port $Port
$Binding.AddSslCertificate($Cert.Thumbprint, "My")

Write-Host "✅ IIS : binding HTTPS configuré sur le port $Port"
```

---

## Étape 2 — Configurer SSL dans WSUS (Console)

Dans la console WSUS :

1. `Options → Update Source and Proxy Server`
2. **Ne pas** changer ici — cette option est pour les mises à jour depuis Microsoft Update

Ensuite, dans IIS Manager :

`Sites → WSUS Administration → SSL Settings`

Cocher : **Require SSL** sur les chemins suivants (PAS sur la racine entière) :
- `/ClientWebService`
- `/SimpleAuthWebService`
- `/DSSAuthWebService`
- `/ServerSyncWebService`
- `/ReportingWebService`
- `/SelfUpdate`

> ⚠️ Ne pas mettre Require SSL sur la racine `/` sinon la console d'administration ne fonctionne plus.

---

## Étape 3 — Exécuter WsusUtil configuressl

```powershell
# WsusUtil configuressl est LA commande qui finalise la config HTTPS
# Elle met à jour la base WSUS avec le nouveau nom/port

$WsusUtilPath = "C:\Program Files\Update Services\Tools\WsusUtil.exe"
$WsusFqdn     = "srv-wsus.mediaschool.local"

if (-not (Test-Path $WsusUtilPath)) {
    Write-Error "WsusUtil.exe non trouvé. WSUS est-il installé ?"
    exit 1
}

# Configurer HTTPS
& $WsusUtilPath configuressl $WsusFqdn

Write-Host "✅ WsusUtil configuressl exécuté pour $WsusFqdn"
```

---

## Étape 4 — Redémarrer les services

```powershell
# Redémarrer IIS et le service WSUS
iisreset /restart
Restart-Service -Name "WsusService" -Force

Write-Host "✅ IIS et WsusService redémarrés"
```

---

## Vérification

```powershell
# Tester l'accès HTTPS à WSUS depuis le serveur lui-même
$Uri = "https://srv-wsus.mediaschool.local:8531/ClientWebService/client.asmx"

try {
    $Response = Invoke-WebRequest -Uri $Uri -UseDefaultCredentials -TimeoutSec 10
    if ($Response.StatusCode -eq 200) {
        Write-Host "✅ WSUS HTTPS répond sur le port 8531"
    }
} catch {
    Write-Host "❌ WSUS HTTPS non accessible : $_"
}

# Vérifier que le port 8530 n'est plus utilisé (optionnel : le bloquer)
$Port8530 = netstat -an | Select-String ":8530"
if ($Port8530) {
    Write-Host "⚠️  Port 8530 encore ouvert — envisager de le fermer via le firewall Windows"
} else {
    Write-Host "✅ Port 8530 fermé"
}
```

---

## Bloquer le port 8530 via Windows Firewall

```powershell
# Bloquer explicitement le port 8530 (WSUS HTTP)
New-NetFirewallRule `
    -DisplayName "WSUS HTTP 8530 - BLOQUE" `
    -Direction Inbound `
    -Protocol TCP `
    -LocalPort 8530 `
    -Action Block `
    -Profile Domain `
    -Description "Bloque WSUS HTTP - utiliser HTTPS port 8531"

Write-Host "✅ Port 8530 bloqué par le pare-feu Windows"
```

---

## ➡️ Suite : `04-gpo-wsus.md`
