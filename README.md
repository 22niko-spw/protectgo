<p align="center"><img src="docs/logo.svg" width="128" alt="Logo de ProtectGo : une valise orange en forme de bouclier"></p>

<h1 align="center">ProtectGo</h1>

<p align="center">Protège ton Mac sur les wifi publics, en un clic depuis le centre de contrôle.</p>

<p align="center">Français · <a href="README.en.md">English</a></p>

Dans un train, un café ou un hôtel, les autres appareils du réseau peuvent essayer de joindre ton Mac. ProtectGo bloque les connexions entrantes non essentielles, arrête tes bases Supabase locales, ouvre ton VPN et te dit ce qu'il reste à corriger.

## Ce que fait l'interrupteur

| Activer | Désactiver |
|---|---|
| Bloque les connexions entrantes non essentielles et active le mode furtif | Remet le pare-feu dans l'état trouvé avant l'activation |
| Arrête les Supabase locaux, en gardant leurs données | Ne relance pas Supabase |
| Ouvre NordVPN, sans lancer la connexion à ta place | Ne ferme pas NordVPN |
| Affiche un bilan de sécurité | Actualise le bilan |

macOS demande ton mot de passe quand le pare-feu doit changer. ProtectGo ne le voit jamais.

## Installer

Il te faut :

- macOS 26 ou plus récent ;
- Xcode 26 ou plus récent ;
- un certificat « Apple Development » : dans Xcode, ajoute ton compte Apple (gratuit) dans Settings › Accounts, puis Manage Certificates.

NordVPN et Docker Desktop sont facultatifs.

Depuis le dossier du projet :

```bash
./build.sh
```

Le script compile l'app, lance ses tests et l'installe dans `~/Applications`. Ouvre ensuite ProtectGo une première fois.

### Ajouter l'interrupteur

1. Ouvre le centre de contrôle, puis **Modifier les commandes**.
2. Cherche **ProtectGo** et ajoute-le.

## Utiliser

1. Avant de rejoindre un wifi public, clique sur l'interrupteur et entre ton mot de passe.
2. Connecte ton VPN.
3. Lis le bilan et corrige ce qui n'est pas vert.
4. De retour sur un réseau de confiance, clique à nouveau.

L'app reste ouverte tant que la protection est active, même fenêtre fermée. C'est elle qui surveille le pare-feu.

| L'interrupteur affiche | Cela veut dire |
|---|---|
| **Entrées bloquées** | Le pare-feu bloque les connexions entrantes non essentielles. Cela ne dit rien du VPN. |
| **Désactivé** | Le blocage total n'est pas actif. |
| **Non vérifié** | L'app est fermée ou n'arrive pas à lire le pare-feu. Il peut être actif, mais personne ne le surveille. |

## Comprendre le bilan

| Ligne | Ce qui est vérifié |
|---|---|
| Pare-feu | Le blocage total et le mode furtif |
| VPN | Le trafic IPv4 et IPv6 passe par le tunnel, et aucune route ne le contourne |
| Supabase | Aucune base locale ne tourne |
| Ports TCP | Les services de ton Mac ouverts sur le réseau |
| Disque | Le chiffrement FileVault |
| Verrouillage | Le délai avant la demande du mot de passe après la veille |
| Sauvegarde | Les projets git de `~/Projets` sont commités et poussés |

Le pare-feu, le VPN et les ports sont revérifiés toutes les 10 secondes. Le reste l'est à l'ouverture, à chaque bascule et avec **Actualiser**.

Pour obtenir le bilan dans le Terminal, sans rien modifier :

```bash
~/Applications/ProtectGo.app/Contents/MacOS/ProtectGo --audit
```

## Ce que ProtectGo ne protège pas

- **Les connexions sortantes :** il ne protège ni des faux sites, ni d'un logiciel malveillant déjà installé.
- **Le VPN :** il est ouvert et vérifié, mais c'est à toi de le connecter. Les fuites DNS ne sont pas détectées, et une route directe vers une seule adresse publique est acceptée, car un VPN peut en avoir besoin.
- **Les ports UDP :** ils ne sont pas vérifiés. Pour les services système, seuls ceux listés dans `App/SystemServices.swift` le sont.
- **Docker :** ses ports sont bloqués par le pare-feu, mais restent en orange. Lors d'un essai depuis le Mac, la toute première connexion est passée pendant que le pare-feu enregistrait Docker. Docker Desktop relance aussi les conteneurs qui tournaient à sa dernière fermeture : ferme-le si tu ne t'en sers pas.

## Règles de sécurité du code

- Une vérification qui échoue donne un avertissement, jamais un résultat vert.
- Rien de ce qui se trouve dans un projet n'est exécuté : ni hooks, ni filtres, ni fsmonitor de git, ni CLI locale.
- Les volumes Docker ne sont jamais supprimés.
- La demande de mot de passe prévient quand le pare-feu va être complètement éteint.
- Si l'app plante, un second processus retire l'état « Entrées bloquées ». Rien de permanent n'est installé.
- `build.sh` refuse d'installer une version débogable.

## En cas de problème

| Problème | Solution |
|---|---|
| L'interrupteur affiche « Non vérifié » | Ouvre ProtectGo. |
| ProtectGo n'apparaît pas dans le centre de contrôle | Ouvre l'app une fois, puis rouvre **Modifier les commandes**. |
| Le partage de fichiers ou d'écran ne marche plus | C'est l'effet du blocage. Désactive ProtectGo sur un réseau de confiance. |
| Un Supabase ne répond plus | Il a été arrêté à l'activation. Relance `supabase start` dans son projet. |

## Développer

```bash
./build.sh --no-install
```

Cette commande compile et lance les tests, sans installer l'app.

| Dossier | Contenu |
|---|---|
| `App/` | L'app, ses vérifications, ses tests et son icône |
| `Control/` | L'interrupteur du centre de contrôle, isolé par macOS (sandbox) |
| `Shared/` | Le code commun aux deux |
| `Config/` | Les réglages et les droits de l'interrupteur |
| `docs/` | Le logo |

L'app s'appelait d'abord « Mode voyage ». Ses identifiants internes (`com.niko.modevoyage`) gardent ce nom, pour conserver les réglages et l'interrupteur déjà placé.
