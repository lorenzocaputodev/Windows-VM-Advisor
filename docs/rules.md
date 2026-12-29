# Deterministic rules

Windows-VM-Advisor uses local, deterministic rules and a curated guest catalog. It does not fetch live ranking data at runtime.

## Readiness rules

### NOT READY

Use `not_ready` when practical VM use is blocked, for example:

- the host is ARM-based or 32-bit (the catalog only contains x64 guests)
- hardware virtualization is not available
- hardware virtualization is disabled in firmware
- the tool runs inside a virtual machine without nested virtualization
- host RAM is below the practical desktop VM floor
- no local fixed drive with at least `40 GB` free remains suitable for VM storage
- no guest option remains practical after evaluating the host

### RAM comparisons

Windows reports less RAM than is installed because firmware and integrated graphics reserve a share of it. All host-RAM threshold checks use the size of the installed modules, or the reported value rounded up when Windows does not return it, so an 8 GB laptop reporting 5.9 GB counts as 8 GB. Resource caps for the guest still use the reported value.

### LIMITED

Use `limited` when the host can still run VMs, but lighter choices are safer, for example:

- host RAM is below `8 GB`
- the system drive is tight even though another fixed drive can hold VM files
- the preferred VM storage location is workable but still below `80 GB` free
- Hyper-V, a feature built on it (such as WSL 2), or Memory Integrity may interfere with some desktop hypervisors
- only conservative or downsized guest profiles make sense

### OK

Use `ok` when:

- no readiness blocker exists
- at least one guest reaches the `recommended` tier
- mainstream guest options fit without obvious host stress

## Guest ranking rules

- `Guest auto` stays neutral and lets the best practical entries rise naturally.
- `Guest windows` and `Guest linux` bias that family, but do not hard-filter the full ranked list.
- Lighter Linux options climb on constrained hosts.
- Linux Mint and Ubuntu LTS remain the strongest mainstream Linux desktop choices.
- Debian Stable and Lubuntu remain the clearest lightweight Linux options on tighter hosts.
- Fedora Workstation, openSUSE Leap, Arch Linux, and NixOS stay available for stronger or more technical hosts.
- Rocky Linux and FreeBSD remain valid specialist guests, but they usually fit lab-oriented or server-like use better than a default desktop VM.
- Fedora Workstation and openSUSE Leap reach `recommended` only on strong hosts (catalog flag `strong_host_for_recommended`).
- A catalog entry can carry a `vm_note`, shown on its VM profile only when the guest is usable (for example the Rocky Linux 10 CPU requirement and Kali's ready-made VM images).
- Fit reasons should explain the guest’s practical role on the host, not just a resource cap.
- Concrete host blockers should outrank role-oriented scope wording when a guest is clearly blocked by storage, RAM, firmware, or another practical host constraint.
- Windows 10 remains the more forgiving Windows fallback, but it reached end of support on 14 October 2025. It is capped at `possible` and carries a security note.
- Windows 11 ranks high only when RAM, storage, and SLAT are favorable. The host TPM, Secure Boot, and UEFI state do not gate it, because the hypervisor provides a virtual TPM, UEFI firmware, and Secure Boot to the guest.
- LTSC and IoT Windows variants are intentionally excluded from the main catalog to keep the product simpler and easier to understand.
- Kali Linux stays specialist by metadata and usually remains below default desktop choices unless the surrounding host context makes it a sensible lab guest.
- Recommended, Possible, and Not recommended should separate genuinely practical fits from second-tier or specialist options.

## Hypervisor rules

- Respect the explicit hypervisor preference when it is still practical.
- Prefer an already installed suitable hypervisor in `auto` mode.
- Fall back to the safer supported option when the preferred one is blocked.
- Treat Hyper-V and Memory Integrity as a heavier penalty for VirtualBox than for VMware Workstation. Together they lower VirtualBox to `limited` but never block it, because VirtualBox 6 and later can run on the Windows Hypervisor Platform.

## VM profile rules

- Start from family defaults and the selected `Mode`.
- Shift the profile using the catalog entry’s typical fit:
  - `light` guests lean one step lighter
  - `balanced` guests keep the requested mode
  - `performance` guests lean one step heavier
- Cap vCPU to half of the host’s logical threads.
- Cap memory against host-safe headroom while preserving a practical guest minimum.
- Current free RAM is a moment-in-time reading, so it never changes rankings, labels, or profile sizes. It only adds an advisory note to the profile and a readiness limitation that does not affect the readiness state.
- A guest whose target RAM had to be reduced because of the host's installed RAM ranks slightly lower than one that fits as designed (light guests lose less), so lighter guests climb on small hosts.
- When a Windows guest would leave the host less than the reserved memory, the profile carries a note to keep other applications closed.
- Cap disk to preserve host free space.
- Choose the VM storage location per guest. Internal SSDs come first, then hard disks, then USB drives; FAT and FAT32 drives are never used. A drive must hold the smallest guest disk plus the `20 GB` host reserve, and among similar drives the one that holds the whole planned disk wins.
- A catalog entry can set `min_vcpu` and `min_memory_mb` from the guest's official requirements (Windows 11: 2 vCPU; Ubuntu LTS: 2 vCPU and 6 GB). A guest is not recommended when the host cannot spare them.
- Record profile reduction notes when the host forces a smaller starting profile.

## Safety principle

When uncertain, prefer the safer and lighter guest or VM profile instead of an aggressive one.
