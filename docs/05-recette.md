# 05 — Recette de validation WSUS HTTPS

## Objectif

Valider de bout en bout que WSUS est bien passé en HTTPS et que le port 8530 HTTP est inaccessible.

---

## Checklist de recette

### Sur le serveur WSUS (SRV-WSUS)

| # | Test | Commande | Résultat attendu |
|---|------|----------|-----------------|
| 1 | Binding IIS HTTPS | `Get-WebBinding -Name "WSUS Administration" -Protocol https` | Port 8531 affiché |
| 2 | Certificat TLS | `Get-ChildItem Cert:\LocalMachine\My` | Certificat avec SAN = FQDN WSUS |
| 3 | WSUS HTTPS | `Invoke-WebRequest https://srv-wsus:8531/ClientWebService/client.asmx` | StatusCode 200 |
| 4 | Port 8530 fermé | `netstat -an \| findstr 8530` | Aucune ligne LISTENING |
| 5 | Firewall 8530 | `Get-NetFirewallRule -DisplayName "WSUS*"` | Règle bloc 8530 = Enabled |

### Sur un poste client (CLIENT-WIN11)

| # | Test | Commande | Résultat attendu |
|---|------|----------|-----------------|
| 6 | GPO appliquée | `gpresult /r \| findstr WSUS` | GPO "WSUS-HTTPS-Clients" affichée |
| 7 | Registre WUServer | `Get-ItemProperty "HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate"` | WUServer = https://srv-wsus:8531 |
| 8 | Connexion WSUS | `UsoClient StartScan` puis Event Viewer | ID 16 (recherche MAJ réussie) |
| 9 | Détection MITM bloquée | Tenter connexion HTTP `curl http://srv-wsus:8530` | Connexion refusée |

---

## Exécuter le script automatique

```powershell
# Sur SRV-WSUS
cd C:\labs\lab-wsus-https\scripts
.\Test-WsusHttps.ps1 -WsusFqdn "srv-wsus.mediaschool.local"
```

Résultat attendu : **6/6 PASS, 0 FAIL**

---

## Vérification dans la console WSUS

1. Ouvrir `Windows Server Update Services` (wsus.msc ou `mmc` + snap-in)
2. Menu **Options → Connexion au serveur**
3. Vérifier que le champ "Port" affiche **8531** et que SSL est coché
4. Aller dans **Rapports → État de synchronisation** — la sync doit fonctionner en HTTPS

---

## Simulation d'attaque WSUSpect (validation que c'est bien bloqué)

```bash
# Depuis une machine attaquante sur le même réseau
# Tentative de connexion HTTP sur 8530
curl -v http://srv-wsus.mediaschool.local:8530/selfupdate/iuident.cab
# Résultat attendu : Connection refused
```

---

## Points jury E5

> Le jury peut demander : *"Pourquoi WSUS sur HTTP est-il dangereux ?"*

**Réponse type :**
> Le port 8530 en HTTP permet une attaque de type **WSUSpect** : un attaquant sur le même réseau peut intercepter les requêtes WSUS et injecter de fausses mises à jour signées par Microsoft (les headers HTTP ne sont pas vérifiés). Passer sur le port 8531 HTTPS + certificat TLS empêche cette interception et garantit l'authenticité du canal. J'ai également bloqué le 8530 au niveau du firewall pour empêcher toute connexion de repli en clair.

---

## ✅ Lab terminé

Vous avez :
- [x] Identifié la faille WSUSpect (WSUS HTTP)
- [x] Généré ou obtenu un certificat TLS
- [x] Configuré IIS en HTTPS:8531
- [x] Exécuté WsusUtil configuressl
- [x] Bloqué le port 8530
- [x] Déployé la GPO clients vers WSUS HTTPS
- [x] Validé avec le script de recette
