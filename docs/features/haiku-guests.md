# Haiku guests

[Haiku](https://www.haiku-os.org) is the open-source heir of BeOS. TESSERaCT
offers its official release for Intel processors in **Discover Systems**. The
machine is an emulated x86-64 PC: it is slower than a native guest, but Haiku
stays comfortable.

## Install

1. In **Discover Systems**, choose **Haiku**, then **Download and Create Machine**.
2. In Haiku, pick your language and keyboard (there is a **French (Mac)**
   layout), then **Install Haiku**.
3. Click **Set up partitions**, select the partition of the hard disk, then
   **Partition › Format › Be File System**. Confirm, and close the window.
4. Choose that partition as the target and click **Begin**. When it is done,
   click **Restart**.

The machine now starts from its disk. The CD stays attached and is only used
again if the disk has no system.

## Screen, mouse and shutdown

Haiku starts at 1920 by 1200 in 16 million colours. The pointer moves freely in
and out of the window, and **Shut Down** from the Mac works.

## The PC Haiku runs on

A 64-bit processor with several cores, IDE disks, a VGA card, an Intel network
card, Intel HD Audio and a USB tablet. The machine can't be suspended with its
memory and has no guest tools or shared folders.
