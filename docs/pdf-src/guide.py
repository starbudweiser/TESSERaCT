"""TESSERaCT, document « Guide » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide de l'utilisateur", "User guide"), "cover-guide.jpg")
d.cover(("Installer l'appli, créer une machine virtuelle, s'en servir, la sauvegarder et la piloter par script.",
         "Install the app, create a virtual machine, use it, protect it and drive it from scripts."))
d.toc(art="toc-guide.jpg")

S1 = ("Démarrer", "Start")
d.opener("1", ("Prise en main", "Getting started"),
         ("Installer l'appli et créer une première machine.", "Install the app and create a first machine."),
         "start.jpg", S1)

d.add(title(S1, ("Installer et ouvrir", "Install and open")) +
      steps([("Téléchargez <code>TESSERaCT.zip</code> depuis <b>github.com/starbudweiser/TESSERaCT/releases</b>. Il faut un Mac Apple silicon sous macOS 27 ou plus.",
              "Download <code>TESSERaCT.zip</code> from <b>github.com/starbudweiser/TESSERaCT/releases</b>. You need an Apple silicon Mac on macOS 27 or later."),
             ("Décompressez l'archive et glissez TESSERaCT dans le dossier Applications. L'appli est signée et notariée.",
              "Unzip it and drag TESSERaCT into your Applications folder. The app is signed and notarized."),
             ("Ouvrez-la puis cliquez son icône dans la barre de menus : c'est de là que tout part.",
              "Open it, then click its icon in the menu bar. Everything starts there.")]) +
      shot("menubar", ("Le panneau : « + » pour créer, le triangle pour démarrer, « … » pour le reste.",
                       "The panel: “+” to create, the triangle to start, “…” for the rest."), width="84%"),
      S1)

d.add(title(S1, ("Votre première machine", "Your first machine")) +
      steps([("Dans le panneau, cliquez « + » (ou ⌘N). La page Découvrir s'ouvre.", "In the panel, click “+” (or press ⌘N). The Discover page opens."),
             ("Choisissez un système, ou <b>Linux</b> dans la colonne de gauche pour une création rapide.", "Pick a system, or <b>Linux</b> in the left column for a quick create."),
             ("Vérifiez le nom, les processeurs, la mémoire et le disque proposés, puis validez.", "Check the suggested name, processors, memory and disk, then confirm."),
             ("L'appli télécharge l'image, vérifie son empreinte, crée la machine et la démarre.", "The app downloads the image, checks it, creates the machine and starts it.")]) +
      shot("new-discover", ("L'icône photo d'une fiche montre le bureau du système avant de le télécharger.",
                            "The photo icon on a card shows the system's desktop before you download it."), width="88%"),
      S1)

S2 = ("Créer", "Create")
d.opener("2", ("Créer des machines", "Creating machines"),
         ("Linux, macOS, Windows, modèle, image déposée ou machine venue d'un autre logiciel.",
          "Linux, macOS, Windows, a template, a dropped image or a machine from another app."),
         "create.jpg", S2, right=True)

d.add(title(S2, ("Selon le système", "By system")) +
      cards([("Linux", "Création rapide à partir d'une image prête (Ubuntu, Debian, Fedora…). Sans script de configuration vous obtenez un serveur ; « Ajouter… » installe un bureau et vous demande un mot de passe.",
              "Linux", "Quick create from a ready-made image (Ubuntu, Debian, Fedora…). Without a setup script you get a server; “Add…” installs a desktop and asks for a password."),
             ("macOS", "La dernière version téléchargée chez Apple, ou votre fichier IPSW. À partir de macOS 27, l'invité se configure seul au premier démarrage.",
              "macOS", "The latest version downloaded from Apple, or your own IPSW. From macOS 27 on, the guest sets itself up on first start."),
             ("Windows 11 pour Arm", "Téléchargé chez Microsoft ou depuis votre ISO Arm64, puis installé sans intervention. Comptez une demi-heure environ.",
              "Windows 11 for Arm", "Downloaded from Microsoft or from your Arm64 ISO, then installed unattended. Allow about half an hour."),
             ("Modèle", "Une machine que vous avez enregistrée : même système, mêmes logiciels, mêmes comptes.",
              "Template", "A machine you saved earlier: same system, software and accounts."),
             ("Déposer une image", "Glissez un ISO, un IPSW ou une machine existante sur la fenêtre « Nouvelle machine virtuelle ».",
              "Drop an image", "Drag an ISO, an IPSW or an existing machine onto the “New Virtual Machine” window."),
             ("Importer", "<code>tctl import-scan</code> trouve les machines UTM, VirtualBox, Fusion et Parallels ; <code>tctl import</code> les copie sans toucher à l'original. ARM64 seulement.",
              "Import", "<code>tctl import-scan</code> finds UTM, VirtualBox, Fusion and Parallels machines; <code>tctl import</code> copies them and leaves the original alone. ARM64 only.")]) +
      note(("<b>Avancé</b> permet de choisir le compte, le matériel et le dossier où garder la machine.",
            "<b>Advanced</b> lets you choose the account, the hardware and the folder that holds the machine.")),
      S2)

S3 = ("Au quotidien", "Daily use")
d.opener("3", ("S'en servir", "Using a machine"),
         ("Le panneau, la fenêtre de la machine et ses réglages.", "The panel, the machine window and its settings."),
         "daily.jpg", S3)

d.add(title(S3, ("Allumer, mettre en pause, éteindre", "Power")) +
      table((["Action", "Effet"], ["Action", "What it does"]),
            [(["Démarrer / Reprendre", "Allume la machine, ou la reprend là où elle était"], ["Start / Resume", "Boots the machine, or continues where it was"]),
             (["Éteindre", "Demande à l'invité de s'arrêter proprement"], ["Shut Down", "Asks the guest to shut down cleanly"]),
             (["Suspendre", "Écrit la mémoire sur le disque et la libère"], ["Suspend", "Saves memory to disk and frees it"]),
             (["Pause", "Fige la machine, qui garde sa mémoire"], ["Pause", "Freezes the machine, which keeps its memory"]),
             (["Forcer l'arrêt", "Coupe le courant : le travail non enregistré est perdu"], ["Force Stop", "Cuts the power: unsaved work is lost"])]) +
      note(("Les machines allumées ne peuvent pas prendre plus de 16 Go de mémoire à elles toutes. Au-delà, le démarrage est refusé ; une machine seule reste toujours permise.",
            "Running machines may not take more than 16 GB of memory together. Past that, a start is refused; a machine on its own is always allowed.")) +
      h3(("Raccourcis", "Shortcuts")) +
      table((["Raccourci", "Action"], ["Shortcut", "Action"]),
            [(["⌘N · ⌘,", "Nouvelle machine · réglages"], ["⌘N · ⌘,", "New machine · settings"]),
             (["⌘R · ⌥⌘S", "Démarrer · suspendre"], ["⌘R · ⌥⌘S", "Start · suspend"]),
             (["⇧⌘S · ⌘D", "Instantané · dupliquer"], ["⇧⌘S · ⌘D", "Snapshot · duplicate"]),
             (["⇧⌘C · ⇧⌘T", "Copier la commande SSH · ouvrir dans Terminal"], ["⇧⌘C · ⇧⌘T", "Copy SSH command · open in Terminal"])]),
      S3)

d.add(title(S3, ("Fichiers, partage et réseau", "Files, sharing and network")) +
      shot("machine-sharing", ("Les dossiers partagés se règlent machine par machine.", "Shared folders are set for each machine."), width="74%") +
      bullets([("Glissez un fichier du Finder sur la fenêtre d'une machine allumée : il arrive sur le bureau de l'invité (outils invités requis).",
                "Drag a file from Finder onto a running machine's window and it lands on the guest's desktop (guest tools required)."),
               ("Dossiers partagés : « My Shared Files » sur macOS, <code>/mnt/shared</code> sur Linux, lecteur <code>Z:</code> sur Windows.",
                "Shared folders appear as “My Shared Files” on macOS, <code>/mnt/shared</code> on Linux and drive <code>Z:</code> on Windows."),
               ("Le presse-papiers partage du texte ; la redirection de ports rend un service de l'invité accessible sur <code>localhost</code>.",
                "The shared clipboard carries text; port forwarding makes a guest service reachable on <code>localhost</code>."),
               ("Les périphériques USB (macOS et Linux) et le réseau en pont demandent une version de l'appli dotée du profil Apple correspondant.",
                "USB devices (macOS and Linux) and bridged networking need a build of the app that carries the matching Apple profile.")]),
      S3)

d.add(title(S3, ("Réglages", "Settings")) +
      shot("machine-hardware", ("Réglages d'une machine, page Matériel. Éteignez-la pour changer processeurs ou mémoire.",
                                "A machine's settings, Hardware page. Shut it down to change processors or memory."), width="76%") +
      text("Les réglages de l'appli (⌘,) choisissent l'apparence (sombre, clair sable ou automatique), la taille de l'interface (90 à 150 %, ⌥+ ⌥− ⌥0), la police très lisible, le sort des machines supprimées, les dossiers de rangement et l'installation de la commande <code>tctl</code>.",
           "App settings (⌘,) set the appearance (dark, sand light or automatic), interface size (90 to 150%, ⌥+ ⌥− ⌥0), the very legible font, what happens to deleted machines, storage folders and the installation of the <code>tctl</code> command."),
      S3)

S4 = ("Protéger", "Protect")
d.opener("4", ("Sauvegarder et agrandir", "Protecting and growing"),
         ("Instantanés, copies, modèles et disques.", "Snapshots, duplicates, templates and disks."),
         "keep.jpg", S4, right=True)

d.add(title(S4, ("Instantanés et modèles", "Snapshots and templates")) +
      shot("snapshots", ("Prenez un instantané avant tout essai risqué.", "Take a snapshot before anything risky."), width="54%") +
      bullets([("Un <b>instantané</b> (⇧⌘S) garde la machine telle quelle. « Revenir à cet état… » efface ce qui s'est passé depuis. Une machine allumée garde aussi sa mémoire.",
                "A <b>snapshot</b> (⇧⌘S) keeps the machine as it is. “Revert…” discards everything since. A running machine keeps its memory too."),
               ("<b>Dupliquer</b> (⌘D) copie une machine éteinte, avec un nouveau nom et une nouvelle adresse.",
                "<b>Duplicate</b> (⌘D) copies a shut-down machine, with a new name and address."),
               ("Un <b>modèle</b> (« Enregistrer comme modèle ») sert à créer des machines identiques. Les comptes et mots de passe en font partie.",
                "A <b>template</b> (“Save as Template”) creates identical machines. Accounts and passwords are part of it.")]),
      S4)

d.add(title(S4, ("Le disque", "The disk")) +
      shot("machine-storage", ("Réglages de la machine, page Stockage.", "Machine settings, Storage page."), width="72%") +
      bullets([("<b>Redimensionner…</b> agrandit le disque d'une machine éteinte. Un disque ne rétrécit pas.", "<b>Resize…</b> grows the disk of a shut-down machine. A disk cannot shrink."),
               ("Linux en création rapide et macOS prennent la place seuls. Sinon, étendez la partition dans l'invité.", "Quick Create Linux and macOS take the new space by themselves. Otherwise, extend the partition inside the guest."),
               ("<code>tctl resize</code> ou le serveur MCP agrandissent aussi à chaud une machine QEMU allumée.", "<code>tctl resize</code> or the MCP server can also grow a running QEMU machine live."),
               ("La <b>compression</b> (Linux et Windows) réduit la place prise, au prix d'écritures plus lentes.", "<b>Compression</b> (Linux and Windows) saves space at the cost of slower writes.")]),
      S4)

S5 = ("Automatiser", "Automate")
d.opener("5", ("Automatiser", "Automation"),
         ("La commande tctl, le serveur MCP et le lancement silencieux.", "The tctl command, the MCP server and silent launch."),
         "auto.jpg", S5)

d.add(title(S5, ("La commande tctl", "The tctl command")) +
      text("Installez-la depuis Réglages, page « Ligne de commande ». L'appli doit être lancée.",
           "Install it from Settings, “Command Line” page. The app has to be running.", tags=True) +
      table((["Commande", "Effet"], ["Command", "What it does"]),
            [([c, fr], [c, en]) for c, fr, en in [
                ("<code>tctl create</code>, <code>wait</code>", "Créer une machine et attendre qu'elle soit prête", "Create a machine and wait until it is ready"),
                ("<code>tctl list</code>, <code>info</code>", "État des machines", "State of the machines"),
                ("<code>tctl start</code>, <code>stop</code>, <code>suspend</code>", "Cycle de vie", "Life cycle"),
                ("<code>tctl control</code>", "Voir et piloter le bureau, écran de connexion compris", "See and work the desktop, login screen included"),
                ("<code>tctl exec</code>, <code>cp</code>", "Lancer une commande, copier des fichiers (outils invités)", "Run a command, copy files (guest tools)"),
                ("<code>tctl snapshot</code>, <code>revert</code>", "Instantanés", "Snapshots")]]) +
      h3(("Pour un agent IA", "For an AI agent")) +
      text("<code>tctl mcp</code> sert les outils sur l'entrée et la sortie standard. Exemple : <code>claude mcp add tctl -- tctl mcp</code>. <code>tctl skill</code> lui explique comment s'en servir ; <code>tctl help all</code> liste tout.",
           "<code>tctl mcp</code> serves the tools on standard input and output. For example: <code>claude mcp add tctl -- tctl mcp</code>. <code>tctl skill</code> tells it how; <code>tctl help all</code> lists everything.") +
      note(("Écrans et sorties d'un invité peuvent contenir des données privées ou du texte piégé pour un agent.",
            "A guest's screens and output may hold private data or text meant to mislead an agent.")),
      S5)

d.add(title(S5, ("Autoriser, lancer sans bruit", "Allow, launch quietly")) +
      shot("machine-automation", ("L'automatisation se coupe machine par machine.", "Automation can be turned off for each machine."), width="80%") +
      text("<code>open -g -j -a TESSERaCT</code> (ou l'argument <code>--silent</code>) lance l'appli masquée : seule son icône apparaît, sans recherche de mise à jour ni fenêtre. Un clic sur l'icône la réveille.",
           "<code>open -g -j -a TESSERaCT</code> (or the <code>--silent</code> argument) starts the app hidden: only its icon shows, with no update check and no window. Clicking the icon wakes it."),
      S5)

S6 = ("Dépannage", "Troubleshooting")
d.chapter("6", ("Dépannage et licence", "Troubleshooting and license"))
d.add(title(S6, ("Les cas courants", "Common cases")) +
      table((["Symptôme", "Que faire"], ["Symptom", "What to do"]),
            [(["<code>tctl</code> dit que l'appli ne tourne pas", "Ouvrez TESSERaCT"], ["<code>tctl</code> says the app is not running", "Open TESSERaCT"]),
             (["Machine « non disponible »", "Rebranchez son disque, ou autorisez l'accès dans Réglages Système › Confidentialité et sécurité › Fichiers et dossiers"], ["Machine listed as “Not Available”", "Reconnect its disk, or allow access in System Settings › Privacy & Security › Files and Folders"]),
             (["Une machine suspendue ne reprend pas", "Déverrouillez le Mac ; remettez l'image disque retirée, ou choisissez d'abandonner l'état enregistré"], ["A suspended machine will not resume", "Unlock the Mac; put a removed disk image back, or discard the saved state"]),
             (["<code>ssh &lt;machine&gt;</code> échoue", "Activez « Ajouter les machines à ~/.ssh/config », ou utilisez <code>tctl ssh</code>"], ["<code>ssh &lt;machine&gt;</code> fails", "Turn on “Add machines to ~/.ssh/config”, or use <code>tctl ssh</code>"]),
             (["Le bureau Linux ne s'installe pas", "Lisez <code>/var/log/tctl-setup.log</code> dans l'invité, puis <code>sudo systemctl start tctl-setup</code>"], ["A Linux desktop did not install", "Read <code>/var/log/tctl-setup.log</code> in the guest, then <code>sudo systemctl start tctl-setup</code>"]),
             (["Instantané refusé", "Éjectez l'image en écriture ou détachez le périphérique USB, ou éteignez la machine"], ["Snapshot refused", "Eject the writable image or detach the USB device, or shut the machine down"])]) +
      h3(("Licence", "License")) +
      identity("TESSERaCT fait partie du DESKTOP MAC TOOLKIT.", "TESSERaCT is part of the DESKTOP MAC TOOLKIT.") +
      note(("Licence Apache-2.0, fork de swiftvm. Code source : github.com/starbudweiser/TESSERaCT. <b>♥ Soutien facultatif</b> : github.com/sponsors/starbudweiser.",
            "Apache-2.0 license, a fork of swiftvm. Source: github.com/starbudweiser/TESSERaCT. <b>♥ Optional support</b>: github.com/sponsors/starbudweiser.")),
      S6)
