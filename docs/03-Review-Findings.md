# 03: Review findings

Review date: 2026-12-11. Scope: the project files (config exported from the Pi, Remora JSON, `stMcpDrive`, spindle firmware, post-processor, test programs, datasheets) plus the owner's answers. Nothing has been measured on the machine yet. Items marked "verify" are hypotheses to confirm with the tests in [04-Commissioning-Tests.md](04-Commissioning-Tests.md).

Severity: **S** = safety · **A** = can break parts or the machine · **B** = functional problem · **C** = clean-up.

| ID | Sev | Area | Finding | Status |
|---|---|---|---|---|
| F-04 | S | Safety | No physical E-stop; machine enable depends only on Remora comms | open |
| F-06 | S | Spindle | Spindle keeps running if LinuxCNC, USB or `stMcpDrive` stops | **fixed** 2026-12-13: patch 0017 (LinuxCNC watchdog: machine off + message within 0.5 s) and patch 0018 (drive firmware: stop the motor after 0.5 s without a host request). T-08.9c/d: spindle at 0 rpm ≈ 1.5 s after the link is lost, link still down |
| F-05 | S | HAL | Home switches are at the + end but wired to `neg-lim-sw-in` | **fixed + verified** (`9c3d3fe`; X and Z trip as max hard limit) |
| F-03 | A | Wiring | G214 step/dir common and XP-/XD- to GND need checking | verify |
| F-09 | B | Power | Shunt trips at 48.3 V (schematic); bus measured 47.89 V, only 0.4 V margin | not conducting at idle ✅; measure real trip (T-01.4) |
| F-20 | A | Power | Power board +5 V buck divider reads 1 k/1 k = 2.46 V | **closed**: measured 5.046 V |
| F-21 | A | Pi power | Repeated Raspberry Pi under-voltage (5 V input 4.79 V, throttled=0x50005 with machine on) | 30 W charger → 130 W laptop USB-C: 4.87–4.93 V, `0x0` so far; still not 5 A-capable, monitor |
| F-22 | C | Pi | CPU governor `ondemand` instead of `performance` | **fixed** 2026-12-11 (systemd `cpu-performance.service`) |
| F-23 | B | Spindle link | Serial adapter is an FTDI **US232R** (normally RS-232 levels); the STM32 UART is 3.3 V TTL | **closed**: RS-232 → 3.3 V level converter fitted |
| F-24 | B | HAL spindle feedback | `spindle.0.speed-in` gets the raw `PRUencoder` velocity: 1 count per 1 ms period = 12.5 rev/s = **750 rpm steps**, no filtering. G95/G33 feed follows this noise | open (found in T-07.1) |
| F-25 | C | Realtime | One 4.5–4.9 ms servo-thread overrun ("Unexpected realtime delay") when the machine is switched on and the Remora link starts | observe |
| F-26 | B | Axis scale / backlash | Z moves 0.44 % short (49.78 for 50); Z backlash 0.16 mm; X +0.24 % (marginal). Lead values 2.32 / 2.528 mm in Stepper.xlsx are probably 11 TPI / 10 TPI imperial screws | SCALE fixed (patch 0004) and verified: Z 50.00/50, X 25.03/25; Z nut play 0.20 mm (not adjustable): `BACKLASH = 0.20` (patch 0005, `5f21c7b`), verified: lost motion 0.02 mm. **Closed**; X lost motion 0.01 mm after the F-28 shim |
| F-27 | C | Pi / restart | Out-of-memory kill of LinuxCNC's error dialog (`wish8.6`, 1.6 GB) at 12:37; `stMcpDrive` vanished once after a quick restart | observe; restart procedure changed |
| F-28 | **A** | X axis | X ends 0.25 mm off after 10 rapid cycles (Z OK). The DRO is correct, so steps are lost or something slips. **Prime suspect for the crash after touch-off** | **fixed 2026-12-12**: X screw end-float, shimmed. T-05.5.4 within 0.02 mm; T-05.5.1 re-run X/Z 0.01 mm. **Closed** (watch the shim) | **Reopened 2026-12-13:** ≈ 0.95 mm X loss between T-12.5 and T-12.6 (homing switch check, F-33). Confirmed without load: T-05.5.5 (30 rapid cycles, home switch reference) X 0.21 mm, Z 0.02 mm. Slow (5 mm/s) loses more: 0.317 mm (T-05.5.6). Indicator confirms 0.3 mm real loss (T-05.5.7). Marks (T-05.5.8): the **motor rotor** ends ≈ 85–90° short per 30 cycles; belt, both pulleys, screw and thrust are fine. So the X motor/drive loses steps: suspects are torque (2.1 A since 2026-12-11, half/full-coil wiring not confirmed, F-13; drag added by the shim), mid-band resonance at ≈ 4 rev/s, or missed STEP pulses (shared +5 V opto common, F-03). T-05.5.10: X T1 (ADJUST, resonance tuning) at the CW end vs Z mid; **T2 standby ≈ 0 % on both** (no holding current 1 s after the last step, so a stationary axis is held only by screw friction; also relevant to F-31 chatter and oversize parts). T1 → 12 o'clock and T2 → 50 % did not help (T-05.5.11). **Root cause 2026-12-13: faulty X G214 drive.** Replaced by the spare: 0.005 mm after 30 slow cycles (T-05.5.13), X motor only warm. **Fixed** (old drive labelled faulty); re-check under cutting load (T-12.6)
| F-31 | B | Machine rigidity | Clean-up turning in 6061 (T-12.2, S800, 0.4 mm radial, 0.08 mm/rev): heavy vibration, thread-like marks, part 0.25–0.44 mm over size in diameter. The spindle speed stayed within −5 %, so the drive is not the cause. The tool is pushed away by 0.12–0.22 mm radially: something in the tool → tool post → compound → cross-slide → X screw chain is loose or flexible (the X shim from F-28 is a suspect). Also check tool height and the insert (DCMT, a steel grade, without lubricant on aluminium) | open. Push test 2026-12-13 (≈ 5 kg by hand, dial indicator): tool tip X **±0.3 mm**, cross-slide X 0.05 mm, tool tip vertical 0.1 mm. So most of the flex is **above the cross-slide** (tool overhang, tool post, compound). The owner cannot stiffen it for now. Work-arounds: light depths, a spring pass (repeat the last pass at the same size), a sharp positive insert with lubricant on aluminium |
| F-32 | C | Remora feedback | The LinuxCNC print log has ≈ 23 000 `Spike filter active[j][n]: value` lines since 13:34 (2026-12-13): ≈ 10 700 each for [1][1] and [1][2], 816 each for [0][1] and [0][2], values a few hundred (e.g. 251, 504, −760). It comes from the Remora driver's filter on position feedback. It may be harmless (late packets) or a sign of missed feedback; relevant to the crash topic | **explained, low risk** (2026-12-13, source `~/Remora-RT1052-cpp/LinuxCNC/components/Remora-eth/remora-eth-3.0.c`, `pru_read`): if a joint's step count changes by more than M = 250 counts in one 1 ms servo period, the driver holds the old feedback for up to n = 2 periods, then accepts it. With SCALE 44 346.5 steps/mm, 250 counts/ms = **5.6 mm/s**, so every move faster than that (G0 at 11 mm/s) triggers it: the logged values 251 / 504 / −760 are 1, 2 and 3 periods of normal motion. The count is what the step generator really sent, so no steps are lost; the feedback just lags 2 ms during rapids. Fix if wanted: raise M above 11 mm/s × 44.35 = 488 (e.g. 600) and rebuild the driver |
| F-33 | **A** | Remora / homing | **Collision 2026-12-13 15:48 (no damage), very likely the mechanism of the original crash after touch-off.** Some time after the 13:35 homing and before 14:23, the Pi lost the EC500 link (`Ethernet ERROR: Resource temporarily unavailable`, driver: 3 receive timeouts in a row → `remora.status` 0). When the link came back, the EC500 step counters had restarted from zero (EC500 reboot), so joint feedback jumped by **X −777 284 counts (−17.53 mm) and Z +648 666 counts (−14.63 mm)**. The spike filter held it for 2 ms, then accepted it. LinuxCNC still showed the joints as homed. The 14:35 touch-off was taken in this shifted frame, so all cutting matched. Home All at 15:47 restored the true frame, so the G54 offsets became wrong by ≈ 17.5 / 14.6 mm, and `G0 X26.5 Z2` drove the tool into the stock. Logs: `~/crash-2026-12-13/` on the Pi. The homing also showed **≈ 0.95 mm of real lost X steps** after 14:35 (F-28 again) | **root cause found, guarded 2026-12-13.** The owner switched off the 48 V supply to swap the J-Link and serial cables on the spindle drive (patch 0018 flash, T-08.9). The EC500 is powered from the 48 V bus (power board 24 V buck), so it restarted and its counters came back from zero. A plain link drop does **not** reset the counters (T-13.5). **Rule: any 48 V power cycle = Home All again.** Patch 0019 enforces it: a link loss while not in E-stop trips at once; a restart during E-stop is caught on reset by the counter jump if ≥ 0.5 mm (patch 0019b), so an undetected shift is at most 0.5 mm. Patch 0019 installed, T-13 passed. Patch 0019 (`ec500-link-guard.hal`): on loss of the EC500 link while enabled, or a feedback jump ≥ 2 mm in 1 ms, E-stop + message + un-home both joints; `NO_FORCE_HOMING = 0` so MDI and programs are refused until homed again. Tests T-13. Then find why the EC500 restarts (UART debug output, power) |
| F-29 | C | EC500 firmware (Remora RT1052 v3.1.3) | The TFTP config upload erases only 8 KB, but a JSON over 7680 bytes plus the 512-byte header does not fit: the tail is corrupted and the CRC check rejects it. Later uploads in the same boot read stale cache. The 8939-byte JSON could no longer be uploaded | worked around: upload a minified JSON (≤ 7680 bytes), once, right after an EC500 power cycle. Checked with the UART boot log |
| F-30 | C | INI limits | Joint `MAX_LIMIT` = `HOME` = 0.0. When the machine is switched off, motion copies pos-fb into pos-cmd; with Z parked at home, pos-fb +0.00045 gave "Exceeded POSITIVE soft limit on joint 1 / must be unhomed" | patches 0007 (`357b86d`, joint MAX_LIMIT 0.5) and 0008 (`071f5fb`, HOME −0.05 so the axes park inside the axis limit too). **Closed** 2026-12-13: 3 × machine off/on with no message, world jogs stop at 0 |
| F-31 | C | HAL | `st-mcp-drive.hal:42` writes the signal `spindle-fault-under-volate` (typo), `custom_postgui.hal:15` reads `spindle-fault-under-voltage`, so the pyVCP under-voltage LED can never light. A scan of all signals found no other writer/reader mismatch | **fixed** (patch 0009, `af98001`): LED lit in T-08.8 |
| F-01 | A | G-code | Startup is radius mode (G8) but programs are diameter mode (G7) | **fixed** (`9c3d3fe`, G7 active at start); residual risk: G8 persists after MDI/programs, check the Touch Off label (mm diameter) |
| F-02 | B | INI | `NO_FORCE_HOMING = 1`, no position file; G53 moves are meaningless unhomed | **fixed 2026-12-13**: patch 0019 sets `NO_FORCE_HOMING = 0` (T-13.2: MDI refused until homed) |
| F-11 | B | Motion | 1/256 µstep needs 490 kHz at 11 mm/s = 98 % of the Remora maximum | open |
| F-07 | B | Spindle FW | `POLE_PAIR_NUM = 8` in the experimental copy; production `BldcDrive` has 4 | **closed** 2026-12-12: T-08.3 drive 300 rpm = encoder 302 rpm, motor 600 rpm (belt 2:1) |
| F-13 | B | Steppers | 3.0 A was too high for the full-coil connection | **fixed**: set to 2.1 A, check temperature. Confirmed 2026-12-13: both motors full coil (X 2.62/2.74 Ω hot, Z 2.44/2.45 Ω, T-05.5.10). X motor runs very hot, Z warm: see F-28 (X T1 at the CW end) |
| F-10 | B | stMcpDrive | Busy loop at 100 % CPU; SIGTERM not handled; log flood; **serial link to the drive lost about every 20 s** (spindle speed frozen 0.5–1 s) | busy loop, log flood and Close() segfault fixed by patch 0010. **Link losses fixed by patches 0014/0015** (ASPEP header/payload pause 1 → 5 ms, timeout 100 ms, split replies joined); release build in patch 0016, checked 2026-12-13: 0 losses. Still open: SIGTERM handling; LinuxCNC will not start without the adapter |
| F-08 | B | HAL | Spindle index not connected, so G33/G76 threads won't line up between passes | **fixed** (patch 0006, `564d728`): index on every turn at the same count; G33 in air within 0.008 mm, test thread cut OK (T-09.3) |
| F-14 | C | HAL | At-speed ±1 % with no absolute band; M4 sign not handled | **closed** 2026-12-12: patch 0002 applied; at-speed OK at S100/S1000/S1500 M3 and S300 M4 (drive reports negative rpm in M4) |
| F-15 | C | Remora | QDC index data bit 4 collides with the IN01 digital input bit | **fixed** (patch 0006): IN01 module removed from the EC500 JSON, verified in the boot log |
| F-16 | C | CAM | `G28 U0` / `G28 W0` in older programs are invalid in LinuxCNC | open |
| F-17 | C | Wiring | G214 FAULT outputs not monitored | open |
| F-12 | C | INI | Small INI errors (accel, override, final vel) | **fixed + verified** (`9c3d3fe`) |
| F-18 | C | Config mgmt | Uncommitted changes; two different Remora step lengths in circulation | open |
| F-19 | C | stMcpDrive | Minor code issues (uninitialised state, divide by zero, unused params, hard-coded port) | open |

---

## F-04: No emergency stop (S)

`iocontrol.0.emc-enable-in` is driven only by `remora.status` (`lathe-remora-ec500.hal:15`). Nothing physical can stop the steppers or the 750 W spindle except mains.

**Fix:**
1. Fit a 2-channel latching E-stop.
   - Channel 1 drops a contactor that removes 48 V from the drives. Keep the shunt regulator on the drive side of the contactor so that regen energy is still absorbed.
   - Channel 2 goes to the EC500 `EP` input (P4_16, `remora.input.30`).
2. Chain both signals in HAL (polarity to confirm in T-04):

```hal
# replace:  net remora-status <= remora.status => iocontrol.0.emc-enable-in
loadrt and2 names=estop-and
addf estop-and servo-thread
net remora-status  <= remora.status    => estop-and.in0
net estop-ext-ok   <= remora.input.30  => estop-and.in1
net estop-chain    <= estop-and.out    => iocontrol.0.emc-enable-in
```

## F-06: Spindle does not stop on communication loss (S)

- The firmware has no MCP/ASPEP timeout: the motor keeps its last speed reference.
- `stMcpDrive` traps only SIGINT (`stMcpDrive.c:167`). LinuxCNC stops userspace components with SIGTERM, so the process dies without sending Stop.
- Unplugging the USB adapter, a crash of `stMcpDrive`, or a LinuxCNC crash therefore leaves the spindle turning.

**Fix:**
1. Firmware: a watchdog that calls `MC_StopMotor1()` if no valid MCP frame arrives for about 300 ms while the motor runs. `stMcpDrive` polls continuously, so normal traffic already acts as a heartbeat.
2. `stMcpDrive`: add `signal(SIGTERM, inthand);` and send `Stop` before closing the port.

## F-05: Limit inputs on the wrong side (S)

`lathe-remora-ec500.hal:39` and `:52` connect the home switches to `joint.N.neg-lim-sw-in`. Homing searches in + (`HOME_SEARCH_VEL = 5.0`), the soft limits are `MIN −120/−300, MAX 0`, and `HOME_OFFSET` is positive, so the switches are at the **+** end. After homing, a switch that trips is reported as a *negative* limit. LinuxCNC then allows motion in the + direction, which is further into the switch.

**Fix:**
```hal
net both-home-x => joint.0.pos-lim-sw-in      # was neg-lim-sw-in
net both-home-z => joint.1.pos-lim-sw-in
```

## F-03: Step/dir hook-up to the G214 (A, verify)

The G214 CN2 inputs are opto LEDs with a **shared anode on CN2-4 (+5 V)**; STEP and DIR are the cathodes. The reported wiring is XP+ → STEP, XD+ → DIR, XP- and XD- → "GND". Two things are unknown:
1. What feeds CN2-4. If it is open, the drive cannot see any pulses, so something must be connected.
2. Whether EC500 XP-/XD- are line-driver outputs. If they are, tying them to GND shorts the driver on every pulse. That can cause driver heating, distorted edges, and missed or extra steps at 490 kHz.

Because the anode is shared, a true differential connection is impossible. The clean wiring is EC500 +5 V → CN2-4, XP+ → STEP, XD+ → DIR, with XP-/XD- left open if they are outputs. Measure before changing anything (test T-05.1).

## F-09: Shunt threshold too close to the bus voltage (A)

The schematic (`SCH_Schematic1_2026-12-11.pdf`, power stage page) sets the trip at 10 V (LM4040D, ±1 %) × (38.3 k + 10 k) / 10 k = **48.3 V**, so somewhere in 47.8–48.8 V. Two problems:

- **Too close to the PSU.** A 48 V PSU is typically adjustable ±10 % and is often shipped slightly high. At 48.5 V the shunt conducts permanently and heats RES1/RES2. At the low end of the tolerance it already conducts at 47.8 V.
- **No comparator hysteresis visible** (R10–R12 are 0 Ω). The MOSFET may chatter around the trip point. That is acceptable for a shunt, but check RES1/RES2 temperature.

The upper limit is the firmware trip, `OV_VOLTAGE_THRESHOLD_V = 52` (`drive_parameters.h:105`), which turns the PWM off.

**Measured 2026-12-11:** bus = 47.89 V. That is 0.41 V below the nominal trip and *inside* the trip's tolerance band (47.8–48.8 V). The +5 V rail showed that the schematic is not up to date (F-20), so the fitted resistors may differ. First check whether the shunt LEDs are lit, or RES1/RES2 are warm, with the machine idle. Then measure the real trip (T-01.4).

**Fix (if the trip really is ≈ 48.3 V):** change R8 and R17 to **40.2 kΩ**. The trip becomes 50.2 V ± 0.5 V, which keeps the window PSU max (≈ 48.5 V) < trip < 52 V. Then measure: T-01.1 (PSU), T-01.4 (trip), T-08.6 (bus during deceleration).

The old `OverVoltageShuntRegulator.xlsx` (24 V design, R1 27 k / R2 5 k) is obsolete and should be marked as such.

## F-20: Power board +5 V output level (A, verify)

The text extracted from the schematic PDF gives R5 = R6 = 1 kΩ on the +5 V LM2576HV-ADJ (U11). The output would then be 1.23 × (1 + 1/1) = **2.46 V**. That rail feeds the G214 CN2-4 opto common for both axes:
- At 2.5 V the opto LED (V_F ≈ 1.45 V) gets only a fraction of the 5 mA the manual specifies.
- With 1 µs pulses at up to 490 kHz, a weakly driven HCPL2531 can miss pulses. That would be silent lost steps, and the DRO would still look correct.

This is a credible contributor to the position errors. The values were read from the PDF text, not from a rendered drawing, so **measure the rail first** (T-01.8).

**Closed 2026-12-11:** the rail measures **5.046 V**. The board as built differs from the schematic PDF; update the schematic to the as-built values.

**Fix if confirmed:** R5 (top) ≈ 3.09 kΩ with R6 = 1 kΩ gives 5.03 V. Alternatively, feed CN2-4 from the EC500's own +5 V if it has one.

## F-01: Diameter/radius mode mismatch (A; related to the touch-off crash)

- The Fusion post outputs `G7` (diameter mode) and doubles X.
- The INI startup code `G18 G21 G90` (`lathe-remora-ec500.ini:49`) leaves LinuxCNC in **G8 radius mode** after start-up and after every reset.
- If X is touched off in G8 while entering the measured *diameter*, the X origin is wrong by the radius. When the program switches to G7, X targets come out half as far from the centreline as expected, and the tool goes into the part.

**Fix (independent of the deeper crash analysis):**
```ini
RS274NGC_STARTUP_CODE = G7 G18 G21 G40 G90 G54
```
Then always touch off X by entering the **diameter**. The full crash analysis is deferred at the owner's request.

**Residual risk (seen 2026-12-12, T-10):** G7 is only the start-up state. Any MDI line or program that sets G8 leaves LinuxCNC in radius mode until G7 or a restart. During T-10 the Touch Off dialog said "mm **radius**" because a G8 from the T-05.4 MDI test was still active. Before every X touch-off, check the dialog label: it must read "mm **diameter**". If it reads radius, cancel, run `G7` in MDI and touch off again. Entering a diameter in G8 puts the X origin out by the radius, and a later G7 move to the part plunges the tool to about 1 mm from the centreline.

## F-02: Running without homing (B; related to the crash)

`NO_FORCE_HOMING = 1` (`ini:81`) and no `POSITION_FILE`. If the machine is not homed, machine zero is wherever it was at power-on, and G54 (saved in `linuxcnc.var`) refers to a different place than last time. Programs with `G53 G0 X0` / `G28` then move to arbitrary positions.

**Fix:** set `NO_FORCE_HOMING = 0` once homing is validated (T-06).

## F-11: No step-rate margin at 1/256 µstep (B)

- SCALE 44557 × 11 mm/s = 490 kHz (488 kHz with 44346.5 after patch 0004). The Remora DMA stepgen maximum with 1 µs + 1 µs is 500 kHz. Above that it clamps silently, and LinuxCNC raises a following error.
- 1/256 gives 0.022 µm per step, which is far below the mechanical accuracy and backlash of the machine.
- The 1 µs pulses through the EC500 output stage, the cable and the G214 opto (HCPL2531-class) leave little noise margin.

**Recommendation:** go to 1/16 µstep: SCALE X = 2784.81, Z = −2758.62. 11 mm/s then needs only 30.6 kHz, so Step Length/Space can be 3–5 µs for robustness. Rapids could rise to about 20 mm/s if the motors allow it (Stepper.xlsx: 4500 full steps/s ≈ 25 mm/s). Change the DIP switches per the drive manual table, update SCALE, re-run T-05. If you keep 1/256, limit the axis velocity to 9 mm/s (80 % of the step-rate limit).

## F-07: Spindle motor pole pairs (B, verify)

`POLE_PAIR_NUM = 8` (`pmsm_motor_parameters.h:31`), but the motor document says "Number of Poles: 8", which would be 4 pole pairs. If the firmware value is wrong, the drive's measured speed is half the real speed. The speed loop then runs the motor twice as fast as commanded, while the drive-reported rpm (used for at-speed) still looks correct.

Check in T-08.3 by comparing the drive rpm with the encoder rpm. Hall sensors also give an independent count: one Hall period = one electrical revolution.

**Update 2026-12-11:** the owner has a newer firmware source (outside this project) with `POLE_PAIR_NUM = 4`, which matches the motor's 8 poles. The project copy in `7.3.6-BLDCFirmware` is outdated. Actions:
1. Copy the latest source and `.stwb6` into the project. **Done**: `7.3.6-BLDCFirmware/BldcDrive`, POLE_PAIR_NUM 4.
2. Confirm the flashed build is the 4-pole-pair one (T-08.0 read-back, T-08.3 rpm check).
3. F-06 re-checked against `BldcDrive`: still no comm-loss timeout.

## F-13: Stepper current setting (B, likely)

The SM3016 is a 6-lead motor rated 3.0 A / 1.0 Ω **per half winding**. The owner believes it is wired **full coil** (series). At the G214's 3.0 A setting, each phase then dissipates 3.0² × 2.0 Ω = 18 W, against 9 W rated, so the motor runs about twice its rated power.

**Fix:**
1. Confirm with the phase resistance at the drive (T-00.4: ≈ 2 Ω full coil, ≈ 1 Ω half coil).
2. If full coil, set the G214 to the DIP setting nearest to and **not above 2.1 A**. This still gives about 1.4× the low-speed torque of the half-coil connection.
3. Alternatively, rewire half coil and keep 3.0 A. Inductance drops from about 6.4 mH to 1.6 mH, which gives better torque at speed.
4. Check the motor temperature after 30 minutes (T-05.6).

**Done 2026-12-11:** both drives changed to DIP 5-off 6-on 7-off 8-off 9-on 10-on (2.1 A). Phase resistance measured at about **3 Ω**, which confirms full coil (half coil would be ≈ 1 Ω). That is higher than the datasheet 2.0 Ω, probably cable and meter leads plus a warm winding; re-measure at the motor connector with the meter leads nulled. Copper loss at 2.1 A peak with sine microstepping ≈ I² × R = 2.1² × 3 ≈ 13 W, under the ≈ 18 W the datasheet implies (2 phases × 3 A² × 1 Ω). Remaining: temperature and torque check (T-05.6).

## F-10: `stMcpDrive` busy loop and serial handling (B)

The port is opened `O_NDELAY` with `VMIN = VTIME = 0` (`aspepLinuxComDriver.c:25,62`), and `while (!stop)` (`stMcpDrive.c:237`) never sleeps. That pins one non-isolated core at 100 %, the same cores AXIS and the touchscreen use. When the spindle is off it also re-sends `SetSpeed(0)` + `Stop` on every loop (`:288`).

**Log flood (measured 2026-12-13):** the loop also prints its link state (IDLE/CONFIGURING/CONNECTING/CONNECTED) and "Set speed command to N" on every pass. During a 9 s M3 S200 the ramp printed each rpm value about 5 000 times, and holding 200 rpm added 57 000 lines. `/tmp/linuxcnc.print.*` reached **26 MB in 2 minutes** (996 000 lines). It is on the SD card (`/tmp` is not tmpfs) and is copied to `~/linuxcnc_print.txt` at exit, so a long job means gigabytes of writes. The flood also hides real messages, such as the "spindle 0 amplifier fault" line.

**Link resets:** the same log shows the ASPEP link going IDLE → CONFIGURING → CONNECTING → CONNECTED **50 times in about 6 minutes** (2026-12-13 02:40–02:46), so roughly every 7 s, with no fault reported. A likely cause: `AspepDriver.Update` parses each `read()` as one complete packet (`AspepAnalyseBuffer` rejects partial buffers), and the busy loop reads whatever bytes have arrived, so a reply split across two reads becomes an error. Patch 0010 timestamps these transitions, so the rate can be measured before and after the 1 ms loop.

**Patch 0010** (applied `5c713fa`, 2026-12-13): a 1 ms loop, monotonic timing, prints only on change, and a safe exit path. stMcpDrive CPU **0.5 %** (was 100 %). The print log was 2.4 kB after 2 min idle (was 26 MB). See `patches/README.md`.

**Link resets after patch 0010:** timestamped, the first five while idle were **every 19.6–19.8 s** (02:49:26, :45.9, 02:50:05.7, :25.1, :44.7), each reconnecting in about 0.55 s. Later the gaps were irregular: 36.6 s, 54 s, then 0.6–10 s apart during the spindle test (15 resets in 4 min in total). Before, with the busy loop, there was about one every 7 s, and that loop sent about 3 transactions per pass (GetMotorValue + SetSpeed(0) + Stop) instead of 1. A ratio near 3 suggests the link drops after a **fixed number of transactions** (roughly 1 000), not after a time or at random. The host library has no such counter (`queue.c`, `aspepDriver.c` and `aspepManager.c` were reviewed), so the drive firmware (custom MCSDK build) is the prime suspect, for example a counter or buffer that wraps. Effect: about 0.5 s every 20 s with no commands and no fresh feedback. The spindle keeps its last speed, and a command arriving then waits for the reconnect. While the spindle ramps (one SetSpeed per ≥ 5 rpm change), resets came closer together: 02:52:23.6, 02:52:34.1, 02:52:38.9. That fits a load-related cause (transaction count or a reply split across reads) better than a clock. The cause is not proven. Next: log the error type (timeout or parse error) and the transaction count at each reset, in a debug build.

**Effect on spindle speed (ramp test 2026-12-13, `spindle-ramp.maxv` set live to 250 rpm/s):** S100 → S1500 → S100 → M5, logged at 20 Hz.
- **Accelerating** 100 → 1500 took 5.9 s; the encoder trailed the ramped command by 30–40 rpm; peak 276 W; bus 45–46 V.
- **Braking** 1500 → 100 was interrupted by **two link resets** (03:25:39.14 and 03:25:40.29). Each time the drive kept its last command: the spindle stayed at **1390 rpm for 1.1 s**, then at **1100 rpm for 0.9 s**, while the LinuxCNC command kept falling. After the reconnect the drive received a command 250–300 rpm lower in one step and braked hard: 1390 → 1100 in 0.3 s (≈ 1000 rpm/s), **−189 W regenerated, bus 46 → 50 V**. The drive's reading (`vfd`, power, voltage) was frozen during each gap.
- **No fault occurred.** But the firmware's over-voltage trip is **52 V** (`drive_parameters.h`, flashed build confirmed by T-08.0), so 50 V left only 2 V of margin. The threshold cannot be read over MCP (`UNKNOWN_REG`, see below).

Conclusion: the spindle "not following" in G96 is mainly these link gaps, not the drive's speed loop. A faster ramp makes each step after a gap larger, so the regenerated energy and bus rise grow too. F-10 should be fixed before `maxv` is raised permanently.

**Diagnostic build (patch 0013, 2026-12-13, idle, spindle off):** 5 link losses in 2.5 min (03:31:17–03:33:42).
- **All 5 were timeouts with no reply byte at all** (`n=0`). There was no parse error and no partial or stray bytes, so the "reply split across two reads" idea is ruled out.
- The lost request varied: SetSpeed (header `89 00`, 8-byte payload), GetMotorValue (`09 01`, 16 bytes) and a 2-byte command such as Stop (`29 00`, twice). In 4 of the 5 the host had sent both header and payload (`status=3`).
- Once, the **beacon sent right after the reset also got no reply** (`05 ff ff 0f`, `status=4`), so the link was down for 1.0 s instead of 0.5 s. That matches the two 1 s holds in the ramp test.
- Replies parsed OK between losses: 3226, 2424, 383, 743, so about **1 in 1 400 transactions**, at random counts. The link runs about 62 transactions/s (≈ 16 ms each, the FTDI latency timer), because when idle the loop re-sends SetSpeed(0) + Stop on every pass, and GetMotorValue is re-queued as soon as it completes.
- Voltage thresholds: the drive answered `0x05` = `MRSE_ERROR_UNKNOWN_REG` three times. This firmware does not expose `OVERVOLTAGETHRESHOLD`/`UNDERVOLTAGETHRESHOLD`.

Reading: the drive sometimes does not answer a complete request. A beacon that also goes unanswered suggests the drive's receiver loses bytes and stays out of step until extra bytes arrive. One candidate (not proven) is the ASPEP header/payload split: the host sends the 4-byte header, waits ≥ 1 ms, then sends the payload, and the drive must re-arm its UART reception in between. Cheap test: lengthen the pause (`INTRA_PACKET_PAUSE_NS`) and compare the loss rate. Mitigations that do not need the cause: a shorter reply timeout (replies normally come within ≈ 16 ms, but the timeout is 500 ms) and less idle traffic.

**With the spindle running (S500, 03:34:35–03:37:47, patch 0013):** 6 losses, about 1 in 2 100 transactions (the same rate as idle). But **5 of the 6 were followed by an unanswered beacon**, so the link was down for 1.0 s each time. All 6 lost requests were GetMotorValue, the only traffic at constant speed.

**Patch 0014 (header/payload pause 1 → 5 ms, reply timeout 500 → 100 ms), 2026-12-13:**

| | Patch 0013 | Patch 0014 |
|---|---|---|
| Idle, 3 min | 6 losses / ≈ 11 200 replies | **0 / 11 217** |
| S500, 3 min | 6 losses (5 of them 1 s long) / ≈ 12 600 | **0 / ≈ 11 250** (03:42:45–03:45:45) |
| Reply time | – | mean 6.5 ms, max 14.6 ms (only once; otherwise ≤ 8.1 ms), none over 30 ms |

**Cause (confirmed by this test):** with only 1 ms between the ASPEP header and the payload, the drive was sometimes not ready to receive the payload. It lost the first bytes and waited for them, so it did not answer the request, and often not the next beacon either.

**Remaining issue, a separate bug:** once in this test, at start-up (03:39:25.266), a 26-byte reply arrived **split across two reads** (20 + 6 bytes). `AspepAnalyseBuffer` needs a whole packet per `read()`, so it reported a payload-length error and the link reconnected (65 ms). The fix is to keep received bytes until the header's payload length is complete. Rare (1 in more than 22 000 so far).

Status: **link losses fixed by patch 0014.** Next: reassemble split replies (patch 0015), then repeat the ramp test and set `spindle-ramp.maxv` permanently.

**Patch 0015 installed (split replies reassembled). Repeat ramp test at 250 rpm/s, 2026-12-13 12:37:53–12:38:23** (S100 → S1500 → S100 → M5):
- **Up**, 100 → 1500 in 5.4 s: the encoder trailed the ramped command by 13–40 rpm. Peak 286 W.
- **Down**, 1500 → 100 in 5.4 s: smooth, the encoder 10–55 rpm above the command, no step and no freeze. Power stayed positive (friction alone slows the spindle faster than 250 rpm/s needs), so **no regeneration: bus 45–46 V**, against 50 V in the first test with link losses.
- At-speed at S1500 0.1 s after the ramp ended. No fault.
- Link: no losses, no split replies (≈ 15 700 replies since the drive came back), replies 6.5 ms mean, 8 ms max. The drive reading never froze (longest identical drive reading: 1 sample).

Side observation: with the 48 V switched off (03:48:34–12:34:22, overnight), the diagnostic build logged a beacon timeout every 100 ms, 39 MB in 9 h in `/tmp/linuxcnc.print.*`. On power return the link reconnected in 30 ms and the drive cleared its under-voltage flag. The final build must log only state changes.

**Release build (patch 0016, with `spindle-ramp.maxv 250`), checked 2026-12-13 12:40–12:42:** link up at the first attempt. M3 S500 for 30 s, then S1500: the ramp measured **249.6 rpm/s** (500 → 1500 in 4.0 s), at-speed 4.0 s after the S1500 command. Bus 45–46 V, peak 271 W, no fault, no link loss, drive reading never frozen. The whole session log is 1.8 kB (3 lines from `stMcpDrive`).

**Fix:**
- Add a 1–2 ms `nanosleep` per loop, or block in `select()` with a timeout.
- Send Stop only on a state change.
- Open the port through `/dev/serial/by-id/...` (or make it a command-line option) so another USB-serial device can't take over `ttyUSB0`.

**Seen 2026-12-12:** if the USB adapter is not plugged in when LinuxCNC starts, `stMcpDrive` exits. The whole start-up then aborts ("Removing HAL_LIB, RTAPI…") and a dead AXIS window is left on screen. Either keep the adapter plugged in or make `stMcpDrive` retry the open instead of exiting. The adapter's by-id path is `/dev/serial/by-id/usb-FTDI_US232R_FTHGC1AW-if00-port0`.

**Link fault 2026-12-11/12:** at first the drive never answered on the Pi. The same adapter on the PC got replies, and so did the Pi after the cable was re-plugged and the Pi rebooted: `05 C3 00 60`, 5/5. So the cause was a bad contact or a drive/adapter state, not the software. If it comes back, run `python3 aspep_probe.py /dev/ttyUSB0` (in `stMcp/`) with LinuxCNC stopped.

## F-08: Threading needs the spindle index (B)

- `spindle.0.index-enable` is not connected; it is commented out in `myLathe.hal` and `lathe-remora-ec500.hal`.
- G33 and G76 wait for the index to start each pass. Without it, the passes do not start at the same angle and the thread is destroyed.
- G95 and G96 work without the index.

**Fix:** after F-15, link the QDC index bit to the encoder's index input and `encoder.3.index-enable <=> spindle.0.index-enable`. Check the exact `PRUencoder` pin names with `halcmd show pin encoder.3`.

## F-14: At-speed detection (C, verify)

`near.0.scale 1.01` with `difference` at its default of 0 means motion waits until the drive rpm is within ±1 %. At low rpm (Hall-based speed, ±a few rpm), at-speed may never be reached and the program waits forever.

M4 sends a negative `speed-out`. Check that the drive reports a negative rpm too, or `near` never matches.

**Fix:** `setp near.0.difference 10` (rpm) and test M3 and M4 at S100, S500, S1500 (T-08.4).

**Measured 2026-12-12 (M3, no load):** the drive reports rpm in 3 rpm steps. At S100 it read 90–105 rpm, while the encoder averaged a steady 100.9 rpm, so the wobble is in the drive's speed estimate. At-speed was **never TRUE in 23 s at S100**. At S300 the drive read 291–303 and at-speed was TRUE about 70 % of the time. LinuxCNC waits for at-speed before the first feed move after a spindle start or speed change, and at every rapid→feed move in G96. So a program at low rpm would stop at its first cut. Patch 0002 sets `scale 1.02` + `difference 10`.

**After patch 0002:** at-speed came on at S100 in 4.7 s, S1000 in 7.7 s, S1500 in 12.5 s (the ramp time) and M4 S300 in 3.1 s, and stayed on. In M4 the drive reports a negative rpm (−300), so `near` matches without any sign handling. Closed.

## F-15: QDC index data bit collides with IN01 (C)

The QDC module writes its index flag to data bit 4 (`lathe-ec500-rt1052-DMA.txt:486`). The IN01 digital-input module also writes bit 4 (`:106`), so the two overwrite each other. Use a free bit, or remove the IN01 digital pin module.

## F-16: `G28 U0` / `G28 W0` (C)

Older programs (`ProfileRoughing.ngc`, `TurningFace.ngc`) use the Fanuc incremental U/W form. In LinuxCNC, U and W are separate axes that don't exist on this machine, so these blocks are errors. Use the post's G53 retract option, already used in the ChessPawn files.

## F-17: G214 FAULT not monitored (C)

A drive fault (short, over-temperature) goes unnoticed. LinuxCNC keeps sending steps, and its feedback still matches the commanded position. Wire FAULT (CN2-7) to a free EC500 input and connect it to `joint.N.amp-fault-in`.

**Occurrence 2026-12-13:** after the EC500 UART work, the X G214 had no power (LED off). Home All sent 189 mm of X search steps; the slide did not move, so the switch was never reached. LinuxCNC saw nothing wrong. The owner restored the power. An unpowered drive would not raise FAULT either, so the robust check is one of these: a drive-power-good signal to an input, or a homing search limit (a search longer than the travel should abort).

## F-12: INI clean-up (C)

| Line | Now | Proposed | Why |
|---|---|---|---|
| `ini:14` | `MAX_FEED_OVERRIDE = 10` | `1.5` | 10 = 1000 % |
| `ini:123` | `[AXIS_Z] MAX_ACCELERATION = 400.0` | `40.0` | Above the joint limit |
| `ini:109,142` | `HOME_FINAL_VEL = -5` | `5` (or remove) | Must be ≥ 0 |
| `hal:1-2` | "3 joints (A, Y, Z)" comments | update | Misleading |
| cmdline.txt | `max.processor.cstate=1` | remove | Typo, x86-only option anyway |
| `ini:97/114`, `ini:130/147` | `HOME = 0.0` twice in each `[JOINT_n]` | keep one | ✅ done 2026-12-12 (`7bf2e68`, patch 0003); the warning is gone |

## F-18: Configuration management (C)

The exported repo has uncommitted edits, including the Remora JSON step length change from 5 to 1. The EC500's flashed JSON can't be read back, so after any re-upload, commit the exact file uploaded with a message such as "flashed to EC500 on <date>". Also keep a copy of `axis_manualtoolchange.hal` and the Remora component versions with the config.

## F-21: Raspberry Pi under-voltage (A)

On 2026-12-11 the kernel logged seven under-voltage episodes between 18:23 and 18:48, then one lasting from **18:48 to 20:15**. `vcgencmd get_throttled` = `0x50000` (under-voltage and throttling have occurred since boot), and `pmic_read_adc EXT5V_V` = 4.84 V.

Under-voltage makes the Pi 5 throttle the CPU and can brown out USB devices (the FTDI spindle link, touchscreen). Real-time latency can then spike and the Remora link can drop out, giving random E-stops or a lost spindle connection.

**Fix:**
- Use the official 27 W (5.1 V / 5 A) USB-C supply, or a 5.1–5.2 V DIN-rail supply with short, thick wires.
- Don't power the Pi from a 5 V rail shared with motor electronics.
- Afterwards, `vcgencmd get_throttled` should stay `0x0` for a full machining session (T-01.7).

## F-22: CPU frequency governor (C)

All four cores run the `ondemand` governor. Frequency changes add jitter. Latency is already excellent at idle (±6.8 µs), so this is minor. Setting `performance` (e.g. `cpufrequtils` with `GOVERNOR=performance`) removes one variable when chasing problems.

## F-23: Serial adapter type (B, verify)

`/dev/serial/by-id` shows `usb-FTDI_US232R_FTHGC1AW`. FTDI's **US232R** is normally the USB-to-**RS-232** cable (DB9, ±5–12 V levels). The 3.3 V TTL cable is called **TTL-232R**. The EVLDRIVE101 UART (PB6/PB7) is 3.3 V logic and has no RS-232 transceiver. It works today, so there is presumably a level converter (e.g. MAX3232) in between, or the cable is a TTL variant with that USB name.

**Check:** confirm what sits between the DB9/cable and the drive. Measure the idle level on the adapter's TX line: about −5…−9 V means RS-232, about +3.3 V means TTL. Document the converter in diagram page 4.

## F-19: `stMcpDrive` minor code issues (C)

- `motorValue.status` is read before it is ever initialised (`stMcpDrive.c:231`). It is harmless only because `spindle-on` is false at start-up.
- `speed_error` divides by the command (`:274`), giving NaN when S0 is commanded with the spindle on.
- The parameters `max-motor--rpm` (double dash), `min-motor-rpm`, `loop-time` and `tolerance` have no effect.
- The speed command is not clamped to the 3000 rpm motor limit; the firmware clamps it.
- `open()`'s return value is not checked before `tcgetattr`.

## F-24: Unfiltered spindle speed feedback (B)

`PRUencoder.c:220` computes velocity as (position change in one servo period) / 1 ms. With 80 counts/rev, one count in one period reads as 12.5 rev/s (750 rpm). The value is not filtered. In T-07.1 (chuck turned by hand) it read 0 in 605 samples and −12.5 rev/s in one.

`myLathe.hal:5` sends it straight to `spindle.0.speed-in`. LinuxCNC uses `speed-in` for feed per revolution (G95) and spindle-synchronised moves. At 300 rpm (0.4 count/ms) the input jumps between 0, 750 and 1500 rpm every millisecond, so the planner's target feed jumps with it. The accel limits smooth it, but the feed is not what was programmed.

The pyVCP "Speed" display is fine: it goes through `lowpass.0` (gain 0.01, about 100 ms) and `abs.0`. That `abs` also hides the sign.

**Fix (HAL only, `myLathe.hal`):** feed `speed-in` from the filtered signal instead of the raw one:
```
# net spindle-velocity encoder.3.velocity => spindle.0.speed-in     (old)
net spindle-velocity encoder.3.velocity                              # still feeds lowpass.0
net spindle-fb-filtered-rps => spindle.0.speed-in
```
Here `spindle-fb-filtered-rps` is `lowpass.0.out`, already defined in `custom_postgui.hal`. Because postgui loads after AXIS, put the `speed-in` line in `custom_postgui.hal`, or move the lowpass `setp`/`net` lines into `myLathe.hal`. Check the sign first (T-07.2).

Also seen: `PRUencoder.capture-position` runs after `motion-controller` in the servo thread, so motion sees the encoder one period (1 ms) late. That is minor at lathe speeds.

## F-25: Servo overrun when the Remora link starts (C, observe)

On 2026-12-12 the servo thread (1 ms) ran for 4.56 ms once, at the moment of F2 / machine on (12:31:59). LinuxCNC printed "Unexpected realtime delay on task 0 with period 1000000". Before that the thread took about 2 µs, because `remora.read` was not exchanging with the EC500 yet. After it the thread takes about 355 µs, and its max stayed at about 0.55 ms through spindle runs at up to 1000 rpm. The earlier 4.9 ms peak was probably the same event. It happened again at the next machine-on (4.69 ms at 12:39:13, spindle still off), so it comes **at every machine-on**, and only then. Nothing moves at machine-on, so it does no harm by itself. But if it ever shows up while running, the EC500 link is stalling.

**Check:** after each machine-on, `halcmd show thread` should show `servo-thread` max ≈ 4.5 ms once, then nothing new. Reset the counter with `halcmd setp servo-thread.tmax 0` before a long run and read it afterwards (T-10).

## F-26: Axis scale and backlash (B)

Measured with calipers against a fixed stop on 2026-12-12 (T-05.3/5.4):

| Axis | Commanded | Measured | Error | Lost motion |
|---|---|---|---|---|
| X | 25.000 | 25.04 / 25.08 | +0.24 % (close to the caliper resolution) | 0.06 mm (indicator) |
| Z | 50.000 | 49.78 (49.73–49.83) | **−0.44 %** | **0.16 mm** |

`Stepper.xlsx` uses leads of 2.528 mm (X) and 2.32 mm (Z). Neither is a standard metric pitch. Imperial screws would give exactly the same steps/mm on both axes: 10 TPI (2.540) × 44/20 and 11 TPI (2.3091) × 40/20 both give **44346.5 steps/mm**. For Z that predicts a travel of 49.765 mm, against 49.78 measured. For X it predicts 25.12, against 25.06 measured, which is less clear.

Effect: 0.44 % is 0.44 mm over a 100 mm Z move and 1.3 mm over the full 300 mm. That makes lengths and shoulders wrong, but it is not enough on its own to explain a crash after touch-off.

**Fix:**
1. ✅ Confirmed 2026-12-12: 10 crests = **23.09 mm (Z, 11 TPI)** and **25.40 mm (X, 10 TPI)**. Method: measure the length of 10 thread crests on each screw with calipers. 11 TPI gives 23.09 mm and 2.32 mm gives 23.20 mm (Z). 10 TPI gives 25.40 mm and 2.528 mm gives 25.28 mm (X).
2. Set `SCALE` from the confirmed pitch: Z `-44346.5` for 11 TPI, or the measured `-44333`; X `44346.5` if 10 TPI. Keep the sign. Then repeat T-05.3 over the longest travel the calipers allow.
3. Backlash Z 0.16 mm (calipers), **0.20 mm by indicator on 2026-12-12**, repeatable. X had end-float (F-28), so check Z for the same first: first check the screw's thrust bearing end-float and the nut mounting. If it can't be adjusted out, use `BACKLASH = 0.16` in `[JOINT_1]` (STEPGEN_MAXACCEL 440 leaves enough headroom over MAX_ACCELERATION 40).

## F-27: Memory and restart side effects (C, observe)

- **2026-12-12 12:37:** the kernel OOM killer killed `wish8.6` (1.6 GB resident). The Pi 5 has 2 GB RAM and 512 MB swap, with about 310 MB of swap in use afterwards. `wish8.6` is the "LinuxCNC terminated with an error" dialog (`/usr/lib/tcltk/linuxcnc/show_errors.tcl`). The launcher opens it after any error exit, and that includes a shutdown by SIGTERM, which is how the remote restarts were done at the time. Why the dialog grew to 1.6 GB is unknown.
- **16:42:** after a quick remote restart, `stMcpDrive` registered with HAL ("ready") and then disappeared with no message. Its HAL component stayed registered, so the drive pins read 0. The likely cause is a race with the previous session's clean-up. It did not happen again when the restart waited for the old `/usr/bin/linuxcnc` launcher to exit.
- `stMcpDrive` only handles SIGINT (F-10). A SIGTERM kills it without `hal_exit`, so its component is left behind.

**Procedure:** quit with File → Quit, or remotely with `axis-remote --quit`, never with a kill. Wait until `pgrep -f /usr/bin/linuxcnc` is empty before starting again. If an error dialog appears, read it and close it. Check `free -m` now and then.

## F-28: X axis loses position (A)

T-05.5 (2026-12-12): 10 cycles of G53 rapids X −20 ↔ −80 and Z −20 ↔ −150 at 11 mm/s, with every final approach from the same side at F300. Calipers against fixed stops gave **X off by 0.25 mm** and Z by 0.04 mm (noise). LinuxCNC was exact: DRO −20.000, f-error < 0.024 mm, no Remora drop-out. So the slide physically did not follow the steps.

It fits the first indicator run on X (T-05.3 run 1), which was off by 0.27–0.40 mm between cycles at only F100. It also fits the owner's crash: the tool is not where it was touched off.

Candidates, in order:
1. **Mechanical slip:** a grub screw on the motor or screw pulley (20 T / 44 T), belt tooth jump from low tension, or a loose coupling or thrust bearing. The slow F100 drift points this way.
2. **Lost steps on the X channel:** the XP−/XD− wiring question (F-03) and the step rate near the Remora maximum (488 kHz at 11 mm/s, F-11). Z uses the same rate and did not drift, which makes this less likely but does not rule out an X-channel wiring problem.
3. **Torque:** the motor runs at 9.5 rev/s at 11 mm/s. The X slide is lighter than the Z carriage, so this is unlikely.

**Update (slow run):** 5 mm/s × 6 cycles gave X 0.235 mm, Z 0.00. About the same as 11 mm/s × 10 cycles, so it does not depend on speed and probably not on the number of cycles. That favours candidate 1 (play that shifts once, such as screw end-float, the thrust bearing, the nut mounting or a pulley) over lost steps. The next test measures after every cycle.

**Result (2026-12-12): mechanical end-float on the X lead screw.** The owner found axial play in the X screw and removed it with a shim. The per-cycle test (T-05.5.4, X only, rapids) then read M0 43.845, M1 43.83, M2 43.86, M3 43.845, M4 43.865 after 8 cycles: max 0.02 mm from the reference, no jump and no trend, which is within caliper repeatability. The software and the X step channel were never at fault.

Still to do:
- ~~Re-run T-05.5.1~~ done: X 0.01 mm, Z 0.01 mm after 10 rapid cycles ✅.
- Re-measure X lost motion (T-05.4), because the shim changes it.
- Watch the shim over the next hours of running; end-float can come back if the shim settles or the retaining nut loosens.
- Re-touch the work offsets, then repeat the touch-off check that crashed (open point 9).

**Earlier plan (kept for the record):** paint marks across each pulley hub and shaft and across the belt, then repeat T-05.5 at 5 mm/s (`tests/T05-5-slow.ngc`). If X still drifts and a mark has moved, it is mechanical. If X drifts with the marks intact, swap the X and Z step/dir cables at the EC500 (or the drives) to see whether the fault follows the channel.

## F-29: EC500 config upload fails for files over 7680 bytes (C)

Found while uploading patch 0006 (2026-12-13), with the EC500 UART on the US232R (115200 8N1, through the 3.3 V converter).

- `tftpserver.cpp` erases **2 sectors (8 KB)** of the upload area before writing, but the upload is 512 bytes of metadata + the JSON. The as-is JSON is 8939 bytes and the patched one 8782, so the end lands in a third sector that is not erased. NOR flash programming without an erase gives new AND old. The firmware CRC (`a0eb9894`) matched exactly "first 7680 bytes new, the rest new AND old", and it printed "JSON Config file CRC incorrect".
- A second upload in the same boot is checked against stale cached flash contents. The metadata still showed the earlier length, so every retry fails until the EC500 is power-cycled.
- A failed upload stops the Remora threads ("Receiving new configuration. Stopping threads..") and does not restart them. Power-cycle the EC500 afterwards. The stored config is not touched.

**Procedure:** keep the readable JSON in git. Upload a minified copy (`json.dumps(d, separators=(',',':'))`, 6471 bytes for the current file), as the **first upload after a power cycle**:
```bash
cd ~/linuxcncLathe/Remora
python3 -c "import json;d=json.load(open('lathe-ec500-rt1052-DMA.txt'));open('lathe-ec500-rt1052-DMA.min.json','w').write(json.dumps(d,separators=(',',':')))"
~/tftpvenv/bin/python upload_config.py lathe-ec500-rt1052-DMA.min.json
```
On success the UART shows "Configuration file moved" and the board resets by itself. Only one program may read `/dev/ttyUSB0` while capturing, otherwise the log is split between readers. The verified boot log is in `tests/ec500-boot-2026-12-13.log`.

## F-30: Joint soft limit equal to HOME (C)

`control.c` (LinuxCNC 2.9.3): in `EMCMOT_MOTION_DISABLED` it sets `joint->pos_cmd = joint->pos_fb`, then checks `pos_cmd > max_pos_limit` for every homed joint. HOME and MAX_LIMIT are both 0.0, so a feedback a few µm above zero becomes a soft-limit fault as soon as the machine is switched off. The only recovery is to unhome and home again. Seen on 2026-12-13 with Z at home (pos-fb 0.00045; backlash compensation is now active, patch 0005).

**Fix (patch 0007):** `[JOINT_0]` and `[JOINT_1]` `MAX_LIMIT = 0.5`. `[AXIS_X]`/`[AXIS_Z]` `MAX_LIMIT` stay 0, so G-code and world-mode jogs still stop at 0. The switches trip further out (HOME_OFFSET 1.0 / 1.5 mm).

**Follow-up (patch 0008):** with 0007, X still parked exactly on the **axis** limit 0. At machine-off, pos-fb rounding (+0.00012) became pos-cmd, so every machine-on printed "Note: Motion enabled after reaching a coordinate soft limit with active external offsets". `HOME = -0.05` on both joints parks the axes inside all limits.

