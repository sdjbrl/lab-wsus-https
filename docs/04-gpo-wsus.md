# 04 — GPO : Pointer les clients vers WSUS HTTPS

## Paramètres GPO à configurer

`Group Policy Management Console → GPO WSUS-Clients (à créer ou modifier)`

Chemin : `Configuration ordinateur → Modèles d'administration → Composants Windows → Windows Update`

| Paramètre GPO | Valeur | Description |
|---|---|---|
| Spécifier l'emplacement du service de mise à jour Microsoft sur l'intranet | Activé | Active WSUS interne |
| URL du service de mise à jour | `https://srv-wsus.mediaschool.local:8531` | **HTTPS port 8531** |
| URL des statistiques du serveur intranet | `https://srv-wsus.mediaschool.local:8531` | Même URL |
| Configurer les mises à jour automatiques | Activé | |
| → Configurer la mise à jour automatique | 4 - Téléchargement auto + notification install | |
| → Heure d'installation planifiée - Jour | 0 - Chaque jour | |
| → Heure d'installation planifiée - Heure | 03:00 | Nuit pour éviter les interruptions |
| Pas de redémarrage automatique... | Activé | Ne pas forcer le redémarrage pendant les heures ouvrées |
| Fréquence des détections auto | Activé → 22 heures | Recherche de MAJ toutes les 22h |

---

## Créer la GPO via PowerShell

```powershell
Import-Module GroupPolicy

$GpoName = "WSUS-HTTPS-Clients"
$Domain  = "mediaschool.local"
$WsusUrl = "https://srv-wsus.mediaschool.local:8531"

# Créer la GPO
$Gpo = New-GPO -Name $GpoName -Domain $Domain -Comment "Configuration WSUS HTTPS pour les clients du domaine"

# Paramètre : URL du serveur WSUS
Set-GPRegistryValue -Name $GpoName -Key "HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate" `
    -ValueName "WUServer"    -Type String -Value $WsusUrl
Set-GPRegistryValue -Name $GpoName -Key "HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate" `
    -ValueName "WUStatusServer" -Type String -Value $WsusUrl

# Activer l'utilisation de WSUS interne
Set-GPRegistryValue -Name $GpoName -Key "HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate\AU" `
    -ValueName "UseWUServer" -Type DWord -Value 1

# Configurer les mises à jour automatiques (4 = téléchargement auto, notification install)
Set-GPRegistryValue -Name $GpoName -Key "HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate\AU" `
    -ValueName "AUOptions"   -Type DWord -Value 4

# Heure d'installation : 3h du matin
Set-GPRegistryValue -Name $GpoName -Key "HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate\AU" `
    -ValueName "ScheduledInstallDay"  -Type DWord -Value 0  # Tous les jours
Set-GPRegistryValue -Name $GpoName -Key "HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate\AU" `
    -ValueName "ScheduledInstallTime" -Type DWord -Value 3  # 3h00

# Lier la GPO au domaine (ou à une OU spécifique)
New-GPLink -Name $GpoName -Target "DC=mediaschool,DC=local" -LinkEnabled Yes

Write-Host "✅ GPO '$GpoName' créée et liée au domaine"
Write-Host "   URL WSUS : $WsusUrl"
```

---

## Forcer l'application et vérifier sur un client

```powershell
# Sur un poste client (CLIENT-WIN11), forcer la mise à jour des GPO
gpupdate /force

# Vérifier que le registre pointe bien vers WSUS HTTPS
$WsusReg = Get-ItemProperty "HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate" -ErrorAction SilentlyContinue
Write-Host "WUServer   : $($WsusReg.WUServer)"
Write-Host "UseWUServer: $((Get-ItemProperty 'HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate\AU').UseWUServer)"

# Vérifier la connexion à WSUS
wuauclt /detectnow
# Ou sur Windows 10/11 :
UsoClient StartScan

# Voir les logs Windows Update
Get-WinEvent -LogName "Microsoft-Windows-WindowsUpdateClient/Operational" -MaxEvents 20 |
    Where-Object {$_.Message -like "*wsus*"} |
    Select-Object TimeCreated, Message
```

---

## ➡️ Suite : `05-recette.md`
