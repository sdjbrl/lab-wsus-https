# Paramètres GPO WSUS — Référence

## Chemin GPO
`Configuration ordinateur → Modèles d'administration → Composants Windows → Windows Update`

## Clés de registre appliquées

| Chemin registre | Valeur | Type | Description |
|---|---|---|---|
| `HKLM\...\WindowsUpdate\WUServer` | `https://srv-wsus.mediaschool.local:8531` | REG_SZ | URL WSUS HTTPS |
| `HKLM\...\WindowsUpdate\WUStatusServer` | `https://srv-wsus.mediaschool.local:8531` | REG_SZ | URL stats WSUS |
| `HKLM\...\WindowsUpdate\AU\UseWUServer` | `1` | REG_DWORD | Active WSUS interne |
| `HKLM\...\WindowsUpdate\AU\AUOptions` | `4` | REG_DWORD | 4 = téléchargement auto |
| `HKLM\...\WindowsUpdate\AU\ScheduledInstallDay` | `0` | REG_DWORD | 0 = chaque jour |
| `HKLM\...\WindowsUpdate\AU\ScheduledInstallTime` | `3` | REG_DWORD | 3h00 |

## Valeurs AUOptions

| Valeur | Comportement |
|---|---|
| 2 | Notifier avant téléchargement et installation |
| 3 | Téléchargement auto, notifier avant installation |
| **4** | **Téléchargement auto, installation planifiée** ← recommandé |
| 5 | Laisser l'administrateur local choisir |

## Distribuer le certificat auto-signé via GPO

`Configuration ordinateur → Paramètres Windows → Paramètres de sécurité → Stratégies de clé publique → Autorités de certification racines de confiance`

→ Importer `C:\wsus-public.cer`
