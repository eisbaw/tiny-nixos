# Tiny NixOS images

Five boot-tested x86-64 BIOS images explore the disk cost of NixOS activation, systemd, and an on-device Nix package manager. Each directory includes its disk, SHA-256 checksum, experiment sources, and a QEMU serial-console test.

| Variant | Disk (MiB) | PID 1 | NixOS activation | Nix in guest |
|---|---:|---|---|---|
| [systemd](systemd/) | 25.27 | systemd | Yes | No |
| [systemd-slim](systemd-slim/) | 18.83 | systemd | Yes | No |
| [busybox-activation](busybox-activation/) | 8.06 | BusyBox | Yes | No |
| [busybox-initramfs](busybox-initramfs/) | 4.00 | BusyBox | No | No |
| [busybox-with-nix](busybox-with-nix/) | 31.61 | BusyBox | Yes | 2.28.3 |

The serial consoles grant root access. The images use RAM for writable state. The BusyBox variants start services through inittab. The Nix-equipped variant can build a local derivation offline and install it in a temporary profile. Its single-user builds run with sandboxing disabled.

Open a variant directory for its test command. The two systemd directories include pinned rebuild scripts. The BusyBox directories contain the experimental source files and ready-to-boot disks.
