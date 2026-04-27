# 🔒 lab-wsus-https

> Lab BTS SIO SISR — Sécurisation de WSUS : passer du port 8530 (HTTP clair) au port **8531 (HTTPS)** via un certificat PKI interne et une GPO de déploiement automatique.

---

## 🎯 Objectifs pédagogiques

- Comprendre pourquoi **WSUS sur HTTP est une faille critique** (injection de mises à jour)
- Configurer WSUS pour utiliser **SSL/TLS (port 8531)**
- Déployer un certificat interne via la PKI d'entreprise (AD CS)
- Créer la **GPO** qui pointe tous les clients vers le bon endpoint WSUS HTTPS
- Automatiser toute la configuration via un script **PowerShell idempotent**

---

## 🚨 Le problème — WSUS HTTP (port 8530)

```
Client Windows  ──[HTTP clair port 8530]──▶  Serveur WSUS
                                               ↓
                      🔓 Attaquant MITM peut injecter :
                      - Des mises à jour malveillantes
                      - Des exécutables signés modifiés
                      - Bloquer des correctifs de sécurité critiques
```

**Scénario d'attaque réel** :
Un attaquant sur le réseau interne fait une attaque ARP poisoning, se place entre le client et WSUS, et substitue un correctif légitime par un exécutable malveillant. WSUS HTTP n'a aucun mécanisme pour détecter cette substitution.

> 🔑 **Question E5 probable** : "Dans votre projet Windows Server, WSUS utilise le port 8530. Pourquoi est-ce un problème ?"
> Réponse : "Le port 8530 est HTTP non chiffré. Un attaquant MITM peut intercepter et substituer les mises à jour. La correction est de configurer WSUS en HTTPS sur le port 8531 avec un certificat interne."

---

## 🗺️ Architecture

```
[Clients Windows]
10.0.100.x
     │
     │ HTTPS port 8531
     │ (GPO : WUServer = https://srv-wsus.mediaschool.local:8531)
     ▼
[SRV-WSUS / SRV-DC1]
Windows Server 2022
WSUS + IIS + Certificat TLS interne
     │
     │ HTTPS
     ▼
[Microsoft Update]
Téléchargement des mises à jour
```

---

## 📁 Structure du repo

```
lab-wsus-https/
├── README.md
├── docs/
│   ├── 01-faille-wsus-http.md       ← Démonstration de la faille
│   ├── 02-pki-certificat.md         ← Générer un certificat interne (AD CS)
│   ├── 03-wsus-https-config.md      ← Configurer WSUS en HTTPS
│   ├── 04-gpo-wsus.md               ← GPO clients → WSUS HTTPS
│   └── 05-recette.md                ← Tests de validation
├── scripts/
│   ├── Set-WsusHttps.ps1            ← Script PowerShell idempotent (TOUT EN UN)
│   └── Test-WsusHttps.ps1           ← Script de validation
└── configs/
    └── wsus-gpo-settings.md         ← Tableau des paramètres GPO
```

---

## 🚀 Démarrage rapide

```powershell
# Sur SRV-WSUS (Windows Server 2022), en tant qu'Administrateur
# Cloner le repo puis exécuter le script tout-en-un

git clone https://github.com/sdjbrl/lab-wsus-https.git
cd lab-wsus-https\scripts

# ATTENTION : lire le script avant de l'exécuter !
# Ajuster les variables en haut du script ($WsusFqdn, $CertTemplate, etc.)
.\Set-WsusHttps.ps1
```

---

## 📚 Ordre de lecture recommandé

1. `docs/01-faille-wsus-http.md` — Comprendre le risque
2. `docs/02-pki-certificat.md` — Obtenir un certificat TLS interne
3. `docs/03-wsus-https-config.md` — Configurer WSUS + IIS
4. `docs/04-gpo-wsus.md` — Déployer la GPO clients
5. `docs/05-recette.md` — Valider

---

## 🔗 Compétences BTS SIO SISR couvertes

| Compétence | Description |
|------------|-------------|
| B2.2 | Déploiement et configuration de services (WSUS, IIS, PKI) |
| B3.3 | Sécuriser les équipements — protection des postes clients |
| B3.4 | Garantir l'intégrité (mises à jour non altérables) |
