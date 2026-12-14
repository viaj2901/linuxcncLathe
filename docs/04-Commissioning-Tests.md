# 04: Commissioning tests

Run these tests in order. Each one assumes the previous tests passed. Record the results in the tables (value measured, ✅/❌, date). Hypotheses from [03-Review-Findings.md](03-Review-Findings.md) are referenced as F-xx.

**Tools:** multimeter; oscilloscope (≥ 20 MHz, 2 ch); dial indicator 0.01 mm on a magnetic base; 150 mm caliper; IR thermometer; tachometer (optional); laptop on the Pi Wi-Fi (`ssh john@192.168.3.54`).

**Safety:** until F-04 is fixed, keep a hand on the mains switch for every test where something moves. Spindle tests start without a chuck key or workpiece and with the guard closed.

Useful commands on the Pi (in a second terminal while LinuxCNC runs):
```bash
halcmd show pin remora          # all Remora pins
halcmd getp remora.input.13     # one pin
halcmd show pin spindle-vfd     # spindle drive telemetry
halmeter / halscope / halshow   # GUIs
```

---

## T-00: Visual and power-off checks

| # | Check | Expected | Result |
|---|---|---|---|
| 0.1 | Photograph every connector (EC500, both G214s, EVLDRIVE, PSUs); add the photos to `7.0-Documentation/photos` | – | |
| 0.2 | Write down the SM3016 lead colours and the half/full-coil connection (F-13) | Half-coil if 3.0 A is kept | |
| 0.3 | Note what is connected to G214 CN2-1 and CN2-4, and to EC500 XP-/XD-/YP-/YD- (F-03) | Known | |
| 0.4 | Resistance of each motor phase at the G214 connector | ≈ 1.0 Ω half-coil / ≈ 2.0 Ω full-coil | ≈ 3 Ω → full coil ✅ 2026-12-11 (re-measure at the motor with leads nulled) |
| 0.5 | No continuity between 48 V and 24 V, or between either rail and PE (unless intentionally bonded) | open | |
| 0.6 | Read the values fitted on the shunt regulator (R1, R2, reference, load resistor) (F-09) | – | |

## T-01: Power supplies

Drives disconnected from the motors, or at least the machine off in LinuxCNC.

| # | Check | Expected | Result |
|---|---|---|---|
| 1.1 | 48 V bus at the PSU, no load | 48.0 V ± 0.5 V | 47.89 V ✅ 2026-12-11 |
| 1.2 | 48 V ripple (scope, AC coupling) | < 1 V p-p | |
| 1.3 | Shunt regulator idle: shunt LEDs off, load resistor temperature after 10 min | LEDs off, ambient (not conducting). Important: bus 47.89 V is only 0.4 V under the schematic trip | LEDs off, resistors cold ✅ 2026-12-11 |
| 1.4 | Shunt trip voltage. Lab PSU (0–55 V) on the board VCC alone, raise slowly; note where the LED / MOSFET turns on and off, for both channels | Schematic value 48.3 V; after F-09 fix ≈ 50.2 V; must be > PSU max and < 52 V | |
| 1.5 | 24 V rail | 24 V ± 1 V | |
| 1.6 | EC500 supply voltage at its terminal | per spec | |
| 1.7 | Pi: `vcgencmd get_throttled` | `throttled=0x0` | ❌ 0x50000/0x50005 with 30 W charger (4.79 V). After change to 130 W laptop USB-C: `0x0`, 4.87–4.93 V under load ⚠ monitor |
| 1.8 | Power board **+5 V rail** at G214 CN2-4 vs CN2-1/GND (F-20) | 5.0 V ± 0.25 V (2.5 V = divider error) | 5.046 V ✅ 2026-12-11 |
| 1.9 | Power board +24 V rail at the EC500 terminal | 24.2 V ± 0.5 V | |

## T-02: Network, real-time and Remora firmware

| # | Check | Command / action | Expected | Result |
|---|---|---|---|---|
| 2.1 | Pi IP | `ip -4 addr show eth0` | 10.10.10.11/24 | ✅ 2026-12-11 |
| 2.2 | EC500 reachable | `ping -c 100 10.10.10.10` | 0 % loss, < 1 ms | ✅ 20/20, avg 0.20 ms, max 0.57 ms |
| 2.3 | RT latency (10 min, with the GUI and a browser running for load) | `latency-histogram --nobase --sbinsize 1000` | servo max < 100 µs | 60 s idle via SSH: ±6.8 µs ✅. Loaded 10-min run still to do |
| 2.4 | Re-upload the known JSON (F-18), power-cycle the EC500, capture the boot log over UART | `python3 upload_config.py lathe-ec500-rt1052-DMA.txt` | "Deserialization succeeded", 6 DMA stepgens, QDC, NVMPG | |
| 2.5 | Commit the uploaded JSON in git on the Pi | `git commit` | clean `git status` | baseline `60dc1e6` ✅ (re-commit after re-upload) |
| 2.6 | LinuxCNC starts, machine on | F2 | `remora.status` = TRUE | |
| 2.7 | Comms loss → E-stop: pull the Ethernet cable with the machine on | – | LinuxCNC drops to E-stop within ≈ 1 s | |

## T-03: Digital inputs and outputs

| # | Check | Expected | Result |
|---|---|---|---|
| 3.1 | X switch not triggered: EC500 IN10 LED / `remora.input.13` / pyVCP | LED ON / FALSE / red | ✅ 2026-12-11 |
| 3.2 | X switch triggered with a steel object | LED OFF / TRUE / green | ✅ |
| 3.3 | Same for Z (IN11, `remora.input.14`) | same | ✅ |
| 3.4 | Fail-safe: unplug the X sensor's black wire | `input.13` = TRUE (reads as triggered) | |
| 3.5 | Repeatability of the sensor trip point. Move the carriage slowly by hand or MPG toward the switch, note the DRO at the trip, 5 times | spread < 0.02 mm | |
| 3.6 | OT05 fan: `halcmd setp spindle-vfd.fan-activation-threshold 0` with the drive connected | fan runs | |
| 3.7 | MPG: select X, ×1, one click | X moves 0.001 mm (DRO) | |

## T-04: E-stop (after F-04 is implemented)

| # | Check | Expected | Result |
|---|---|---|---|
| 4.1 | Press the E-stop with the machine on | LinuxCNC E-stop, 48 V contactor drops, `remora.input.30` changes | |
| 4.2 | Release, F1 then F2 | Machine re-enables only through the GUI | |
| 4.3 | Press the E-stop with the spindle at 500 rpm | Spindle coasts / stops, bus voltage stays < 52 V | |

## T-05: Stepper axes

### T-05.1 Step/dir electrical (F-03, F-11)

Scope ground on EC500 GND. Jog X slowly, then at 11 mm/s.

| # | Probe | Expected | Result |
|---|---|---|---|
| 5.1.1 | EC500 XP+ vs GND, idle and pulsing | 0 / 5 V clean square | |
| 5.1.2 | EC500 XP- vs GND **before** it is connected to anything: is it a driver output (mirror of XP+) or 0 V constant? | – decide wiring | |
| 5.1.3 | G214 CN2-2 (STEP) vs CN2-4 at 11 mm/s (≈ 490 kHz) | full-swing pulses, high ≥ 0.8 µs, low ≥ 0.8 µs | |
| 5.1.4 | CN2-3 (DIR) at a direction change, relative to the next STEP rising edge | ≥ 0.5 µs before | |
| 5.1.5 | Same for Z on the YP/YD lines | same | |

### T-05.2 Direction

| # | Action | Expected | Result |
|---|---|---|---|
| 5.2.1 | Jog X+ | tool moves away from the spindle centreline ✅ (reported) | |
| 5.2.2 | Jog Z+ | carriage moves away from the chuck ✅ (reported) | |

### T-05.3 Scale (steps/mm)

Dial indicator on the cross-slide (X) or the carriage (Z). Approach the start point from the same direction each time, to remove backlash.

```gcode
G21 G90 G18 G8     (radius mode for this test)
G1 F100 X-10.000   (start point, approached from +)
(zero the indicator)
G1 X-35.000        (25 mm move. Z: start Z-10, then Z-60 = 50 mm; the 200 mm Z run uses calipers)
```

| Axis | Commanded | Measured | Error | New SCALE = old × commanded / measured | Result |
|---|---|---|---|---|---|
| X | 25.000 (G53 X−10 → X−35, calipers vs a fixed stop, 2026-12-12) | 25.08 / 25.04 (mean 25.06) | +0.06 mm (+0.24 %), calipers ±0.02–0.03 | 44557 × 25/25.06 ≈ 44450 (not applied) | ⚠ marginal (pass < 0.02 mm); confirm with a test cut before changing SCALE. Rules out a 10 TPI screw (would be 25.12) and both indicator runs (set-up errors) |
| Z | 50.000 (G53 Z−10 → Z−60, calipers, 2026-12-12) | M1 39.90/39.82, M2 89.65/89.63 → 49.78 (49.73–49.83) | −0.22 mm (**−0.44 %**) | 44138 × 50/49.78 ≈ **44333** | ❌ fail. An 11 TPI screw (2.3091 mm) would give 44346.5 and a 49.765 mm travel, which matches. Count the threads to confirm |
| Z | 50.000 after patch 0004 (SCALE −44346.5) | 50.00 | 0.00 | – | ✅ 2026-12-12 |
| X | 25.000 after patch 0004 (SCALE 44346.5) | 25.03 | +0.03 (caliper resolution) | – | ✅ at caliper accuracy; confirm by a test-cut diameter |
| Z | 200.000 (calipers or ruler) | | | | |

**2026-12-12, X, 10 mm moves (G8, G53, F100, indicator reads 0.01 mm), zero at X−10 approached from +:**

| Move | Commanded | Reading | Expected with fixed scale + backlash |
|---|---|---|---|
| X−10 → X−20 (same direction as the approach) | 10.000 | A = 10.07 | 10.07 (scale +0.7 %) |
| → X−10 (reversal) | 0 | B = 0.40 | backlash b |
| → X−20 (reversal) | 10.000 | A2 = 9.80 | ≈ 10.07 |
| → X−10 (reversal) | 0 | B2 = 0.00 | ≈ b = 0.40 |

❌ **Not repeatable**: cycle 2 differs from cycle 1 by 0.27 mm and 0.40 mm. LinuxCNC commanded and fed back exactly −10.000 (f-error 2e-5 mm; open loop, so this proves nothing about the slide). Suspects: pulley slipping on a shaft, belt tension, a loose screw-nut or bearing mount, a sticking gib, or the indicator set-up. **Do not calibrate SCALE until the motion repeats.** This is a strong lead for the crash (F-01/F-02/F-20).

**Run 2 (same sequence, same day):** A = 9.75, B = −0.06, A2 = 9.75, B2 = −0.06. ✅ Repeatable. Lost motion between the two approach directions is 0.06 mm, with an unusual sign: the slide ends 0.06 mm past the target in +X instead of short of it. That points to indicator or base flex rather than screw backlash. ❓ **Scale is unresolved:** the same-direction 10 mm move read 10.07 in run 1 and 9.75 in run 2, which is −2.5 %. A plunger 13° off the X axis would give −2.5 % (cosine error always reads low). Run 1 can't be a cosine error, because it reads high. Note that 10.07 would match a 10 TPI screw (2.540 mm) against the 2.528 mm in the INI (+0.5 %).

Pass: error < 0.02 mm over 25 mm on X and < 0.05 mm over 200 mm on Z. Remember the lead-screw values in Stepper.xlsx (2.528 / 2.32) are non-standard: decide whether they are nominal or calibrated.

### T-05.4 Backlash

Indicator on the axis. Move +1 mm, then −1 mm, and zero the indicator. Move −1 mm, then +1 mm back to the same command, and read the indicator.

| Axis | Backlash (mm) | Result |
|---|---|---|
| X | 0.06 by indicator (run 2; sign suggests indicator flex, not screw backlash) | ✅ |
| Z | **0.16** (calipers: M3 − M1 = 40.02 − 39.86; carriage stops short after reversing) | ❌ > 0.02: adjust the nut/thrust bearing, or `BACKLASH = 0.16` in `[JOINT_1]` |
| X (after shim) | 2026-12-12, indicator, 5 mm reversal at F300 (G53 −30 → −25, zero; −20 → −25: B; −30 → −25: A): **B = −0.01**, A = 0.04 | ✅ lost motion ≈ 0.01. A ≠ 0 means about 0.04 mm of set-up repeatability (indicator base or slide flex, as in T-05.3) |
| Z (re-measured) | 2026-12-12, same method: **B = −0.20** (twice), A = 0.00 | ❌ **0.20 mm, repeatable**, and the carriage returns exactly, so it is play, not slip. Suspect screw end-float as found on X (F-28), otherwise nut backlash |
| Z with `BACKLASH = 0.20` (patch 0005) | 2026-12-12, same method: **B = 0.02**, A = 0.02 | ✅ within ±0.02. `joint.1.backlash-corr` reads ±0.1 (LinuxCNC applies half each side) |

If it is > 0.02 mm, add `BACKLASH = <value>` to `[JOINT_n]` (with care: stepgen accel headroom is needed) or adjust the gibs/nut.

### T-05.5 Lost steps: return-to-zero test (key test for the crash investigation)

Indicator at a reference point, approached from the + side. Run at full rapid, with a direction change every move.

```gcode
G21 G90 G18 G8
G0 X-20 Z-20              (indicator zero here; approach from +)
o100 repeat [30]
  G0 X-80
  G0 X-20
  G0 Z-150
  G0 Z-20
o100 endrepeat
M2
```

| # | Condition | Indicator after the run (X / Z) | Pass if | Result |
|---|---|---|---|---|
| 5.5.1 | 11 mm/s rapids, no load | 2026-12-12, 10 cycles (`tests/T05-5-return-to-zero.ngc`), calipers vs fixed stops: X 43.53 → **43.78 (0.25 mm)**, Z 50.03 → 49.99 (0.04, caliper noise) | ≤ 0.01 mm (≤ 0.03 with calipers) | ❌ **X loses position**. DRO back at −20.000 both times, max f-error 0.024 mm, Remora link stable, servo max 0.68 ms, Pi 0x0, so the loss is physical (F-28) |
| 5.5.2 | Same with G1 F300 (5 mm/s) | 2026-12-12, 6 cycles (`tests/T05-5-slow.ngc`): X 43.695 → **43.93 (0.235 mm)**, Z 50.02 → 50.02 | ≤ 0.01 mm | ❌ X: the same shift at half speed and fewer cycles, so not speed related. Looks like a one-off jump (play) rather than an accumulation. Software clean again |
| 5.5.1b | Re-run of 5.5.1 after the X end-float shim | 2026-12-12, 10 cycles (`tests/T05-5-return-to-zero.ngc`): X 43.86 → 43.85 (0.01 mm), Z 50.05 → 50.04 (0.01 mm) | ≤ 0.03 mm with calipers | ✅ Both axes return. DRO −20.000, max f-error X 0.027 / Z 0.030 mm, Remora stable, no new servo overrun, Pi 0x0. F-28 closed |
| 5.5.3 | Same after 30 min warm-up | | ≤ 0.01 mm | |
| 5.5.4 | X only, rapids, measured after every cycle, **after shimming the X screw end-float** | 2026-12-12 (`tests/T05-5-per-cycle.ngc`): M0 43.845, M1 43.83, M2 43.86, M3 43.845, M4 (after 5 more cycles) 43.865. Max deviation from M0: 0.02 mm, spread 0.035 mm, no trend | ≤ 0.03 mm with calipers | ✅ No jump and no accumulation over 8 cycles, so the 0.24 mm shift of 5.5.1/5.5.2 was the screw end-float (F-28). To confirm: re-run 5.5.1 |
| 5.5.5 | Home switch as reference (`tests/T05-5-home-ref.ngc`, G53 only, X 0…−10 radius, Z 0…−20, 30 rapid cycles): Home All before and after, compare `joint.N.motor-offset` | 2026-12-13 22:5x: X 0.03895 → **0.24749 (0.209 mm)**; Z 0.13757 → 0.12174 (−0.016) | ≤ 0.03 mm (homing repeats within ≈ 0.02–0.03 today) | ❌ **X loses position again** (F-28 reopened), no load, no noise, guard quiet; Z OK |
| 5.5.6 | As 5.5.5 but X only at G1 F300 (5 mm/s, 222 kHz; `tests/T05-5-home-ref-slow.ngc`), 30 cycles. (Between 5.5.5 and 5.5.6 the owner turned the X pulley by hand with the drives off: +0.86 mm, explained) | 2026-12-13: X 1.10625 → **1.42303 (0.317 mm)**; Z 0.1218 → 0.1200 | ≤ 0.03 mm | ❌ X loses **more** at low speed (0.0106 mm/cycle vs 0.007 at rapids), always the same direction (motor offset grows). So not step rate (F-11) and not a high-speed stall |
| 5.5.7 | As 5.5.6, no homing after: dial indicator on the bed against the cross-slide (zeroed at X −0.05), pen marks motor pulley ↔ motor body and screw pulley ↔ frame | 2026-12-13: indicator **−0.3 mm** back at X −0.05; **no movement of either pulley mark** | 0 | ❌ Real loss, independent of the home switch. (The owner later corrected the mark reading: see 5.5.8) |
| 5.5.8 | Two more slow runs with marks: motor pulley ↔ motor support, screw pulley ↔ support, screw shaft ↔ screw pulley, motor shaft ↔ motor pulley; indicator axially on the screw end | 2026-12-13: motor pulley **≈ 85–90°** and screw pulley ≈ 50° from the support per run (≈ 99° / 42° expected for 0.3 mm with the 20:44 belt); motor shaft ↔ pulley aligned; screw shaft ↔ pulley aligned; screw axial 0 | – | ❌ **The motor rotor itself ends ≈ 85–90° (≈ 47–50 full steps) short per 30 cycles**: belt, pulleys, screw, thrust bearing and nut are fine. Cause is on the motor/drive side: missed step pulses or the motor slipping under load (torque/current, drag, resonance) |
| 5.5.9 | Compare X and Z: G214 DIP switches and trimpots, drag by hand (machine off), motor temperature | 2026-12-13: DIP 1–10 identical; **T1 (ADJUST, low-speed resonance tuning) at different positions**; Z is *harder* to turn by hand than X; **X motor very hot ("burning")**, Z slightly warm | – | Drag ruled out. Suspects: X motor overheating (torque falls with temperature), T1 mis-tuned on X, X wiring/winding differs from Z (phase resistance, T-00.4), T2 standby current |
| 5.5.10 | 48 V off: G214 trimpots and motor phase resistance at CN1 (7–8 = A, 5–6 = B) | 2026-12-13: **X T1 near 4 o'clock (CW end), Z T1 mid (12 o'clock)**. **T2 (standby current) ≈ 8 o'clock = ≈ 0 % on both drives**. Resistance X A 2.62 / B 2.74 Ω (measured hot), Z A 2.44 / B 2.45 Ω | – | Both motors are wired **full coil** (≈ 2 Ω + leads; X higher because hot, ≈ +20 °C), so 2.1 A is right for both (F-13 closed). Differences: X T1 at the end of its range. **0 % standby: 1 s after the last step pulse an axis has no holding current**, so a stationary axis is held only by screw friction (X during a Z turning pass) |
| 5.5.11 | After **X T1 → 12 o'clock** (as Z) and **T2 → ≈ 12:30 (≈ 50 %) on both**, X motor cooled: slow test as 5.5.6 | 2026-12-13: X 1.39577 → **1.74152 (0.346 mm)**; Z 0.1361 → 0.1472 | ≤ 0.03 mm | ❌ No change: T1, standby current and motor temperature are not the cause. (The 48 V switch-off tripped the EC500 guard as designed: 4th message in the log.) Next: swap the X and Z drives |
| 5.5.12 | **X G214 replaced by the spare** (same connections, DIP as before, T1 12 o'clock, T2 ≈ 12:30), slow test as 5.5.6 | 2026-12-13: the reference homing was not read; reconstructed: after the 48 V restart the counters started at 0 with X at its old home, so the first homing ≈ 0.05; after the test 0.0563 (≈ 0.01 mm) | ≤ 0.03 mm | ✅ (reconstructed reference) |
| 5.5.13 | Confirmation run on the spare drive, reference read before | 2026-12-13: X 0.05634 → **0.05095 (−0.005 mm)**; Z 0.1544 → 0.1595; X motor only warm afterwards (was very hot on the old drive) | ≤ 0.03 mm | ✅ **The old X G214 was faulty**: it lost ≈ 0.3 mm per 30 slow cycles (motor rotor short, always the same direction) and overheated the motor. Label it and do not reuse it |

Any systematic offset here means lost or extra steps (electrical, F-03/F-11) or mechanical slip (pulley set screws). Also check that the DRO still reads −20.000 at the end. If the DRO is right but the indicator isn't, the error is physical, not software.

### T-05.6 Speed, acceleration and temperature

| # | Check | Expected | Result |
|---|---|---|---|
| 5.6.1 | Raise MAX_VELOCITY in steps (8, 10, 11 mm/s) and run 5.5 at each | no stall, no audible slip | |
| 5.6.2 | Set the final value to 70–80 % of the first stall speed | – | |
| 5.6.3 | Motor case temperature after 30 min of cycling | < 80 °C | |
| 5.6.4 | G214 heat sink temperature | < 70 °C | |

## T-06: Homing and limits

Apply F-05 (pos-lim) before this test.

| # | Check | Expected | Result |
|---|---|---|---|
| 6.1 | Home all | Both axes search +, latch, back off to HOME 0 | ✅ 2026-12-11 (twice) |
| 6.2 | Home repeatability: indicator at a fixed spot, home 10 times and read after each | spread ≤ 0.02 mm | |
| 6.3 | Hard limit: after homing, jog at low speed in joint mode to the switch (soft limits disabled for the test) | "joint 0 on positive limit"; motion stops; jog − allowed, jog + refused | ✅ X trips at +1.03, Z at +1.49 ("joint N on limit switch error", max-limit flag), machine off; jog-off with Override limits OK |
| 6.4 | Soft limits: MDI `G53 G0 X1` | rejected (outside 0) | |
| 6.5 | Set `NO_FORCE_HOMING = 0` (F-02) and verify a program cannot start unhomed | error message | |

## T-07: Spindle encoder

| # | Check | Expected | Result |
|---|---|---|---|
| 7.1 | Turn the spindle by hand exactly 1 rev (mark on the chuck) | `encoder.3.raw_count` changes by 80; `spindle.0.revs` by 1.000 | ✅ 2026-12-12: exactly −80 / −1.000 for 1 turn forward (by hand), back to −1/0 on the return turn. **Sign negative** for the forward direction → check in 7.2. Velocity unfiltered (F-24). Index pin never TRUE (not wired, F-08) |
| 7.2 | Direction: M3 at S100 | `spindle.0.revs` increasing (positive) | ❌ 2026-12-12: M3 = counter-clockwise from the tailstock (correct), but revs/velocity **negative**. ✅ after patch 0002: speed-in +1.67 rev/s at S100, +16.7 rev/s at S1000 |
| 7.3 | If 7.2 is negative | set `encoder.3.position-scale -80` and repeat | ✅ done (patch 0002) |
| 7.4 | Scope EC500 IN02 opto output side (if accessible) at S1500 | clean square, 500 Hz | |
| 7.5 | Compare the encoder rpm (pyVCP "Speed") with an optical tachometer at S300 / S1000 / S1500 | ± 1 % | |
| 7.6 | Index (after F-08/F-15): `halcmd setp spindle.0.index-enable 1`, rotate by hand | resets to FALSE once per rev | ✅ 2026-12-13 by hand after patch 0006 (`/tmp/idxlog.sh`: arm, wait for clear, latched = raw + 80·position). Forward (M3 direction): latched raw −28, −108, −268, −348, so the same angle every turn (steps of 80). One pass cleared index-enable without a new latch (n=3, position stayed 1.0125). Reverse: −424, −344, −264, i.e. +4 counts (the other edge of the 1/20-rev Z pulse, as expected for a rising-edge interrupt). Powered M3 S100, 40 s: **67 index events, all latched at the same angle** (raw ≡ 52 mod 80, the same as by hand), none missed or cleared without a latch. ✅ |

## T-08: Spindle drive

| # | Check | Expected | Result |
|---|---|---|---|
| 8.0 | Optional: read back the STM32 flash with J-Link (`savebin flash.bin 0x08000000 0x20000`) and compare with `arm-none-eabi-objcopy -O binary Lathe.elf` | identical, so the flashed build = `BldcDrive` | ✅ 2026-12-13. (1) Rebuilt `BldcDrive/Lathe` from source (STM32CubeCLT 1.16.0, GCC 12.3.rel1.20240612, the same version recorded in the ELF): image byte-identical to `Debug/Lathe.elf` of 2025-01-31. (2) J-Link V8.10 (Windows, J-Link detached from WSL), connect without reset or halt, `savebin` 0x08000000, 0x8E00 bytes (the ELF image size): **byte-identical**, SHA-256 `75e7a4d8…3ced64` for all three. Reset vector 0x080009B5 = ELF entry. Option bytes `FLASH_OPTR` 0xFFFFFEAA: RDP level 0 (no read protection). LinuxCNC was not running |
| 8.1 | Start LinuxCNC, look in the terminal / `~/linuxcnc_print.txt` | "Port open", link state → CONNECTED | ❌ 2026-12-11: no byte received. ✅ 2026-12-12 after re-plugging + Pi reboot: probe 5/5 replies `05 C3 00 60`, `stMcpDrive` connected |
| 8.2 | pyVCP shows Voltage ≈ 48, Temp ≈ ambient, no fault LED | – | ✅ 46 V (meter 47.89 V, drive reads ≈ 4 % low, 1 V steps), 23 °C, error 0, status 0 (IDLE) |
| 8.3 | **Pole-pair check (F-07)**: M3 S300 | drive `spindle-RPM` ≈ 300 **and** encoder ≈ 300. If the encoder shows ≈ 600, POLE_PAIR_NUM must be 4 | ✅ 2026-12-12: drive 300, encoder 302 (402.7 counts/s), motor 600. S100: encoder 100.9 rpm. No-load power 12 W @ S100, 38 W @ S300 |
| 8.4 | At-speed: S100, S500, S1500 (M3) | at-speed LED green within ramp time (≈ rpm / 120 s) | ❌ S100: never (drive rpm 90–105, ±1 % band). S300: TRUE ≈ 70 %, flickers. ✅ after patch 0002: S100 at-speed in 4.7 s and stays on; S1000 in 7.7 s (ramp 7.5 s), encoder 1002 rpm, drive 999–1002. S1500 at-speed in 12.5 s, drive 1500–1503, encoder 1505, motor 3000 rpm |
| 8.5 | M4 S300 | reverse rotation, at-speed reached (F-14) | ✅ 2026-12-12: clockwise from the tailstock; drive −300, speed-in −5.05 rev/s, at-speed in 3.1 s, stable; 34 W |
| 8.6 | **Regen / shunt**: scope the 48 V bus, S1500 → S100 (MDI), then G96 facing pass in air | bus < 51 V, no OV fault | |
| 8.7 | M5 from 1500 rpm | coasts to stop, no fault | partial: stopped in ≈ 0.5 s from S300 and ≈ 1.2 s from S1000, ≈ 2.6 s from S1500, bus 44–47 V (10 Hz samples, 1 V steps; the bus does not rise, so it looks like a coast or a soft stop, but this is not a regen measurement), no fault ✅ |
| 8.8 | Fault reset: force a fault (e.g. briefly block the shaft at S100 → start-up/speed fault) | fault LED; F2 off/on clears it | ✅ 2026-12-13, done safely with the **spindle drive 48 V switched off**, spindle stopped (after patch 0009): the bus decayed 45 → 7 V in 1.7 s. At 7–13 V, in the same 0.2 s sample: error 65536, `fault` + `fault-under-voltage` TRUE, under-voltage LED and fault LED lit, `spindle.0.amp-fault-in` TRUE, message "spindle 0 amplifier fault", **machine switched off**. 48 V back on: the drive cleared the fault by itself as soon as the bus returned (machine still off), then F2 re-enabled normally; M3 S200 for 9 s OK. Note: the drive flags under-voltage only below about 13 V, so a sagging 48 V supply is not reported until very low |
| 8.9 | **Comm-loss (F-06)**: S200, unplug the USB adapter | *Desired:* spindle stops < 0.5 s. *Current FW:* expected to keep running; record it | see 8.9a/8.9b (watchdog, patch 0017) |
| 8.9a | Watchdog, hung `stMcpDrive`: M3 S300, `kill -STOP` for 2 s, then `kill -CONT` | message + machine off within 0.5 s; spindle stops after resume | ✅ 2026-12-13: STOP 13:36:10.93 → link-alive FALSE, amp fault and message "Spindle drive link lost (no reply for 0.5 s) - machine switched off" at 11.43 (**0.50 s**), machine off at 11.49. Spindle stayed at 300 rpm during the pause (firmware keeps its last command). CONT 12.93 → heartbeat back at once, `stMcpDrive` sent Stop (spindle-on off): encoder 276 → 0 rpm in 0.7 s (13.68) |
| 8.9b | Watchdog, lost link: M3 S300, unplug the serial cable **at the drive side** for ≈ 3 s (not the USB plug on the Pi: `stMcpDrive` does not reopen a vanished `/dev/ttyUSB0`) | message + machine off within 0.5 s; spindle stops when the cable is back | ✅ 2026-12-13: cable out ≈ 13:37:48.87 (last reply). `stMcpDrive` timeout at 48.97 (`link down`; 2 bytes of a cut reply). Watchdog: amp fault and message at 49.35 (**≈ 0.5 s** after the last reply), machine off at 49.41. The cable stayed out **14.9 s**: the spindle kept **300 rpm** all that time (firmware has no timeout). Cable back: `link up after 14853 ms` at 13:38:03.82, Stop sent, encoder 298 → 0 rpm in 0.8 s |
| 8.9c | Firmware timeout (patch 0018), hung `stMcpDrive`: M3 S300, `kill -STOP` 2 s | spindle stops by itself ≈ 0.5 s after the last request, link still down | ✅ 2026-12-13: STOP 14:13:44.82 → watchdog machine off at 45.33–45.40; encoder already falling at 45.40 (283 rpm), **0 rpm at 46.35** while `stMcpDrive` was still paused (CONT at 46.82). Stop started ≈ 0.55 s after the pause; 300 → 0 rpm in ≈ 1 s |
| 8.9d | Firmware timeout, lost link: M3 S300, serial cable out at the drive side ≈ 3 s | spindle stops ≈ 0.5 s after unplug, cable still out | ✅ 2026-12-13: last reply ≈ 14:15:23.35 (`link down` 23.45). Machine off and spindle already slowing at 23.99 (252 rpm), **0 rpm at ≈ 24.8** (≈ 1.5 s after unplug) with the cable still out. Cable out 13.5 s (`link up after 13541 ms` at 14:15:36.99), nothing restarted. Side note: after M3 S300 the speed reached 282 rpm in 1.1 s, then crept to 300 rpm over ≈ 5 s (speed loop at low rpm; see the low-rpm test) |
| 8.10 | CPU load: `top` while the spindle runs | `stMcpDrive` < 5 % (currently ≈ 100 %, F-10) | ❌ 96 % (link down), 100 % (link up, spindle off). ✅ after patch 0010 (2026-12-13): 0.5 % idle |
| 8.11 | Drive temperature after 15 min at S1000 in air; fan comes on above 30 °C | stable, < 70 °C | ✅ (shortened to 3 min by the owner) 2026-12-12 S1000: 25 → 33 °C within ≈ 40 s, then flat at 33 °C. Fan (OT05) on at 31 °C, off at 29 °C after M5. Power 137 → 113 W as it warmed. Pi throttled 0x0. S1500 no-load ≈ 220 W |

## T-09: Spindle-synchronised motion

| # | Check | Expected | Result |
|---|---|---|---|
| 9.1 | `G95 F0.1`, S500, `G1 Z-10` in air: time the move | 10 / (0.1 × 500/60) = 12 s | ✅ 2026-12-12 (`G1 Z-5` from Z5, 10 mm): filtered speed-in 8.334 rev/s (500.1 rpm, 493–506), drive 498 rpm, at-speed TRUE throughout. Z vel-cmd 0.841 mm/s = 0.1 × 8.334 × **1.01** (feed override was at 101 %), so 11.9 s. Z tracks the encoder; f-error < 0.001 mm. `G94` restored afterwards |
| 9.2 | G96 S100 D1500 with an X sweep from 50 to 5 mm (diameter, G7) | rpm rises as X decreases, capped at 1500 | ✅ 2026-12-12 at Z5 in air: command 636.6 rpm at X50 (= 31 831 / 50), then follows 31 831 / X during `G1 X5 F100` (e.g. 672 at X47.4), capped at **1500 from X ≈ 21**. Encoder 25.06 rev/s = 1504 rpm at the cap. The spindle ramp (about 120 rpm/s) lags the command by up to 75–100 rpm near the end of the sweep, so at-speed drops briefly. That is harmless during a move, but expect a slightly low surface speed on fast facing passes toward the centre. `G0 X50` brought it back to 636.6 in about 7 s. Peak power 344 W (acceleration), 45–46 V, no drive error. Ends in G97/G94/G7 |
| 9.3 | G33 test thread in a scrap part, 2 passes at S200, pitch 1.0 (after F-08) | second pass follows the first groove | ✅ **in air** 2026-12-13 after patch 0006 (`tests/T09-3-g33-air.ngc`, 3 × `G33 Z-20 K1` at S200, logger `/tmp/thrlog.sh`): each pass armed the index and started 0.1–0.2 s later. Z 3.33 mm/s = 1 mm × 200/60. Phase check Z + revs (constant when locked): −144.3097 / −144.3064 / −144.3019 mm, so the passes agree within **0.008 mm** (3° of spindle angle), sd within a pass < 0.01. **Cut** 2026-12-13 (`tests/T09-3-g33-cut.ngc`, scrap Ø25, pitch 1.0, 3 passes 0.10/0.20/0.20 radial, S200): the owner reports **a good thread**. Logged phase per pass −144.1922 / −144.1889 / −144.1814 (within 0.011 mm), Z 3.25–3.29 mm/s under cut. ✅ |

## T-10: Work offset and touch-off procedure (crash investigation, later)

To be detailed when the crash topic is resumed. The planned checks:
- Startup mode is G7 (F-01): the DRO shows diameter.
- Touch-off X by diameter, then G0 X(D+2) Z2: verify with calipers that the tool clears by 1 mm radially.
- 2026-12-12: the Touch Off dialog said "mm radius" because G8 was still active from an MDI test (F-01 residual risk). The dialog label must read "mm diameter". If not, run `G7` first.
- Run the program's first moves in single-block with the feed override low.

**Result 2026-12-12 (G7, after F-26/F-28 fixes, BACKLASH on Z):** stock D = 25.17 mm (calipers). Touch off X = D + 0.2 (0.1 mm paper on each side), Z = 0.1. Check sequence `G0 X35.17 Z5`, `G0 X27.17` (1 mm radial gap), `G1 Z-10 F100`, `G1 X25.37 F50`: **paper dragged**. Repeated after `G53 G0 X-5` / `G53 G0 Z-5`: **paper dragged again**. Read over SSH at the end: G7, G54 X −64.7325 / Z −149.5866 (radius, machine), no G92, tool offset 0, DRO X 35.170 / Z 5.000 as commanded. ✅ Touch-off and return are consistent to paper-feel accuracy (about 0.05 mm).
- Compare the DRO with the indicator after the program (T-05.5 method).


## T-11: NVMPG pendant and handwheel

Configuration (`lathe-remora-nv-mpg.hal`, `nvmpg.c` from Remora v3.1.3):
- **Buttons:** reach HAL as `remora.NVMPGinput.0–9`.
- **Axis select:** cycles X, Y, Z, A, B, C. Only X and Z are wired to `axis.*.jog-enable`.
- **Multiplier:** cycles ×1, ×10, ×100, ×1000 of `mpg-x1-inc` 0.001, so 0.001, 0.01, 0.1 or **1 mm** per click. It starts at 0 (wheel inactive) until pressed once.
- **Handwheel:** WHA/WHB on EC500 inputs 20/21, counted by a software `encoder.0` (x4-mode 0, 1 count per click), jog in **position mode** (`jog-vel-mode 0`).
- **X jog:** machine units, i.e. radius, so one click at ×1 shows 0.002 on the diameter DRO.

| # | Check | Expected | Result |
|---|---|---|---|
| 11.1 | Display | X/Z as on the AXIS DRO, link OK | ✅ 2026-12-13 |
| 11.2 | Button map (logger `/tmp/mpglog.sh`) | – | ✅ input 0 = axis up (selection −1), 1 = axis down (+1), 3 = multiplier (cycle confirmed 0.01 → 0.1 → 1 → 0.001), 2 = Spindle, 4 = Home, 5 = GotoZ, 6 = Zero, 7 = 1/2. **2, 4–7 are not connected in HAL** (they do nothing) |
| 11.3 | Wheel counts, Y selected (no motion) | ±1 per click, no loss | ✅ 5 clicks CW +5, 5 CCW −5, one full turn CW **+100** and CCW −100, back to the same count. 100 clicks/rev, CW = positive |
| 11.4 | Jog X and Z at ×1 / ×10, homed, manual mode | 1 click = 0.001 / 0.01 mm (X radius) | ✅ 2026-12-13 at G53 X−15 (radius) / Z−50: X ×1 9 clicks = +0.009 then −0.009; X ×10 9 clicks = +0.09 then back; Z ×10 9 clicks = +0.09 then back. Each axis returned exactly to −15.000 / −50.000. Only the selected axis moved. Note: `G53 G0 X-30` typed in G7 is a diameter, so machine X −15 |
| 11.5 | After patch 0011 (velocity mode): quick quarter turn at ×10 | The axis stops when the wheel stops | ✅ 2026-12-13, confirmed by the owner |
| 11.6 | Pendant Home (patch 0011) | Home All | ✅ 2026-12-13: Home pressed 03:17:55.9, homing started at once, Z homed 03:17:59.6, X homed 03:18:01.5 |
| 11.7 | Pendant Spindle (patches 0011 + 0012): press, hold 2 s, release; press again | Starts M3 S100 (counter-clockwise from the tailstock) and keeps running; the second press stops | ✅ 2026-12-13: start pulse 03:18:02.87, spindle on S100 after 0.12 s and kept running after release; stop pulse 03:18:10.45, spindle off after 0.04 s |

---

## T-12: Spindle at low rpm under load

Goal: measure how much the spindle slows under a cutting load at low rpm, how fast it recovers, and whether the drive faults or stalls. Also explains the slow creep seen at S300 (282 → 300 rpm over ≈ 5 s, T-08.9d).

Stock: scrap 6061 aluminium, D ≈ 25.5 mm at the chuck, ≈ 22.8 mm at the end, 48.2 mm out of the chuck, chatter marks from an earlier too-deep pass. Stay at least 15 mm from the jaws (Z ≥ −33). Logger on the Pi: `/tmp/lowrpm.txt` (≈ 17 Hz: command, encoder, drive rpm, power, bus, temperature, at-speed, fault, X/Z).

| # | Test | Expected | Result |
|---|---|---|---|
| 12.1 | No load, M3: S100, S200, S300, S600, 10 s each, then M5 | reaches each speed within ±2 % and stays there | ✅ with a note, 2026-12-13 14:24:33. **Changes while running** follow the 250 rpm/s ramp: 100 → 200 within 2 % in 0.7 s, 200 → 300 in 0.6 s, 300 → 600 in 1.4 s. **Start from standstill** is two-stage: 0 → 83 rpm in 1 s, then a slow creep 83 → 98 rpm at 3 s, 100 rpm at 5 s (same as S300: 282 → 300 over ≈ 5 s). Likely the drive's speed-loop integral building up slowly after the start-up hand-over. At-speed (±10 rpm) came on during the creep. Steady state, encoder at ≈ 8 Hz: S100 mean 101.3 (95–109), S300 302.0 (296–307), S600 602.5 (589–621). No-load power 9.1 W at 100, 18.3 W at 200, 28.8 W at 300, 70.2 W at 600 rpm. Bus 45–46 V. M5 from 600: 0 rpm in ≈ 1.1 s |
| 12.2 | Touch off Z on the end face, clean-up pass(es) to a true cylinder, measure D with calipers, touch off X (T-10 method) | true cylinder, known D | ⚠️ 2026-12-13: touch-off Z 0.1 on the face, X 25.59 (D 25.39 + paper) at Z−36.7; check moves OK. `T12-2-cleanup.ngc` (5 passes 24.6 → 21.5, S800, 0.08 mm/rev, Z0 → −33) ran without fault. **Spindle held speed**: mean 797–799 rpm per pass, dips to 755–762 (−5 %), sd ≈ 9 rpm; power 76–90 W in air, 95–136 W mean cutting (peaks 194 W); bus 45–46 V; drive 33 → 39 °C. **Part:** D 21.90 / 21.94 / 21.75 at 5 / 15 / 25 mm from the end for 21.5 commanded (**0.25–0.44 mm oversize**), heavy vibration, poor finish with thread-like marks. See F-31 |
| 12.3 | S300, G95 F0.08, passes Z0 → −25 at radial depth 0.25, 0.5, 0.75 mm | speed drop and recovery recorded; no fault, no stall | ✅ 2026-12-13 `T12-3-lowrpm-load.ngc`, no fault, no stall, bus 45–46 V, drive ≤ 37 °C. Air S300: 302 rpm, 28 W. **A** spring pass 21.5: 301.2 rpm mean, 33 W. **B** 0.25 mm: 301.2 mean (sd 3.7), 43 W (+15 W). **C** 0.3 mm: 301.2 mean (sd 4.1), 45 W (+17 W, ≈ 0.5 Nm at the spindle). **Entry dip** ≈ −5 % (283–286 rpm), back to 297+ after ≈ 3 s: slow recovery, the same slow integral as the start-up creep (12.1). The mean speed is exact; the load is small because the tool post flex limits the depth (F-31). One encoder sample read −301 rpm at 15:09:18 (single spike) |
| 12.4 | Same at S150 (and S600 for comparison), radial depth 0.25 mm | as 12.3 | ✅ **D** S150 0.25 mm: 151.4 rpm mean (sd 3.6), 23 W (+10 W over 13 W in air); entry dip −8 % (140), recovered after ≈ 5 s. **E** S600 0.25 mm: 600.4 mean (sd 6.3), 96 W (+31 W); entry dip −2 % (587), recovered after ≈ 2 s. Part after E (19.4 commanded): **19.95** (+0.55, F-31) |
| 12.5 | Finish, round 1 (`T12-5-finish-speed.ngc`): new DCMT insert, tool on centre, 20 mm overhang. Prep 19.2 at S800, finish 19.0 (0.1 mm radial), F0.08, bands S300 / 600 / 900 / 1200 / 1500 | best speed | ✅ 2026-12-13: **S1500 best** (owner): only a very small wave, **D 19.09** (+0.09, was +0.55 at S600 with 0.25 mm depth). S300–1200: waves, spacing now under ≈ 0.3 mm (was ≈ 0.9 mm in T-12.4), so the spacing changes with the conditions: tool chatter, not something tied to spindle rotation. Speed held in every band (sd 4–7 rpm); power 38 / 79 / 125 / 177 / 225 W. Bus peak **49 V** at M5 from 1500 (trip 52 V) |
| 12.6 | Finish, round 2 (`T12-6-finish-feed.ngc`): S1500, prep 18.8, finish 18.6, bands F0.05 / 0.08 / 0.12 / 0.16 / 0.20 | best feed | ✅ 2026-12-14 ≈ 01:01, after the X drive replacement (F-28) and a fresh touch-off (Z on the face, X Ø19.05 + 0.2 paper at Z−25; G54 X −64.528 / Z −147.058). First attempt on 2026-12-13 did not cut (0.97 mm X loss, F-28). **F0.05 best** (band 1), still very small waves. D per band 18.83 / 18.82 / 18.81 / 18.80 / 18.79 for 18.6: **+0.21 mm, uniform**, so the feed does not change the size; the offset is touch-off error plus deflection. Speed 1497–1500 rpm mean in every band, power ≈ 225 W = no-load level at S1500 (finish cut is tiny); prep entry peak 543 W; bus max 49 V at M5 |
| 12.7 | Finish, round 3 (`T12-7-spring-pass.ngc`): X offset corrected by the T-12.6 result (Touch Off X 30.21 at DRO 30.000 → G54 X −64.633), prep 18.4, finish 18.2 F0.05 over Z0…−25, spring pass at 18.2 over Z0…−12.5 | size on target; spring pass better? | ⚠️ 2026-12-14 01:07: prep at 18.4 normal (≈ 255 W, 1494–1500 rpm) up to Z−25.3, then **heavy vibration**: power 560 W, speed down to 1266 rpm from Z−25.3 to −26 and on the retract. Cause: **program design**. The prep passes of T-12.5/12.6/12.7 all ran to Z−26, past the end of the turned length (Z−25), into the unmachined shoulder (≈ Ø20–22), so each smaller diameter made a deeper corner cut (T-12.6 prep also peaked at 543 W). Owner paused and retracted; no damage. Rerun as `T12-7b-spring-pass.ngc` (all passes end at Z−24, prep skipped) |
| 12.7b | Rerun (`T12-7b-spring-pass.ngc`): finish 18.2 F0.05 Z0…−24, spring pass 18.2 Z0…−12 | size on target; spring pass better? | ⚠️ 2026-12-14 01:11: **D 18.21 for 18.2: the offset correction works** (±0.01). Finish pass 1499 rpm mean (min 1479), 236 W (≈ +11 W over air); spring pass 1501 rpm, 204 W (no cut). **Large waves remain**: they come from the chattering T-12.7 prep pass and are deeper than the 0.1 mm finish, so the spring-pass comparison is not conclusive. Next: prep in 0.1 mm radial steps at F0.05 (no 0.2 mm cuts), then finish + spring pass, then round 4 with lubricant. Logs `~/T12-logs/` on the Pi |

## T-13: EC500 link guard (F-33, patch 0019)

Goal: a lost EC500 link or a step-counter jump must never leave the joints "homed" in a shifted frame. No tool near the part, spindle off. Watch the AXIS message and the homed icons.

| # | Test | Expected | Result |
|---|---|---|---|
| 13.1 | Offline `halrun` test of the guard logic (`patches/0019-test/`, LinuxCNC stopped) | every line as expected | ✅ 2026-12-13, 16/16 |
| 13.2 | Start LinuxCNC with 0019, machine on, not homed: MDI `M5` (harmless if accepted) | LinuxCNC starts, no guard message; MDI refused (not homed) | ✅ 2026-12-13 "Can't issue MDI command when not homed", no guard message. Note: one "Unexpected realtime delay on task 0" this session (reported once only, time unknown): check with the EC500 restart investigation |
| 13.3 | Home All, then normal E-stop (F1), reset, machine on; then machine off/on (F2) | joints stay homed, no message | ✅ 2026-12-13 |
| 13.4 | Homed, rapids at 11 mm/s: `G53 G0 X-20` (10 mm radius), back, `G53 G0 Z-20`, back | no trip (spike filter steps stay < 2 mm) | ✅ 2026-12-13: 3642 spike-filter events (X 1172, Z 2469), largest 1477 counts = 0.033 mm (1/60 of the threshold), no trip |
| 13.5 | Homed, machine on: pull the EC500 Ethernet cable for ≈ 3 s, plug it back | E-stop, message, X and Z un-homed. After reset + machine on + Home All, positions as before | ✅ 2026-12-13 22:41:12: `remora.status` fell with enable on → latch, E-stop; X un-homed after 0.1 s, Z after 0.3 s, latch cleared. **The EC500 counters survived the link drop** (X −276, Z −8343 before and after, no jump), so the F-33 counter reset needs an EC500 restart, not just a link loss. Home All: X home counts −1225 (0.02 mm from before), Z within the 0.2 mm backlash. Log `~/crash-2026-12-13/T13-guard-log.txt` |
| 13.6 | Homed, **machine on**, idle: simulate a feedback jump (`unlinkp ec500-x-ddt.in`, `setp` 0 then 20, re-link `net j0pos-fb ec500-x-ddt.in`) | machine off, message, both un-homed | ✅ 2026-12-13 22:43:10: latch, machine off at once (motion disabled within 0.1 s), X un-homed after 0.2 s, Z after 0.4 s, message. Because `emc-enable-in` was low for only ≈ 0.4 s, task switched the machine off (aborts motion, spindle) without staying in E-stop: F2 + Home All needed. Re-linked afterwards |
| 13.7 | After 0019b (0.5 mm): rapids as 13.4 | no trip | ✅ 2026-12-13: 3771 spike-filter events, largest 1473 counts = 0.033 mm, no trip |
| 13.8 | After 0019b, homed, machine on: simulated X jumps of 0.3 mm then 1.0 mm (as 13.6) | 0.3 mm: no trip; 1.0 mm: machine off, message, both un-homed | ✅ 2026-12-13 |

## Results summary

| Test | Date | Pass/Fail | Notes |
|---|---|---|---|
| T-00 | | | |
| T-01 | | | |
| T-02 | | | |
| T-03 | | | |
| T-04 | | | |
| T-05 | | | |
| T-06 | | | |
| T-07 | | | |
| T-08 | | | |
| T-09 | | | |
| T-10 | | | |
| T-11 | ✅ | 2026-12-13 | Pendant display, buttons, wheel (100 clicks/rev), jog ×1/×10, velocity mode, Home, Spindle toggle (patches 0011, 0012) |
