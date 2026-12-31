# BeOS Guests

TESSERaCT runs BeOS 5 for Intel processors on an emulated PC. You need your own
CD: TESSERaCT doesn't include BeOS and doesn't download it. BeOS for PowerPC is
not supported.

## Creating

In **New Virtual Machine**, choose **BeOS 5**, then **Choose CD Image…**. An
ISO, Toast, BIN or IMG image of the whole CD works. From the command line:

```sh
tctl create beos --iso "/path/to/BeOS 5.iso"
```

TESSERaCT copies what it needs from the CD into the machine, so the image can be
put away afterwards. The disk is 4 GB unless you choose another size, and is
already partitioned.

## Installing

The machine starts from the CD.

1. If BeOS says the graphics card isn't supported or that there is no room for a
   swap file, click **OK**.
2. Open the BeOS volume, then **apps** and **Installer**.
3. Click **Begin**, then **Go Ahead**, then **Initialize** each time you are
   asked.
4. Answer **No** to the boot manager.
5. Choose **Restart** in the Be menu. The machine now starts from its disk.

## If BeOS stops on a grey screen

Some pressings of the CD never reach the desktop. Restart the machine, hold the
space bar while it starts, then choose **Select safe mode options**, tick **Safe
mode**, **Return to main menu** and **Continue booting**.

## Colour and screen size

BeOS has no driver for the emulated graphics card. When it creates the machine,
TESSERaCT writes the VESA driver's settings file into the CD's BeOS files:
1600 by 1200, 16-bit colour (65,000 colours). The installer copies it, so the installed BeOS
starts that way. The CD itself, installer included, stays in grey at 640 by 480.

That driver stops at 16 bits: asked for 24 or 32 bits (16 million colours),
BeOS says the graphics card is not supported and falls back to grey.

Widescreen sizes don't work either. The boot screen uses them, but the desktop
stays 640 by 480 in the top left corner. The sizes that fill the screen are
1024 by 768, 1280 by 1024 and 1600 by 1200. **Screen** in Preferences can't
change them.

For another size, in BeOS's Terminal (in **apps**), then restart BeOS:

```sh
echo "mode 1280 1024 16" > ~/config/settings/kernel/drivers/vesa
```

The window takes the size of BeOS's screen, one BeOS pixel for each point of the
Mac's screen.

BeOS starts with a US keyboard layout. Pick another in **Keymap**, in its
preferences.

## Mouse

BeOS's PS/2 mouse only reports movements. Click in the window to give BeOS the
pointer, and press **Control-Option** to get it back.

## The PC BeOS runs on

A Pentium II, 512 MB of memory, IDE disks, a VGA card, an NE2000 network card
and a Sound Blaster 16. The x86 code is translated, so it is much slower than a
native guest, though BeOS stays usable.

A BeOS machine can't be suspended or snapshotted with its memory, has no guest
tools, shared folders or shared clipboard, and takes a disc only when it starts.
BeOS doesn't respond to **Shut Down** from the Mac: shut it down from its Be
menu, then force it off once it says it is safe.
