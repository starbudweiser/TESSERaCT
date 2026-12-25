# TESSERaCT user guide

Version 1.0.13. macOS 27 or later on an Apple silicon Mac. DESKTOP MAC TOOLKIT.

TESSERaCT creates and runs macOS, Linux and Windows 11 for Arm virtual machines from the menu bar. It is a fork of swiftvm, under the Apache-2.0 license.

## Install

1. Download `TESSERaCT.zip` from [the latest release](https://github.com/starbudweiser/TESSERaCT/releases/latest).
2. Unzip it and drag TESSERaCT into your Applications folder. The app is signed and notarized.
3. Open it and click its icon in the menu bar.

![The menu bar panel](img/menubar-en.png)

## Create a first machine

1. In the panel, click "+" (or press ⌘N). The Discover page opens.
2. Pick a system, or **Linux** in the left column for a quick create.
3. Check the suggested name, processors, memory and disk, then confirm.
4. The app downloads the image, checks its checksum, creates the machine and starts it.

![The Discover page](img/new-discover-en.png)

The catalogue gathers BSDs, alternative Linux distributions and systems such as Haiku, Redox or OpenWrt. It renews itself every day. A "Coming soon" card marks a system with no image to download.

## Other ways to create

| Source | What happens |
| --- | --- |
| Linux | Quick create from a ready-made image (Ubuntu, Debian, Fedora…). Without a setup script you get a server; "Add…" installs a desktop and asks for a password. |
| macOS | Apple's latest version or an IPSW file. From macOS 27 on, the guest sets itself up. |
| Windows 11 for Arm | Downloaded from Microsoft or taken from an Arm64 ISO, installed unattended in about half an hour. You need your own license to activate it. |
| Template | A machine you saved earlier. |
| Dropped image | An ISO, an IPSW or a machine dragged onto the "New Virtual Machine" window. |
| Import | `tctl import-scan` finds UTM, VirtualBox, VMware Fusion and Parallels machines, `tctl import <path>` copies them. The original is not modified. ARM64 only. |

**Advanced** lets you choose the account, the hardware and the machine's folder.

## Use a machine

| Action | What it does |
| --- | --- |
| Start / Resume | Boots the machine or continues where it was |
| Shut Down | Asks the guest to shut down cleanly |
| Suspend | Saves memory to disk and frees it |
| Pause | Freezes the machine, which keeps its memory |
| Force Stop | Cuts the power; unsaved work is lost |

Running machines may not take more than 16 GB of memory together. Past that, a start is refused. A machine on its own is always allowed.

| Shortcut | Action |
| --- | --- |
| ⌘N | New machine |
| ⌘, | Settings |
| ⌘R | Start or resume |
| ⌥⌘S | Suspend |
| ⇧⌘S | Snapshot |
| ⌘D | Duplicate |
| ⇧⌘C | Copy SSH command |
| ⇧⌘T | Open in Terminal |

### Files, sharing and network

- A file dragged from Finder onto a running machine's window lands on the guest's desktop (guest tools required).
- Shared folders appear in "My Shared Files" on macOS, in `/mnt/shared` on Linux and as drive `Z:` on Windows.
- The clipboard carries text. Port forwarding makes a guest service reachable on `localhost`.
- USB devices (macOS and Linux guests) and bridged networking need a build of the app that carries the matching Apple profile.

![Sharing](img/machine-sharing-en.png)

### Settings

A machine's own settings (hardware, storage, sharing, network, SSH, USB, keyboard, automation, startup) open from its menu. Shut it down to change processors or memory.

App settings (⌘,) set the appearance (dark, sand light or automatic), interface size (90 to 150%, ⌥+, ⌥−, ⌥0), the very legible font, what happens to deleted machines, storage folders and the installation of `tctl`. The interface comes in French, English, Spanish and Italian.

![A machine's settings](img/machine-hardware-en.png)

## Protect your work

- A **snapshot** (⇧⌘S) keeps the machine as it is. "Revert…" discards everything since. A running machine keeps its memory too.
- **Duplicate** (⌘D) copies a shut-down machine, with a new name and address.
- A **template** ("Save as Template") creates identical machines. Accounts and passwords are part of it.

On an APFS disk, these copies share unchanged blocks.

![Snapshots](img/snapshots-en.png)

## The disk

- **Resize…** grows the disk of a shut-down machine. A disk cannot shrink.
- Quick Create Linux and macOS take the new space by themselves. Elsewhere, extend the partition inside the guest.
- `tctl resize` and the MCP server can also grow a running QEMU machine live.
- Compression (Linux and Windows) saves space at the cost of slower writes.

![Storage](img/machine-storage-en.png)

## Automate

Install `tctl` from Settings, "Command Line" page. The app has to be running.

```bash
tctl create ubuntu-26.04 --name "Test"
tctl wait test
tctl control test look
tctl snapshot test "Before"
tctl help all
```

For an AI agent, `tctl mcp` serves the tools on standard input and output, and `tctl skill` explains how to use them.

```bash
claude mcp add tctl -- tctl mcp
```

Each machine has an "Allow Automation" switch. A guest's screens and output may hold private data or text meant to mislead an agent.

![Automation](img/machine-automation-en.png)

`open -g -j -a TESSERaCT`, or the `--silent` argument, starts the app hidden: only its icon shows. Clicking the icon wakes it.

## Troubleshooting

| Symptom | What to do |
| --- | --- |
| `tctl` says the app is not running | Open TESSERaCT |
| Machine listed as "Not Available" | Reconnect its disk, or allow access in System Settings › Privacy & Security › Files and Folders |
| A suspended machine will not resume | Unlock the Mac, put a removed disk image back or discard the saved state |
| `ssh <machine>` fails | Turn on "Add machines to ~/.ssh/config" or use `tctl ssh` |
| A Linux desktop did not install | Read `/var/log/tctl-setup.log` in the guest, then `sudo systemctl start tctl-setup` |
| Snapshot refused | Eject the writable image, detach the USB device or shut the machine down |

## License and support

Apache-2.0, as is and without warranty. Source code: https://github.com/starbudweiser/TESSERaCT. Optional support: https://github.com/sponsors/starbudweiser.
