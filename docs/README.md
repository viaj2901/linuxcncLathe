# Lathe CNC: project documentation

Status: **rev F, 2026-12-12**. Commissioning in progress; results are in [04](04-Commissioning-Tests.md).

This folder records how the lathe is built and configured *today*. It also lists the problems found in the review and the tests that validate each component. Anything marked **TBD** or ⚠ has not been confirmed on the machine.

| Document | Content |
|---|---|
| [01-Hardware-and-Wiring.md](01-Hardware-and-Wiring.md) | Component list, specifications, connection tables per link |
| [02-Software-Configuration.md](02-Software-Configuration.md) | Raspberry Pi / LinuxCNC / Remora / spindle drive software, HAL signal map, where the files live |
| [03-Review-Findings.md](03-Review-Findings.md) | Problems found in the configuration, wiring and code, ranked, with proposed fixes |
| [04-Commissioning-Tests.md](04-Commissioning-Tests.md) | Step-by-step startup test for each component, with pass criteria and a results table |
| [patches/](patches/README.md) | Config patches for the Pi (git diff) with apply/rollback and post-checks |
| [diagrams/Lathe-Wiring.drawio](diagrams/Lathe-Wiring.drawio) | draw.io diagrams: 1 overview, 2 axis step/dir, 3 inputs, 4 spindle, 5 power & network |

Open the diagrams with draw.io desktop, app.diagrams.net, or the VS Code "Draw.io Integration" extension. Red dashed items are unverified.

## System at a glance

```
             Ethernet / UDP (Remora)                 STEP/DIR (XP/XD)
 Raspberry Pi 5 ───────────────────────── EC500 ───────────────────────── G214 X ── SM3016 X ─belt 20:44─ screw 10 TPI
 LinuxCNC 2.9.3   10.10.10.11  ↔  10.10.10.10   │  STEP/DIR (YP/YD)
      │                                         ├─────────────────────────── G214 Z ── SM3016 Z ─belt 20:40─ screw 11 TPI
      │ USB → USB-UART /dev/ttyUSB0 115200      │  IN10 ← TL-W3 X home/limit   IN11 ← TL-W3 Z home/limit
      ▼                                         │  IN01/02/03 ← E6B2 encoder Z/A/B (on spindle, 1:1)
 EVLDRIVE101-HPD ── BLDC 750 W ─belt 24:48─ Spindle  │  OT05 → spindle-drive cooling fan
 (custom FOC firmware)                          └─ NVMPG pendant
 48 V PSU: G214 ×2, EVLDRIVE101-HPD, power/shunt board → +24 V (EC500, sensors) and +5 V (G214 opto common)
```

## Source locations

| What | Where |
|---|---|
| LinuxCNC config (copy exported from the Pi, git repo) | `7.3-Software/7.3.5-ExportFromRaspberry/linuxcncLathe/` |
| Active INI / main HAL | `lathe-remora-ec500.ini`, `lathe-remora-ec500.hal` |
| Remora board config (flashed to EC500) | `linuxcncLathe/Remora/lathe-ec500-rt1052-DMA.txt` (uploaded with `upload_config.py`) |
| Spindle HAL component `stMcpDrive` | `7.3-Software/7.3.5-ExportFromRaspberry/stMcp/stMcp/LinuxcncMcp/` |
| Spindle drive firmware (STM32G071), production | `7.3-Software/7.3.6-BLDCFirmware/BldcDrive/Lathe/` (STM32CubeIDE). `Spindle/` = experimental, not production |
| Fusion 360 post-processor | `7.3-Software/7.3.4-PostProcessor/linuxcnc turning.cps` |
| Pi / LinuxCNC install notes | `7.3-Software/7.3.2-LinuxCNC/HowToInstallLinuxCNC.docx` |
| Axis scale calculation | `7.1-Electronic/Motor/Stepper.xlsx` |
| Last EC500 boot log | `tmp/EMC500Output.txt` |

## Open points: information still needed

1. Is XP-/XD- on the EC500 a driver output or a ground pin? (F-03; to measure in T-05.1.) CN2-4 is fed by the power board +5 V ✅.
2. The power board schematic PDF is not up to date (+5 V measures 5.046 V). What are the as-built shunt divider values and the real trip voltage (F-09)? The bus is 47.89 V.
3. SM3016: full coil confirmed (≈ 3 Ω), both drives at 2.1 A ✅. Lead colours ❓.
4. BLDC Hall wire colours ❓ (not documented; record them when the connector is open).
6. The OT05 cooling fan: its voltage and current, and does OT05 drive it directly or through a relay/MOSFET?
7. 48 V PSU model and rating, fuses, mains switch. Is the 24 V for the sensors the power board's 24 V?
8. Raspberry Pi power supply model (under-voltage logged, F-21).
10. The spindle drive keeps talking over serial with the 48 V off (it reports a 3–4 V bus and an under-voltage fault). Where does its logic supply come from: the serial adapter, the level converter, or a separate supply? (Seen 2026-12-12.)
9. The crash after touch-off (deferred). **Likely cause found 2026-12-12: X lead-screw end-float made X shift by about 0.25 mm (F-28). Shimmed; repeatability is now within 0.02 mm. Re-check touch-off.** See also F-01, F-02, F-20, F-26.

## Revision history

| Rev | Date | Change |
|---|---|---|
| A | 2026-12-11 | First as-is documentation from the project files and the owner's answers |
| B | 2026-12-11 | Power/shunt board schematic added: +5 V / +24 V sources, 48.3 V shunt trip (F-09), +5 V divider (F-20), full-coil stepper current (F-13), POLE_PAIR_NUM location |
| C | 2026-12-11 | Measurements: +5 V = 5.046 V (F-20 closed), 48 V = 47.89 V; G214 set to 2.1 A; OT05 fan confirmed; firmware copy in project outdated (POLE_PAIR_NUM 4 in latest) |
| D | 2026-12-11 | Production firmware identified (`BldcDrive`, POLE_PAIR_NUM 4); stepper phase ≈ 3 Ω, full coil, both drives 2.1 A |
| E | 2026-12-11 | SSH audit of the Pi: config identical to export, LinuxCNC package 2.9.3, Remora v3.1.3, EC500 at 10.10.10.10, latency ±6.8 µs; new F-21 (Pi under-voltage), F-22, F-23; patch 0001 prepared |
| F | 2026-12-12 | Commissioning live over SSH: patch 0001 applied and checked (homing, limits, G7, override); spindle link fixed (re-plug); T-07.1 encoder 80 counts/rev; T-08.3 pole pairs OK; new F-24; patch 0002 (encoder sign, filtered speed-in, at-speed band) applied |
