"""TESSERaCT, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Créer et faire tourner des machines virtuelles macOS, Linux et Windows sur un Mac Apple silicon, depuis la barre de menus.",
         "Create and run macOS, Linux and Windows virtual machines on an Apple silicon Mac, from the menu bar."))
d.toc(art="toc-presentation.jpg")

d.opener("1", ("Pourquoi TESSERaCT", "Why TESSERaCT"),
         ("Essayer un système, tester un logiciel ou laisser un agent IA travailler demande une machine à part. TESSERaCT la fabrique sur votre Mac.",
          "Trying a system, testing software or letting an AI agent work calls for a separate machine. TESSERaCT builds one on your Mac."),
         "start.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait l'appli", "What the app does")) +
      cards([("Trois familles d'invités", "macOS, Linux et Windows 11 pour Arm. L'installation et le premier compte sont préparés par l'appli.",
              "Three guest families", "macOS, Linux and Windows 11 for Arm. The app takes care of installation and the first account."),
             ("Découvrir d'autres systèmes", "Un catalogue de systèmes ARM64 à essayer : BSD, Linux alternatifs, Haiku, Redox, OpenWrt, Talos.",
              "Discover other systems", "A catalogue of ARM64 systems to try: BSD, alternative Linux, Haiku, Redox, OpenWrt, Talos."),
             ("Revenir en arrière", "Instantanés, copies et modèles. Sur un disque APFS, ils partagent les blocs inchangés.",
              "Go back", "Snapshots, duplicates and templates. On an APFS disk they share unchanged blocks."),
             ("Piloté par script", "La commande <code>tctl</code> et un serveur MCP voient le bureau d'un invité, y agissent et y lancent des commandes.",
              "Driven by scripts", "The <code>tctl</code> command and an MCP server see a guest's desktop, act on it and run commands in it.")]) +
      shot("menubar", ("Le panneau de la barre de menus liste les machines.", "The menu bar panel lists the machines."), width="78%"),
      ("Présentation", "Overview"))

d.opener("2", ("Le catalogue", "The catalogue"),
         ("La page Découvrir propose des systèmes à télécharger et à démarrer.",
          "The Discover page offers systems to download and boot."),
         "create.jpg", ("Catalogue", "Catalogue"), right=True)

d.add(title(("Catalogue", "Catalogue"), ("Choisir un système", "Pick a system")) +
      shot("new-discover", ("Découverte du jour, découverte de la semaine, puis tous les systèmes avec des filtres.",
                            "Today's discovery, this week's discovery, then every system with filters.")) +
      text("La liste se renouvelle chaque jour. Avant de créer la machine, l'appli télécharge l'image chez son éditeur et la compare à l'empreinte que celui-ci publie. Une fiche « Bientôt » signale un système qui n'a pas encore d'image à télécharger.",
           "The list renews itself every day. Before creating the machine, the app downloads the image from its publisher and checks it against the published checksum. A “Coming soon” card marks a system that has no image to download yet."),
      ("Catalogue", "Catalogue"))

d.opener("3", ("Pour les tests et les agents", "For tests and agents"),
         ("Une machine jetable, un instantané avant l'essai, et de quoi la piloter sans ouvrir sa fenêtre.",
          "A disposable machine, a snapshot before the test, and the tools to drive it without opening its window."),
         "auto.jpg", ("Automatisation", "Automation"))

d.add(title(("Automatisation", "Automation"), ("Sans fenêtre ni focus", "No window, no focus")) +
      shot("machine-automation", ("Chaque machine a son interrupteur « Autoriser l'automatisation ».",
                                  "Each machine has its own “Allow Automation” switch."), width="86%") +
      text("Lancée masquée ou avec <code>--silent</code>, l'appli garde son icône dans la barre de menus et répond à <code>tctl</code> sans rien afficher d'autre.",
           "Launched hidden or with <code>--silent</code>, the app keeps its menu bar icon and answers <code>tctl</code> without showing anything else."),
      ("Automatisation", "Automation"))

d.opener("4", ("En bref", "At a glance"),
         ("La fiche technique et les limites.", "Specifications and limits."),
         "brief.jpg", ("En bref", "At a glance"), right=True)

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.0.13, licence Apache-2.0"], ["Version", "1.0.13, Apache-2.0 license"]),
             (["Système", "macOS 27 ou plus, Apple silicon"], ["System", "macOS 27 or later, Apple silicon"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Moteurs", "Virtualization d'Apple et QEMU"], ["Engines", "Apple's Virtualization framework and QEMU"]),
             (["Import", "UTM, VirtualBox, VMware Fusion, Parallels (par <code>tctl</code> ou MCP)"], ["Import", "UTM, VirtualBox, VMware Fusion, Parallels (through <code>tctl</code> or MCP)"]),
             (["Origine", "fork de swiftvm, dont la licence et les mentions sont conservées"], ["Origin", "a fork of swiftvm, whose license and notices are kept"])]) +
      h3(("Les limites", "Limits")) +
      bullets([("Les invités sont en ARM64. Les installateurs Windows pour Intel ou AMD ne sont pas acceptés.", "Guests are ARM64. Windows installers for Intel or AMD are not accepted."),
               ("Windows demande votre propre licence pour l'activation.", "Windows needs your own license to be activated."),
               ("Les périphériques USB ne sont pas pris en charge par les invités Windows.", "Windows guests do not support USB devices."),
               ("L'accélération graphique de Windows est expérimentale et désactivée par défaut.", "Graphics acceleration for Windows is experimental and off by default.")]),
      ("En bref", "At a glance"))

d.chapter("5", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("TESSERaCT fait partie du DESKTOP MAC TOOLKIT.", "TESSERaCT is part of the DESKTOP MAC TOOLKIT.") +
      text("TESSERaCT est publié sous <b>licence Apache-2.0</b>, en l'état et sans garantie. Le code source est sur <b>github.com/starbudweiser/TESSERaCT</b>.",
           "TESSERaCT is released under the <b>Apache-2.0 license</b>, as is and without warranty. The source code is at <b>github.com/starbudweiser/TESSERaCT</b>.", tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, sans contrepartie. github.com/sponsors/starbudweiser",
            "<b>♥ Support the project</b>: optional, no reward expected. github.com/sponsors/starbudweiser")) +
      stats([("3", ("familles d'invités", "guest families")), ("20", ("fiches au catalogue", "catalogue entries")), ("4", ("langues", "languages")), ("1.0.13", ("version décrite", "version described"))]),
      ("Licence", "License"))
