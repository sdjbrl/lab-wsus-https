# 01 — La faille WSUS HTTP (port 8530)

## Démonstration de l'attaque

> Ce document explique le risque concret. Pour la démo en lab, **n'utilise jamais ces techniques en dehors de ton environnement de test**.

### Contexte

Par défaut, WSUS utilise **HTTP sur le port 8530**. Cela signifie que toute la communication entre les clients Windows et le serveur WSUS est en clair, sans chiffrement ni signature des métadonnées de mise à jour.

### Vecteur d'attaque : MITM + WSUSpect

L'attaque [WSUSpect](https://www.securityfocus.com/archive/1/534605) (présentée en 2015) exploite précisément cette faiblesse :

```
1. Attaquant fait un ARP poisoning → se place entre le client et WSUS
2. Client demande la liste des mises à jour : GET http://wsus:8530/...
3. Attaquant intercepte et modifie la réponse
4. Client télécharge une "mise à jour" qui est en réalité un malware
5. Windows installe le malware avec les droits SYSTEM
```

### Ce que voit Wireshark sur le réseau (port 8530)

```
GET /ClientWebService/client.asmx HTTP/1.1
Host: srv-wsus.mediaschool.local:8530
...

HTTP/1.1 200 OK
Content-Type: text/xml
...
<UpdateID>...</UpdateID>
<Title>Mise à jour de sécurité KB5034441</Title>
<HandlerID>WindowsUpdateInstaller</HandlerID>
<DownloadURL>http://srv-wsus:8530/Content/...</DownloadURL>
```

**Tout est en clair. L'attaquant peut modifier `DownloadURL` pour pointer vers son propre exécutable.**

### Impact

- Installation silencieuse de malware avec droits **SYSTEM**
- Pas de notification à l'utilisateur (c'est une "mise à jour Windows")
- Persistance garantie sur tous les postes du domaine
- **Toute la flotte est compromise en une seule attaque**

---

## Pourquoi Windows ne détecte pas la substitution ?

WSUS HTTP ne vérifie **pas** l'intégrité des métadonnées de mise à jour (la liste des mises à jour disponibles). Il vérifie bien la signature des binaires `.msu` mais l'attaquant peut cibler les scripts `.cmd` ou les handlers qui ne sont pas tous signés Authenticode.

Avec WSUS **HTTPS** :
- Les métadonnées sont transmises dans un tunnel TLS chiffré
- L'attaquant ne peut pas modifier la réponse sans invalider le certificat TLS
- L'attaque WSUSpect devient impossible

---

## ➡️ Suite : `02-pki-certificat.md`
