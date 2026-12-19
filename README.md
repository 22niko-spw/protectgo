<p align="center"><img src="docs/logo.svg" width="128" alt="Logo de ProtectGo : une valise orange en forme de bouclier"></p>

<h1 align="center">ProtectGo</h1>

<p align="center">Protège ton Mac sur les wifi publics, en un clic depuis le centre de contrôle.</p>

<p align="center"><a href="https://22niko-spw.github.io/protectgo/">Site</a> · Français · <a href="README.en.md">English</a></p>

Dans un train, un café ou un hôtel, les autres appareils du réseau peuvent essayer de joindre ton Mac. ProtectGo bloque les connexions entrantes non essentielles, arrête tes bases Supabase locales, ouvre ton VPN et te dit ce qu'il reste à corriger. Si ton VPN se coupe en route, une notification te prévient.

L'app est en français ou en anglais. Elle suit la langue de ton Mac, et s'affiche en anglais s'il est dans une autre langue.

<p align="center"><img src="docs/app.png" width="480" alt="Fenêtre de ProtectGo : protection activée et bilan de sécurité, avec une sauvegarde à vérifier en orange"></p>

<p align="center"><sub>L'interface de l'app, avec des données d'exemple.</sub></p>

**Sommaire :** [Ce que fait l'interrupteur](#ce-que-fait-linterrupteur) · [Installer](#installer) · [Utiliser](#utiliser) · [Comprendre le bilan](#comprendre-le-bilan) · [Limites](#ce-que-protectgo-ne-protège-pas) · [Comment ça marche](#comment-ça-marche) · [Vie privée](#vie-privée) · [En cas de problème](#en-cas-de-problème) · [Désinstaller](#désinstaller) · [Développer](#développer)

## Ce que fait l'interrupteur

| Activer | Désactiver |
|---|---|
| Bloque les connexions entrantes non essentielles et active le mode furtif | Remet le pare-feu dans l'état trouvé avant l'activation |
| Arrête les Supabase locaux, en gardant leurs données | Ne relance pas Supabase |
| Ouvre ton VPN, sans lancer la connexion à ta place | Ne ferme pas ton VPN |
| Surveille ton VPN et [t'alerte](#alerte-vpn) s'il ne te protège pas | Arrête les alertes |
| Affiche un bilan de sécurité | Actualise le bilan |

Quand le pare-feu doit changer, macOS demande Touch ID ou ton mot de passe. ProtectGo ne voit ni l'un ni l'autre. Si tu as fabriqué l'app toi-même, seul le mot de passe est proposé.

## Installer

Il te faut macOS 26 ou plus récent. Une app VPN et Docker Desktop sont facultatifs. L'app est prévue pour les Mac Apple et Intel, mais n'a pas été essayée sur Intel.

### Télécharger l'app

1. Télécharge `ProtectGo-….zip` depuis la [dernière version](https://github.com/22niko-spw/protectgo/releases/latest).
2. Ouvre le zip et glisse **ProtectGo** dans le dossier **Applications**.
3. Ouvre l'app et confirme si macOS te le demande. Elle a été vérifiée par Apple.

Pour mettre à jour, quitte ProtectGo avec ⌘Q, puis remplace l'app par la nouvelle version. Tes réglages sont conservés.

ProtectGo n'est pas sur l'App Store : Apple y interdit aux apps de demander les droits administrateur, nécessaires pour modifier le pare-feu.

### Ajouter l'interrupteur

1. Ouvre le centre de contrôle, puis **Modifier les commandes**.
2. Cherche **ProtectGo** et ajoute-le.

### Choisir ton VPN

<p align="center"><img src="docs/vpn.png" width="420" alt="Premier écran de ProtectGo : choisir l'app de son VPN, ou indiquer qu'on n'en utilise pas"></p>

À la première ouverture, ProtectGo te demande quelle app VPN il doit ouvrir à chaque activation. Si tu n'en as pas, coche **Je n'utilise pas de VPN**.

Ton choix est gardé, même après avoir désactivé et quitté l'app. Pour en changer, clique sur l'engrenage : c'est pris en compte tout de suite, sans redémarrer. Si l'app choisie est désinstallée, ProtectGo te repose la question à sa prochaine ouverture.

Si l'app choisie ne ressemble pas à un VPN, un avertissement s'affiche, mais tu peux continuer : certains vrais VPN ne se déclarent pas à macOS.

Ce choix ne change rien à la vérification : ProtectGo regarde si le trafic du Mac passe par un tunnel VPN, quelle que soit la marque. Seul NordVPN a été testé. Pour un VPN sans app, par exemple réglé dans Réglages Système, coche **Je n'utilise pas de VPN** : il sera quand même vérifié. Une extension de navigateur ou un VPN qui ne couvre qu'une partie du trafic s'affiche comme non connecté.

### Choisir ton dossier de projets

La ligne « Sauvegarde » du bilan vérifie les projets rangés dans `~/Projets`. Si les tiens sont ailleurs, clique sur l'engrenage, puis sur **Changer…** à côté de **Dossier de projets**. Tu peux choisir un dossier qui contient plusieurs projets, ou un seul projet.

### Fabriquer l'app à partir du code

C'est l'autre façon de l'installer, si tu préfères partir du code. **Un compte Apple ordinaire suffit, sans abonnement développeur.** Prépare d'abord Xcode, une seule fois :

1. Installe [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 ou plus récent depuis l'App Store, puis ouvre-le une fois. Le téléchargement est gros.
2. Dans Xcode, ouvre **Settings › Accounts** et ajoute ton compte Apple.
3. Clique sur **Manage Certificates**, puis sur **+** et **Apple Development**.

Ce certificat sert à signer l'app : macOS sait ainsi qu'elle vient de toi.

Ensuite, dans le Terminal :

```bash
git clone https://github.com/22niko-spw/protectgo.git
cd protectgo
./build.sh
```

Le script compile l'app, lance ses tests et l'installe dans `~/Applications`. Ouvre ensuite ProtectGo et choisis ton VPN.

Pour mettre à jour, quitte ProtectGo, puis lance `git pull` et `./build.sh` dans le même dossier.

Garde une seule version de l'app : celle-ci, ou celle que tu as téléchargée.

## Utiliser

1. Avant de rejoindre un wifi public, clique sur l'interrupteur et confirme avec Touch ID ou ton mot de passe.
2. Connecte ton VPN.
3. Lis le bilan et corrige ce qui n'est pas vert.
4. De retour sur un réseau de confiance, clique à nouveau.

### Alerte VPN

Tant que la protection est active, une notification te prévient si ton VPN :

- n'est toujours pas connecté après environ une minute ;
- se coupe pendant plus de 5 secondes environ ;
- est contourné par le réseau.

macOS te demande d'autoriser les notifications à la première activation. Tu peux vérifier ou changer cette autorisation avec l'engrenage. Une simple coupure du wifi ne déclenche rien. Si tu as coché **Je n'utilise pas de VPN**, ProtectGo ne te demande jamais d'en connecter un.

L'alerte arrive moins de 20 secondes après la coupure et ne bloque pas le trafic. Pour ça, active le « kill switch » de ton VPN s'il en a un. Un mode de concentration, comme Ne pas déranger, peut masquer l'alerte.

L'app reste ouverte tant que la protection est active, même fenêtre fermée. C'est elle qui surveille le pare-feu.

| L'interrupteur affiche | Cela veut dire |
|---|---|
| **Entrées bloquées** | Le pare-feu bloque les connexions entrantes non essentielles. Cela ne dit rien du VPN. |
| **Désactivé** | Le blocage total n'est pas actif. |
| **Non vérifié** | L'app est fermée ou n'arrive pas à lire le pare-feu. Il peut être actif, mais personne ne le surveille. |

## Comprendre le bilan

Chaque ligne a une couleur : **vert**, tout va bien ; **orange**, à vérifier ; **rouge**, à corriger. Une vérification qui échoue n'est jamais verte.

| Ligne | Ce qui est vérifié |
|---|---|
| **Pare-feu** | Le pare-feu de macOS bloque toutes les connexions entrantes non essentielles. Le mode furtif est indiqué s'il est actif. |
| **VPN** | Le trafic IPv4 et IPv6 passe par le tunnel, et le réseau n'ajoute pas de route pour le contourner. |
| **Wifi** | Le réseau est chiffré, ou ton trafic passe par le VPN. ProtectGo ne lit pas le nom du réseau et ne demande pas ta position. |
| **Supabase** | Aucune base Supabase locale ne tourne dans Docker Desktop. |
| **Ports TCP** | Tes programmes qui écoutent sur le réseau, et 16 services courants de macOS comme SSH, le partage de fichiers ou le partage d'écran. La ligne est verte s'ils sont filtrés par le pare-feu. |
| **Disque** | FileVault chiffre le disque : sans ton mot de passe, un voleur ne peut pas lire tes fichiers. |
| **Verrouillage** | Le délai avant que macOS demande le mot de passe après la veille. |
| **Sauvegarde** | Dans ton [dossier de projets](#choisir-ton-dossier-de-projets), chaque projet est dans git et tout est envoyé sur son dépôt distant. |

La ligne **Sauvegarde** signale :

- les projets sans git ou sans dépôt distant ;
- les changements non commités et les commits non poussés ;
- les changements mis de côté (stash) qui ne sont sur aucune branche distante ;
- les fichiers dont git a reçu l'ordre d'ignorer les changements ;
- les projets impossibles à vérifier sans risque, car ils définissent leurs propres filtres git.

Elle se base sur le dernier échange avec le dépôt distant et ne remplace pas une vraie sauvegarde de ton Mac, comme Time Machine.

### Que faire selon le message

🟠 à vérifier, 🔴 à corriger. L'app affiche aussi la solution des problèmes les plus courants, avec un bouton vers le bon réglage pour FileVault et le verrouillage. Une fois le problème réglé, clique sur **Actualiser**.

| Ligne | Message | Quoi faire |
|---|---|---|
| **Pare-feu** | 🔴 Désactivé | Clique sur **Activer**. |
| | 🔴 État illisible | Clique sur **Actualiser**. Si ça continue, regarde le coupe-feu dans Réglages Système › Réseau. |
| | 🟠 Activé, mais accepte les apps autorisées | Clique sur **Activer** pour tout bloquer. |
| **VPN** | 🔴 Ce réseau détourne du trafic hors du VPN | Quitte ce réseau, par exemple pour le partage de connexion de ton téléphone. |
| | 🟠 Non connecté | Connecte-toi dans l'app de ton VPN. |
| | 🟠 Connecté, mais le trafic IPv6 passe à côté | Active la protection IPv6 de ton VPN, s'il en a une. Sinon, change de réseau ou de VPN. |
| | 🟠 Connecté, mais les routes sont impossibles à vérifier | Reconnecte ton VPN. |
| | 🟠 Pas de connexion internet | Connecte-toi au wifi et valide sa page d'accueil. |
| **Wifi** | 🟠 Réseau ouvert | Connecte ton VPN, ou utilise le partage de connexion de ton téléphone. |
| | 🟠 Chiffrement dépassé, facile à casser | Même solution : ce réseau utilise WEP ou le premier WPA. |
| | 🟠 Protection du réseau impossible à vérifier | Même solution, par prudence. |
| **Supabase** | 🟠 En cours | Active ProtectGo, qui l'arrête en gardant ses données, ou lance `supabase stop` dans le projet. |
| | 🟠 Impossible à vérifier : Docker ne répond pas | Attends que Docker Desktop ait fini de démarrer, ou quitte-le. Les autres moteurs, comme OrbStack, ne sont pas vérifiés. |
| **Ports TCP** | 🟠 Visibles depuis le réseau | Clique sur **Activer** pour les filtrer, ou ferme les apps citées. |
| | 🟠 Docker expose des ports, filtrés par le pare-feu | Quitte Docker Desktop si tu ne t'en sers pas. |
| | 🟠 Impossible à vérifier | Clique sur **Actualiser**. |
| **Disque** | 🔴 FileVault non confirmé | Active FileVault dans Réglages Système › Confidentialité et sécurité, et garde bien la clé de secours. |
| | 🔴 Déchiffrement en cours | Réactive FileVault une fois le déchiffrement terminé. |
| | 🟠 Chiffrement pas encore terminé | Laisse le Mac branché jusqu'à la fin, et redémarre-le si macOS le demande. |
| **Verrouillage** | 🟠 Mot de passe demandé 5 min après la veille | Choisis « Immédiatement » dans Réglages Système › Écran verrouillé. |
| | 🟠 Mot de passe après la veille non confirmé | Vérifie ce même réglage. |
| **Sauvegarde** | 🟠 non commité, commit non poussé | Commite, puis pousse le projet cité. |
| | 🟠 sans git, aucun dépôt distant | Crée un dépôt git et relie-le à un service comme GitHub, ou sauvegarde le projet autrement. |
| | 🟠 stash non sauvegardé | Reprends ces changements avec `git stash pop`, puis commite et pousse. |
| | 🟠 fichier masqué à git | Retire la consigne avec `git update-index --no-assume-unchanged <fichier>`. |
| | 🟠 filtres git personnalisés, non vérifié | Vérifie ce projet toi-même avec `git status`, si tu lui fais confiance. |
| | 🟠 illisible | Ouvre le projet dans le Terminal et lance `git status` pour voir l'erreur. |
| | 🟠 Aucun projet, ou Impossible de lire le dossier | [Choisis ton dossier de projets](#choisir-ton-dossier-de-projets) avec l'engrenage. |

Le pare-feu, le VPN, le wifi et les ports sont revérifiés toutes les 10 secondes et dès que le réseau change. Le reste l'est à l'ouverture, à chaque bascule et avec **Actualiser**.

Pour obtenir le bilan dans le Terminal, sans rien modifier :

```bash
/Applications/ProtectGo.app/Contents/MacOS/ProtectGo --audit
```

Si tu as fabriqué l'app toi-même, remplace `/Applications` par `~/Applications`.

## Ce que ProtectGo ne protège pas

- **Les connexions sortantes :** il ne protège ni des faux sites, ni d'un logiciel malveillant déjà installé.
- **Le VPN :** il est ouvert et vérifié, mais c'est à toi de le connecter. Les fuites DNS ne sont pas détectées, et une route directe vers une seule adresse publique est acceptée, car un VPN peut en avoir besoin. En IPv6, le réseau local a lui-même une adresse publique : une route directe vers un bloc de cette taille (/64) est acceptée aussi.
- **Le wifi :** un réseau chiffré n'est pas forcément sûr. Un faux réseau peut porter le même nom et le même mot de passe que le vrai. Le VPN reste utile.
- **Les ports UDP :** ils ne sont pas vérifiés. Pour les services système, seuls ceux listés dans `App/SystemServices.swift` le sont.
- **Docker :** ses ports sont bloqués par le pare-feu, mais restent en orange. Lors d'un essai depuis le Mac, la toute première connexion est passée pendant que le pare-feu enregistrait Docker. Docker Desktop relance aussi les conteneurs qui tournaient à sa dernière fermeture : ferme-le si tu ne t'en sers pas.

## Comment ça marche

```mermaid
flowchart TD
    toggle["Interrupteur du centre de contrôle"] -->|"un clic ouvre l'app"| app["App ProtectGo"]
    app -->|"avec ton accord"| firewall["Pare-feu de macOS"]
    app -->|"arrête"| supabase["Supabase locaux"]
    app -->|"ouvre"| vpn["Ton app VPN"]
    app -->|"met à jour"| state["Fichier d'état"]
    watchdog["Second processus"] -.->|"surveille"| app
    watchdog -.->|"passe à « Non vérifié » si l'app plante"| state
    state -->|"est lu par"| toggle
```

1. Au clic, macOS ouvre l'app. L'interrupteur est isolé par macOS et ne peut pas modifier le pare-feu lui-même.
2. L'app enregistre l'état du pare-feu, puis demande à macOS de tout bloquer. Elle relit ensuite l'état réel, au lieu de supposer que le réglage a marché.
3. Elle arrête les Supabase locaux, ouvre ton VPN et affiche le bilan.
4. Toutes les 10 secondes, et dès que le réseau change, elle relit le pare-feu, vérifie le VPN, le wifi et les ports, et met à jour le fichier d'état. S'il a plus de 90 secondes, il n'est plus cru : l'état affiché devient « Non vérifié ».
5. Si le VPN ne protège plus le trafic, elle revérifie environ 5 secondes plus tard, puis t'envoie une seule notification. Elle la retire quand le VPN revient.
6. À la désactivation, elle remet l'état enregistré. Si le pare-feu était éteint avant, il le redevient.

### Pourquoi ces choix

| Choix | Raison |
|---|---|
| Touch ID seulement avec la version téléchargée | macOS réserve Touch ID, dans cette demande, aux apps vérifiées par Apple. Une app fabriquée avec `build.sh` demande toujours le mot de passe. |
| Aucun service administrateur permanent | Il éviterait le mot de passe, mais tournerait en continu avec tous les droits. |
| L'app reste ouverte | Sans elle, personne ne saurait si le pare-feu est toujours actif. |
| Le VPN n'est pas connecté à ta place | Chaque app VPN se connecte à sa façon. ProtectGo ouvre la tienne, puis vérifie par où passe vraiment le trafic. |
| Supabase n'est pas relancé | Tu choisis quelles bases redémarrer, et quand. |

## Vie privée

ProtectGo n'envoie aucune donnée : ni compte, ni statistiques, ni serveur. Pour vérifier les ports, il se connecte seulement aux adresses de ton propre Mac. Les alertes sont créées par l'app elle-même, sans passer par un serveur.

| Ce qui est enregistré | Où |
|---|---|
| L'état affiché par l'interrupteur | `~/Library/Application Support/ProtectGo/state` |
| L'app VPN et le dossier de projets choisis | Les préférences `com.niko.protectgo` |
| L'état du pare-feu avant l'activation, effacé une fois le blocage levé | Les préférences `com.niko.protectgo` |

Le bilan affiche des noms de projets et d'apps, mais il n'est pas enregistré. Relis-le avant de partager une capture d'écran.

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
| `build.sh` échoue dès le début | Vérifie que le certificat « Apple Development » existe dans Xcode. |
| Un message dit que `xcodebuild` demande Xcode | Lance `sudo xcode-select -s /Applications/Xcode.app`, puis recommence. |
| L'ancienne version est toujours là après une mise à jour | Quitte ProtectGo avec ⌘Q, puis rouvre-le. |
| La page de connexion du wifi ne s'ouvre pas | Coupe le VPN le temps de la valider, puis reconnecte-le aussitôt. |
| Le message dit que ton VPN ne s'est pas ouvert | Lance-le toi-même : le pare-feu reste actif. Si l'app est introuvable, choisis-la à nouveau avec l'engrenage. |
| Aucune alerte VPN ne s'affiche | Vérifie l'autorisation avec l'engrenage, et vérifie qu'aucun mode de concentration n'est actif. |
| Un Supabase ne répond plus | Il a été arrêté à l'activation. Relance `supabase start` dans son projet. |

## Désinstaller

1. **Désactive d'abord ProtectGo**, pour que ton pare-feu retrouve son état d'avant. Sinon, il reste en blocage total.
2. Quitte l'app avec ⌘Q.
3. Retire l'interrupteur dans **Modifier les commandes**.
4. Mets ProtectGo, dans le dossier Applications (ou `~/Applications` si tu l'as fabriqué), et `~/Library/Application Support/ProtectGo` à la corbeille.
5. Efface les préférences. Si la commande répond qu'elles n'existent pas, il n'y a rien à effacer :

```bash
defaults delete com.niko.protectgo
```

Si tu as supprimé l'app sans la désactiver, lève le blocage dans Réglages Système › Réseau › Coupe-feu.

## Développer

```bash
./build.sh --no-install
```

Cette commande compile et lance les tests, sans installer l'app.

`release.sh` prépare la version à télécharger : il la signe, la fait vérifier par Apple et crée le zip. Il demande un compte Apple Developer payant et ne publie rien lui-même.

| Dossier | Contenu |
|---|---|
| `App/` | L'app, ses vérifications, ses tests et son icône |
| `Control/` | L'interrupteur du centre de contrôle, isolé par macOS (sandbox) |
| `Shared/` | Le code commun aux deux |
| `Config/` | Les réglages et les droits de l'interrupteur |
| `docs/` | La landing page, le logo et les captures d'écran |

## Licence

[MIT](LICENSE) : tu peux utiliser, modifier et partager ce code, en gardant la mention de l'auteur.
