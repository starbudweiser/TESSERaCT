# TESSERaCT : guide de l'utilisateur

Version 1.0.13. macOS 27 ou plus, Mac Apple silicon. DESKTOP MAC TOOLKIT.

TESSERaCT crée et fait tourner des machines virtuelles macOS, Linux et Windows 11 pour Arm depuis la barre de menus. C'est un fork de swiftvm, sous licence Apache-2.0.

## Installer

1. Téléchargez `TESSERaCT.zip` depuis [la dernière version](https://github.com/starbudweiser/TESSERaCT/releases/latest).
2. Décompressez l'archive et glissez TESSERaCT dans le dossier Applications. L'appli est signée et notariée.
3. Ouvrez-la et cliquez son icône dans la barre de menus.

![Le panneau de la barre de menus](img/menubar-fr.png)

## Créer une première machine

1. Dans le panneau, cliquez « + » (ou ⌘N). La page Découvrir s'ouvre.
2. Choisissez un système, ou **Linux** dans la colonne de gauche pour une création rapide.
3. Vérifiez le nom, les processeurs, la mémoire et le disque proposés, puis validez.
4. L'appli télécharge l'image, vérifie son empreinte, crée la machine et la démarre.

![La page Découvrir](img/new-discover-fr.png)

Le catalogue rassemble des BSD, des Linux alternatifs et des systèmes comme Haiku, Redox ou OpenWrt. Il se renouvelle chaque jour. Une fiche « Bientôt » signale un système sans image à télécharger.

## Les autres façons de créer

| Source | Ce qui se passe |
| --- | --- |
| Linux | Création rapide depuis une image prête (Ubuntu, Debian, Fedora…). Sans script de configuration vous obtenez un serveur ; « Ajouter… » installe un bureau et demande un mot de passe. |
| macOS | Dernière version d'Apple ou fichier IPSW. À partir de macOS 27, l'invité se configure seul. |
| Windows 11 pour Arm | Téléchargé chez Microsoft ou depuis un ISO Arm64, installé sans intervention en une demi-heure environ. Il faut votre propre licence pour l'activer. |
| Modèle | Une machine enregistrée auparavant. |
| Image déposée | Un ISO, un IPSW ou une machine glissés sur la fenêtre « Nouvelle machine virtuelle ». |
| Import | `tctl import-scan` trouve les machines UTM, VirtualBox, VMware Fusion et Parallels, `tctl import <chemin>` les copie. L'original n'est pas modifié. ARM64 seulement. |

**Avancé** permet de choisir le compte, le matériel et le dossier de la machine.

## S'en servir

| Action | Effet |
| --- | --- |
| Démarrer / Reprendre | Allume la machine ou la reprend là où elle était |
| Éteindre | Demande à l'invité de s'arrêter proprement |
| Suspendre | Écrit la mémoire sur le disque et la libère |
| Pause | Fige la machine, qui garde sa mémoire |
| Forcer l'arrêt | Coupe le courant ; le travail non enregistré est perdu |

Les machines allumées ne peuvent pas prendre plus de 16 Go de mémoire à elles toutes. Au-delà, le démarrage est refusé. Une machine seule reste toujours permise.

| Raccourci | Action |
| --- | --- |
| ⌘N | Nouvelle machine |
| ⌘, | Réglages |
| ⌘R | Démarrer ou reprendre |
| ⌥⌘S | Suspendre |
| ⇧⌘S | Instantané |
| ⌘D | Dupliquer |
| ⇧⌘C | Copier la commande SSH |
| ⇧⌘T | Ouvrir dans Terminal |

### Fichiers, partage et réseau

- Un fichier glissé du Finder sur la fenêtre d'une machine allumée arrive sur le bureau de l'invité (outils invités requis).
- Les dossiers partagés apparaissent dans « My Shared Files » sur macOS, `/mnt/shared` sur Linux et le lecteur `Z:` sur Windows.
- Le presse-papiers partage du texte. La redirection de ports rend un service de l'invité accessible sur `localhost`.
- Les périphériques USB (invités macOS et Linux) et le réseau en pont demandent une version de l'appli dotée du profil Apple correspondant.

![Partage](img/machine-sharing-fr.png)

### Réglages

Ceux d'une machine (matériel, stockage, partage, réseau, SSH, USB, clavier, automatisation, démarrage) s'ouvrent depuis son menu. Éteignez-la pour changer processeurs ou mémoire.

Ceux de l'appli (⌘,) choisissent l'apparence (sombre, clair sable ou automatique), la taille de l'interface (90 à 150 %, ⌥+, ⌥−, ⌥0), la police très lisible, le sort des machines supprimées, les dossiers de rangement et l'installation de `tctl`. L'interface existe en français, anglais, espagnol et italien.

![Réglages d'une machine](img/machine-hardware-fr.png)

## Sauvegarder

- Un **instantané** (⇧⌘S) garde la machine telle quelle. « Revenir à cet état… » efface ce qui s'est passé depuis. Une machine allumée garde aussi sa mémoire.
- **Dupliquer** (⌘D) copie une machine éteinte, avec un nouveau nom et une nouvelle adresse.
- Un **modèle** (« Enregistrer comme modèle ») crée des machines identiques. Les comptes et mots de passe en font partie.

Sur un disque APFS, ces copies partagent les blocs inchangés.

![Instantanés](img/snapshots-fr.png)

## Le disque

- **Redimensionner…** agrandit le disque d'une machine éteinte. Un disque ne rétrécit pas.
- Linux en création rapide et macOS prennent la nouvelle place seuls. Ailleurs, étendez la partition dans l'invité.
- `tctl resize` et le serveur MCP agrandissent aussi à chaud une machine QEMU allumée.
- La compression (Linux et Windows) gagne de la place au prix d'écritures plus lentes.

![Stockage](img/machine-storage-fr.png)

## Automatiser

Installez `tctl` depuis les réglages, page « Ligne de commande ». L'appli doit être lancée.

```bash
tctl create ubuntu-26.04 --name "Essai"
tctl wait essai
tctl control essai look
tctl snapshot essai "Avant"
tctl help all
```

Pour un agent IA, `tctl mcp` sert les outils sur l'entrée et la sortie standard, et `tctl skill` explique comment s'en servir.

```bash
claude mcp add tctl -- tctl mcp
```

Chaque machine a un interrupteur « Autoriser l'automatisation ». Les écrans et les sorties d'un invité peuvent contenir des données privées ou du texte piégé pour un agent.

![Automatisation](img/machine-automation-fr.png)

`open -g -j -a TESSERaCT`, ou l'argument `--silent`, lance l'appli masquée : seule son icône apparaît. Un clic sur l'icône la réveille.

## Dépannage

| Symptôme | Que faire |
| --- | --- |
| `tctl` dit que l'appli ne tourne pas | Ouvrez TESSERaCT |
| Machine « non disponible » | Rebranchez son disque, ou autorisez l'accès dans Réglages Système › Confidentialité et sécurité › Fichiers et dossiers |
| Une machine suspendue ne reprend pas | Déverrouillez le Mac, remettez l'image disque retirée ou abandonnez l'état enregistré |
| `ssh <machine>` échoue | Activez « Ajouter les machines à ~/.ssh/config » ou utilisez `tctl ssh` |
| Le bureau Linux ne s'installe pas | Lisez `/var/log/tctl-setup.log` dans l'invité, puis `sudo systemctl start tctl-setup` |
| Instantané refusé | Éjectez l'image en écriture, détachez le périphérique USB ou éteignez la machine |

## Licence et soutien

Apache-2.0, en l'état et sans garantie. Code source : https://github.com/starbudweiser/TESSERaCT. Soutien facultatif : https://github.com/sponsors/starbudweiser.
