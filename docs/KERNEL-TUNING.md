# CachyOS Kernel & Runtime Tuning (Acer Nitro AN515-58)

Reference setup for **Acer Nitro AN515-58** (Intel Core i5-12500H Hybrid 4P+8E `x86-64-v3`, Intel Iris Xe + NVIDIA RTX 3050 Mobile, 31 GiB RAM + 31 GiB ZRAM, 2x NVMe Btrfs/LUKS, Limine).

## 1. Kernel selection

- **Primary**: `cachyos-v3/linux-cachyos` (+ `linux-cachyos-headers`, `linux-cachyos-nvidia-open`)
  - Built with Clang + ThinLTO + **AutoFDO + Propeller** targeting `x86-64-v3`, with `sched-ext`, `ntsync`, and `adios`.
  - Prebuilt `nvidia-open` module matches kernel updates without DKMS rebuilds.
- **Fallback**: `cachyos-v3/linux-cachyos-lts` (+ `linux-cachyos-lts-headers`, `linux-cachyos-lts-nvidia-open`).
- **Why not `-bore` / `-eevdf-lto` / `-bmq`**: Alternate flavors omit AutoFDO + Propeller, and `scx_lavd` replaces the in-kernel CPU scheduler at runtime anyway.

## 2. Runtime conflicts resolved

1. **TuneD `throughput-performance` overriding `vm.swappiness=10` (hurting ZRAM)**
   - CachyOS sets `vm.swappiness=100` in `/usr/lib/sysctl.d/70-cachyos-settings.conf` for ZRAM.
   - `tuned-ppd` mapped KDE's Performance mode to `throughput-performance`, which forced `vm.swappiness=10`.
   - **Fix**: `system/etc/tuned/profiles/cachyos-performance/tuned.conf` includes `throughput-performance` and restores `vm.swappiness=100`, mapped in `system/etc/tuned/ppd.conf`.
2. **`ananicy-cpp` conflicting with `scx_lavd`**
   - `scx_lavd` (`system/etc/scx_loader.toml`) handles hybrid P/E-core placement and latency-critical tasks in eBPF.
   - **Fix**: `ananicy-cpp.service` is disabled while `scx_loader.service` is active.

## 3. Apply & verify

```bash
# Preview changes
bash scripts/apply-kernel-tuning.sh --dry-run

# Apply to /etc and systemd
sudo bash scripts/apply-kernel-tuning.sh

# Verify
sysctl vm.swappiness
tuned-adm active
systemctl is-active scx_loader.service ananicy-cpp.service
cat /sys/kernel/sched_ext/root/ops
```

Expected output:
- `vm.swappiness = 100`
- `Current active profile: cachyos-performance`
- `scx_loader.service`: `active`, `ananicy-cpp.service`: `inactive`
- `sched_ext` ops: `lavd_*`
