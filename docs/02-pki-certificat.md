# 02 — Générer un Certificat TLS interne (AD CS)

## Méthode 1 — Via AD CS (Active Directory Certificate Services)

> Recommandée si tu as une PKI d'entreprise (AD CS installé sur le domaine).

### Demander un certificat depuis le serveur WSUS

```powershell
# Sur SRV-WSUS, en tant qu'Administrateur du domaine

# Créer une demande de certificat pour WSUS
$CertRequest = @"
[Version]
Signature = "$Windows NT$"

[NewRequest]
Subject = "CN=srv-wsus.mediaschool.local"
KeySpec = 1
KeyLength = 2048
Exportable = TRUE
MachineKeySet = TRUE
SMIME = FALSE
PrivateKeyArchive = FALSE
UserProtected = FALSE
UseExistingKeySet = FALSE
ProviderName = "Microsoft RSA SChannel Cryptographic Provider"
ProviderType = 12
RequestType = CMC
KeyUsage = 0xa0

[EnhancedKeyUsageExtension]
OID = 1.3.6.1.5.5.7.3.1 ; Server Authentication

[Extensions]
2.5.29.17 = "{text}"
_continue_ = "dns=srv-wsus.mediaschool.local&"
_continue_ = "dns=srv-wsus&"
"@

$CertRequest | Out-File -FilePath "C:\wsus-cert-request.inf" -Encoding ASCII

# Générer le fichier de demande (.req)
certreq -new "C:\wsus-cert-request.inf" "C:\wsus-cert.req"

# Soumettre la demande à la CA du domaine
certreq -submit -attrib "CertificateTemplate:WebServer" "C:\wsus-cert.req" "C:\wsus-cert.cer"

# Installer le certificat
certreq -accept "C:\wsus-cert.cer"
```

---

## Méthode 2 — Certificat auto-signé (lab sans AD CS)

> Utilisée quand tu n'as pas de PKI. Le certificat auto-signé doit être distribué aux clients via GPO.

```powershell
# Créer un certificat auto-signé pour WSUS
$Cert = New-SelfSignedCertificate `
    -DnsName "srv-wsus.mediaschool.local", "srv-wsus", "localhost" `
    -CertStoreLocation "cert:\LocalMachine\My" `
    -NotAfter (Get-Date).AddYears(3) `
    -KeyUsage DigitalSignature, KeyEncipherment `
    -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.1") `
    -FriendlyName "WSUS HTTPS Certificate"

Write-Host "Certificat créé : $($Cert.Thumbprint)"

# Exporter le certificat public (sans clé privée) pour les clients
Export-Certificate `
    -Cert $Cert `
    -FilePath "C:\wsus-public.cer" `
    -Type CERT

Write-Host "Certificat public exporté : C:\wsus-public.cer"
Write-Host "⚠️  Ce fichier doit être distribué aux clients via GPO"
```

---

## Distribuer le certificat aux clients via GPO

> Que tu utilises AD CS ou auto-signé, les clients doivent faire confiance à ton certificat WSUS.

`Group Policy Management → Default Domain Policy (ou GPO dédiée WSUS)`

```
Configuration ordinateur
└── Paramètres Windows
    └── Paramètres de sécurité
        └── Stratégies de clé publique
            └── Autorités de certification racines de confiance
                └── Importer → wsus-public.cer (ou le cert CA si AD CS)
```

---

## Vérifier le certificat installé

```powershell
# Sur SRV-WSUS — Vérifier que le certificat est dans le store Machine
Get-ChildItem Cert:\LocalMachine\My | Where-Object {$_.Subject -like "*wsus*"}

# Résultat attendu :
# Thumbprint                                Subject
# ----------                                -------
# A1B2C3D4...                               CN=srv-wsus.mediaschool.local
```

---

## ➡️ Suite : `03-wsus-https-config.md`
