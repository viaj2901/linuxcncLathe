# Config patches

Each patch is a plain `git diff` made against the config exported from the Pi (`~/linuxcncLathe`). Review it, then apply it on the Pi with git so it can be reverted in one command.

## 0001-safety-config-F01-F05-F12.patch

| Change | File | Finding |
|---|---|---|
| Home switches → `pos-lim-sw-in` (were `neg-lim-sw-in`) | `lathe-remora-ec500.hal` | F-05 |
| HAL header comments describe the real machine | `lathe-remora-ec500.hal` | F-12 |
| `RS274NGC_STARTUP_CODE = G7 G18 G21 G40 G90 G54` (diameter mode at start) | `lathe-remora-ec500.ini` | F-01 |
| `MAX_FEED_OVERRIDE = 1.5` (was 10 = 1000 %) | `lathe-remora-ec500.ini` | F-12 |
| `[AXIS_Z] MAX_ACCELERATION = 40.0` (was 400) | `lathe-remora-ec500.ini` | F-12 |
| `HOME_FINAL_VEL = 5` on both joints (was −5, which meant "use rapid") | `lathe-remora-ec500.ini` | F-12 |

Not changed on purpose: `NO_FORCE_HOMING` stays at 1 until homing passes T-06 (F-02).

### Apply on the Pi

```bash
cd ~/linuxcncLathe
git status                                    # look at what is uncommitted
git add -A && git commit -m "As-is baseline 2026-12-11"   # baseline first
# copy the patch to the Pi (USB stick, or scp from the PC), then:
git apply --check 0001-safety-config-F01-F05-F12.patch     # must print nothing
git apply 0001-safety-config-F01-F05-F12.patch
git diff                                      # review
git commit -am "Safety config: pos limits, G7 startup, INI fixes (F-01 F-05 F-12)"
```

Afterwards delete the copied patch file from the repo folder (`rm 0001-*.patch`), or it shows up as untracked.

Rollback: `git revert HEAD` (or `git checkout HEAD~1 -- lathe-remora-ec500.ini lathe-remora-ec500.hal`).

### Results 2026-12-11 (applied as `9c3d3fe`, checked live over SSH)

| # | Result |
|---|---|
| 1 | ✅ starts without errors |
| 2 | ✅ `G7 G18 G21 G40 G49 G54 G90 G94 G97 …` |
| 3 | ✅ max 150 % |
| 4 | ✅ both homed, X −0.0002 / Z +0.0001, switches released at home |
| 5–6 | ✅ X: max hard limit (flag 2) at +1.03 mm, machine off; jog-off with Override limits OK |
| 7 | ✅ Z: max hard limit (flag 2) at +1.49 mm; jog-off OK |
| 8 | not done yet (with the crash investigation) |

### Check after applying (machine powered, hand on the mains switch)

| # | Check | Expected |
|---|---|---|
| 1 | Start LinuxCNC from a terminal (`linuxcnc ~/linuxcncLathe/lathe-remora-ec500.ini`) | No HAL errors in the terminal |
| 2 | MDI tab, active G-codes line | Contains **G7** |
| 3 | Feed override slider | Max 150 % |
| 4 | Machine on, Home All | Both axes home, end at X 0 / Z 0, **no** limit error after homing |
| 5 | Unhome (or restart). Joint mode, jog X+ at 1 mm/s toward the switch | Motion stops when the switch trips, "joint 0 on positive limit" message |
| 6 | Same, tick "Override limits", jog X− | Moves away from the switch; jogging X+ is refused while on the limit |
| 7 | Repeat 5–6 for Z | Same |
| 8 | Touch off X: measure the part diameter with calipers, Touch Off X, enter the **diameter** | DRO X shows the diameter  ✅ 2026-12-12 (T-10; the dialog must say "mm diameter", see F-01) |

## 0002-spindle-feedback-F14-F24-T07.patch

| Change | File | Finding / test |
|---|---|---|
| `encoder.3.position-scale -80` (was 80): M3 now counts up | `lathe-remora-ec500.hal` | T-07.2 / T-07.3 |
| `spindle.0.speed-in` fed from `lowpass.0.out` (≈ 100 ms) instead of the raw 1 ms velocity | `myLathe.hal` | F-24 |
| lowpass/abs/scale `setp` + `net` lines moved from `custom_postgui.hal` to `myLathe.hal`; only the pyVCP link stays in postgui | `myLathe.hal`, `custom_postgui.hal` | F-24 |
| `near.0.scale 1.02` + `near.0.difference 10` (was ±1 % only) | `st-mcp-drive.hal` | F-14 |

Applied on the Pi on 2026-12-12 as `c093a76`. The first version put the new `net` lines above `loadrt lowpass` in `myLathe.hal`, so LinuxCNC stopped with "Pin 'lowpass.0.in' does not exist". That was fixed and the commit amended. The patch file here is the corrected `git diff 9c3d3fe c093a76`. After the restart: `position-scale −80`, `lowpass.0.gain 0.01`, `near.0.scale 1.02`, `difference 10`, and `speed-in ← spindle-fb-filtered-rps` were all confirmed with `halcmd`.

### Apply on the Pi (LinuxCNC closed)

```bash
cd ~/linuxcncLathe
git apply --check 0002-spindle-feedback-F14-F24-T07.patch && git apply 0002-spindle-feedback-F14-F24-T07.patch
git commit -am "Spindle feedback: encoder sign, filtered speed-in, at-speed band (F-14 F-24 T-07)"
rm 0002-*.patch
```

Rollback: `git revert HEAD`.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | Start LinuxCNC | No HAL errors; pyVCP Speed shows 0 |
| 2 | M3 S100 | `spindle.0.revs` and `speed-in` **positive**, about 1.67 rev/s; at-speed LED green |
| 3 | S300, S1000 | at-speed green within the ramp time, and stays green |
| 4 | M4 S300 | speed-in negative; at-speed (depends on the drive's rpm sign, F-14) |

## 0003-ini-duplicate-home-F12.patch

Removes the second `HOME = 0.0` in `[JOINT_0]` and `[JOINT_1]` (same value, but LinuxCNC warned "Unexpected multiple values"). Applied on the Pi on 2026-12-12 as `7bf2e68`. LinuxCNC restarted with no INI warnings. Rollback: `git revert 7bf2e68`.

## 0004-axis-scale-imperial-screws-F26.patch

| Change | File | Finding |
|---|---|---|
| `[JOINT_0] SCALE = 44346.5` (was 44557): X screw is 10 TPI | `lathe-remora-ec500.ini` | F-26 |
| `[JOINT_1] SCALE = -44346.5` (was −44138): Z screw is 11 TPI | `lathe-remora-ec500.ini` | F-26 |

Applied on the Pi on 2026-12-12 as `6a08a10`; after the restart `remora.joint.0.scale` = 44346.5 and `.1.scale` = −44346.5. Max step rate at 11 mm/s becomes 487.8 kHz (Remora limit 500 kHz, F-11).

**After applying, every stored work offset (G54…, `linuxcnc.var`) is off** by up to 0.5 % of its distance from home: Z G54 −123.19 moves about 0.54 mm. Touch off X and Z again before cutting. Homing is not affected (switch based).

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | `halcmd getp remora.joint.0.scale` / `.1.scale` | 44346.5 / −44346.5 |
| 2 | Home All | Homes normally |
| 3 | Repeat the Z caliper test (G53 Z−10 → Z−60) | 50.00 ± 0.03 |
| 4 | Repeat the X caliper test (G53 X−10 → X−35) | 25.00 ± 0.03 |


## 0005-z-backlash-F26.patch

| Change | File | Finding |
|---|---|---|
| `[JOINT_1] BACKLASH = 0.20`: Z nut play, measured 0.20 mm by indicator (T-05.4, 2026-12-12). The owner confirmed it is in the nut and cannot be adjusted | `lathe-remora-ec500.ini` | F-26 |

Applied on the Pi on 2026-12-12 as `5f21c7b`. After a clean restart, `ini.1.backlash` = 0.2 (`ini.0.backlash` = 0) and the spindle link came up at 46 V. Check 2 done: B = 0.02, A = 0.02 ✅.

Notes:
- LinuxCNC adds the correction when Z reverses. It needs acceleration headroom in the step generator: STEPGEN_MAXACCEL 440 against MAX_ACCELERATION 40 is plenty.
- At a reversal the commanded speed is near zero, so the extra 0.2 mm does not push the step rate past the Remora 500 kHz limit (F-11).
- Compensation assumes the carriage always follows the nut. A heavy cut that pushes the carriage against the other side of the nut can still shift it, so take finishing passes in one direction.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | `halcmd getp ini.1.backlash` | 0.2 |
| 2 | Repeat the T-05.4 Z indicator sequence (G53 Z−30 → −25 zero; −20 → −25: B; −30 → −25: A) | B and A within ±0.02 |
| 3 | Re-run `tests/T05-5-return-to-zero.ngc` | X and Z within 0.03 mm |

## 0006-spindle-index-F08-F15.patch

| Change | File | Finding |
|---|---|---|
| Remove the `IN01` Digital Pin module (P3_25, data bit 4). It overwrote the QDC index flag on the same bit | `Remora/lathe-ec500-rt1052-DMA.txt` (EC500 config, must be uploaded) | F-15 |
| `net encoder-phaseZ <= remora.input.04 => encoder.3.phase-Z` | `lathe-remora-ec500.hal` | F-08 |
| `net spindle-index-enable encoder.3.index-enable <=> spindle.0.index-enable` (uncommented) | `myLathe.hal` | F-08 |

How the index works with Remora v3.1.3 (`qdc.cpp`): the Z rising edge on P3_25 fires a GPIO interrupt that latches the encoder count. The QDC module then reports that latched count on PV 0 and holds data bit 4 high for 3 servo periods. `PRUencoder` sees `phase-Z` high while `index-enable` is set, and zeroes the position at the latched count, so the 1 ms servo period does not limit the index accuracy. The E6B2 Z output is NPN, so the rising edge is the end of the Z pulse. That end is still at the same angle every turn, which is all G33 needs.

Applied on the Pi on 2026-12-13 as `564d728`. tftpy is installed in `~/tftpvenv`. The first uploads of the 8782-byte JSON were **rejected by the EC500** (CRC incorrect, F-29). The minified copy `Remora/lathe-ec500-rt1052-DMA.min.json` (6471 bytes, same content) was accepted as the first upload after a power cycle. The clean boot log (`tests/ec500-boot-2026-12-13.log`) shows 31 digital inputs (was 32), no input on P3_25, `Quadrature Encoder has index at pin P3_25`, and the board reaching IDLE. HAL checks pending.

### Apply (LinuxCNC closed)
```bash
cd ~/linuxcncLathe && git apply /tmp/0006-spindle-index-F08-F15.patch && git commit -am "Spindle index (F-08/F-15)"
python3 -m venv ~/tftpvenv && ~/tftpvenv/bin/pip install tftpy     # once; upload_config.py needs tftpy
# upload the MINIFIED json, first upload after an EC500 power cycle (F-29)
cd ~/linuxcncLathe/Remora && ~/tftpvenv/bin/python upload_config.py lathe-ec500-rt1052-DMA.min.json
```
The board checks the CRC, stores the file and resets by itself. To roll back, upload the previous JSON (`git show HEAD~1:Remora/lathe-ec500-rt1052-DMA.txt`) the same way.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | LinuxCNC starts, homing, spindle S100 normal | No HAL errors; encoder still 80 counts/rev |
| 2 | Spindle M3 S100, `halcmd sets spindle-index-enable 1`, read it back after 1 s | FALSE (cleared by the index), `spindle.0.revs` near 0 just after |
| 3 | Repeat 2 several times, note `encoder.3.raw_count` each time the index fires (via a short logger) | The same raw count ±1 every time |
| 4 | T-09.3: G33 in air, then a test thread in scrap | Passes start at the same angle |

## 0007-joint-limit-margin-F30.patch

| Change | File | Finding |
|---|---|---|
| `[JOINT_0] MAX_LIMIT = 0.5` (was 0.0) | `lathe-remora-ec500.ini` | F-30 |
| `[JOINT_1] MAX_LIMIT = 0.5` (was 0.0) | `lathe-remora-ec500.ini` | F-30 |

Applied on the Pi on 2026-12-13 as `357b86d`. After a clean restart `ini.0.max_limit` = `ini.1.max_limit` = 0.5 (backlash 0.2 still set, spindle link at 46 V). Axis limits are unchanged, so programs and world-mode jogs still stop at 0.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | `halcmd getp ini.0.max_limit` / `ini.1.max_limit` | 0.5 / 0.5 |
| 2 | Home All, then F2 (machine off) and on again, 3 times | No soft-limit message |
| 3 | World mode: jog X+ and Z+ from home | Refused at 0 (axis limit) |

## 0008-home-inside-limit-F30.patch

| Change | File | Finding |
|---|---|---|
| `[JOINT_0] HOME = -0.05` and `[JOINT_1] HOME = -0.05` (were 0.0) | `lathe-remora-ec500.ini` | F-30 |

Why: after 0007 the joint limit was fine, but X parked at exactly the **axis** limit 0. At machine-off, pos-fb rounding (+0.00012 mm) became pos-cmd, and every machine-on printed "Note: Motion enabled after reaching a coordinate soft limit with active external offsets" (`motion.eoffset-limited` TRUE). HOME only sets where the axis parks after homing. Machine coordinates (HOME_OFFSET at the switch), G54 offsets and programs are unchanged.

Applied on the Pi on 2026-12-13 as `071f5fb`. After a clean restart `ini.0.home` = `ini.1.home` = −0.05, max_limit 0.5, spindle link at 46 V. Checks 1–3 passed (owner, 2026-12-13); this also covers 0007 checks 2–3.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | Home All | Both axes end at −0.050 (machine) |
| 2 | F2 off/on 3 times | No soft-limit error and no "Motion enabled after reaching a coordinate soft limit" note |
| 3 | World mode: jog X+ / Z+ | Stops at 0 |

## 0009-under-voltage-led-F31.patch

| Change | File | Finding |
|---|---|---|
| `net spindle-fault-under-voltage <= spindle-vfd.fault-under-voltage` (was `spindle-fault-under-volate`) | `st-mcp-drive.hal` | F-31 |

Applied on the Pi on 2026-12-13 as `af98001`. After the restart the signal has its writer (`spindle-vfd.fault-under-voltage`) and its reader (the pyVCP LED). Checked with T-08.8: 48 V off at the spindle drive, spindle stopped. The under-voltage LED and the general fault LED light, and LinuxCNC reports the spindle amplifier fault (`spindle.0.amp-fault-in`).


## 0010 stMcpDrive busy loop and log flood (F-10)

Two files:
- **`0010a-stMcpDrive-source-F10.patch`**: applies to `~/stMcp/LinuxcncMcp/stMcpDrive.c`, which matches the installed `/usr/bin/stMcpDrive` (both 2025-01-26 12:06).
- **`0010b-stMcpDrive-hal-F10.patch`**: applies to `st-mcp-drive.hal` in the config.

| Change | Why |
|---|---|
| The main loop now waits for the next 1 ms tick (`clock_nanosleep`, absolute monotonic deadline) | It used to spin at 100 % of one core. 1 ms keeps the ASPEP 1 ms intra-packet pause and 500 ms timeout. Replies are paced by the FTDI latency timer (16 ms) anyway |
| `CLOCK_MONOTONIC` instead of `CLOCK_REALTIME` for the protocol delay | An NTP time step could fake a 500 ms timeout and drop the link |
| "Start motor" is printed once per start. "Set speed command" is printed only with `-v`. Link-state and fault-flag changes are printed with a timestamp | The log flood: 26 MB in 2 min (F-10) |
| The serial port is closed on exit only if it was opened | The error path called `Close()` through an uninitialised pointer and segfaulted |
| The HAL `loadusr` runs `/home/john/linuxcncLathe/bin/stMcpDrive` | No sudo needed. `/usr/bin/stMcpDrive` stays untouched for rollback |

Protocol behaviour is unchanged: the same commands, sent under the same conditions. The library already drops duplicate queued actions.

Applied on the Pi on 2026-12-13: config `5c713fa` (`bin/stMcpDrive` + HAL). Source patched in `~/stMcp/LinuxcncMcp`, original kept as `stMcpDrive.c.2025-01-26`. After the restart: `/home/john/linuxcncLathe/bin/stMcpDrive` running, **CPU 0.5 %** idle, 46 V / 24 °C, print log 2.4 kB after 2 min with only timestamped link lines. Checks 1–3 and 5 (idle) done. Check 4 ✅ (02:52–02:53): M3 S100 at-speed after 1.2 s (drive 90, encoder 89 rpm), S1000 after 7.5 s (ramp, as in T-08.4), M4 S300 after 3.3 s (−291/−294), M5 stops. CPU at most 6.7 % (one sample) while running, otherwise 0–0.5 %. Print log 3.7 kB. Check 6 not repeated (no protocol change). The link still resets every 19.7 s (see F-10). Build tested on the Pi in `/tmp/f10build` (Release, no RPATH, so it uses `/lib/liblinuxcnchal.so.0` like the installed binary). A duplicate-name start now exits cleanly instead of segfaulting.

### Apply (LinuxCNC closed)
```bash
cd ~/stMcp/LinuxcncMcp && cp stMcpDrive.c stMcpDrive.c.2025-01-26 && patch -p1 < /tmp/0010a-stMcpDrive-source-F10.patch
mkdir -p /tmp/f10b && tar --exclude=./build --exclude=./.git -cf - . | tar -C /tmp/f10b -xf -
cmake -S /tmp/f10b -B /tmp/f10b/build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_SKIP_BUILD_RPATH=ON && ninja -C /tmp/f10b/build stMcpDrive
mkdir -p ~/linuxcncLathe/bin && cp /tmp/f10b/build/stMcpDrive ~/linuxcncLathe/bin/
cd ~/linuxcncLathe && git apply /tmp/0010b-stMcpDrive-hal-F10.patch && git add bin/stMcpDrive st-mcp-drive.hal && git commit -m "stMcpDrive 1 ms loop (F-10)"
```

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | `pgrep -a stMcpDrive` | `/home/john/linuxcncLathe/bin/stMcpDrive -n spindle-vfd` |
| 2 | `top`: CPU of stMcpDrive, spindle off and at S1000 | < 5 % (was 100 %, T-08.10) |
| 3 | Spindle panel: voltage, temperature, fan | Unchanged (46 V …) |
| 4 | M3 S100 / S1000 / M4 S300 / M5, at-speed times as in T-08.4 | Same behaviour |
| 5 | Size of `/tmp/linuxcnc.print.*` after a spindle run | A few kB, timestamped link/fault lines only |
| 6 | Fault test T-08.8 (48 V off) | Same response, one timestamped "drive fault flags" line |

## 0011-nvmpg-buttons-velocity-T11.patch

| Change | File | Test |
|---|---|---|
| `[HALUI] MDI_COMMAND = M3 S100` (creates `halui.mdi-command-00`) | `lathe-remora-ec500.ini` | T-11 |
| `net mpg-btn-spindle remora.NVMPGinput.2 => halui.mdi-command-00`: the Spindle button starts M3 S100 (counter-clockwise seen from the tailstock) | `lathe-remora-nv-mpg.hal` | T-11 |
| `net mpg-btn-home remora.NVMPGinput.4 => halui.home-all`: the Home button runs Home All | `lathe-remora-nv-mpg.hal` | T-11 |
| `axis.x/z.jog-vel-mode 1`: the handwheel stops the axis when the wheel stops | `lathe-remora-nv-mpg.hal` | T-11 |

Owner's choice: only Home and Spindle are wired. GotoZ, Zero and 1/2 stay unassigned. The Spindle button only starts the spindle; stop it with M5 or the AXIS spindle stop. halui MDI needs the machine on, homed and idle (not while a program runs).

Applied on the Pi on 2026-12-13 as `00594a1`. After the restart both nets are connected and `jog-vel-mode` is TRUE for X and Z.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | Machine on, not homed: press Home on the pendant | Both axes home (same as Home All) |
| 2 | Homed, idle: press Spindle | M3 S100, counter-clockwise from the tailstock; at-speed |
| 3 | ×10, quick quarter turn of the wheel | The axis stops when the wheel stops |


## 0012-nvmpg-spindle-toggle-T11.patch

The owner asked for the pendant Spindle button to **toggle**: the first press starts M3 S100, the next press stops.

| Change | File |
|---|---|
| `edge` (rising, one servo period) on `NVMPGinput.2`. `and2` with `not spindle-on` → start request; `and2` with `spindle-on` → stop request. Each request is stretched to 200 ms by `oneshot`, then goes to `halui.mdi-command-00` (M3 S100) or `halui.spindle.0.stop` | `lathe-remora-nv-mpg.hal` |

Why not `toggle2nist`: in LinuxCNC 2.9 it reacts to **both** edges (`in != old_in`). Releasing the button after the spindle has started would therefore stop it again. Here the decision is taken once, on the press, from the spindle state at that moment.

Applied on the Pi on 2026-12-13 as `f59709f`. After a clean restart the nets are connected (`NVMPGinput.2` → edge → and2 → oneshot → `halui.mdi-command-00` / `halui.spindle.0.stop`), the six functions are in the servo thread, and the spindle link is at 46 V.

### Check after applying

| # | Check | Expected |
|---|---|---|
| 1 | Spindle off: press and hold Spindle for 2 s | Starts M3 S100 and keeps running after release |
| 2 | Spindle on: press Spindle | Stops |
| 3 | Spindle started from MDI (e.g. M3 S300): press Spindle | Stops (the state comes from `spindle.0.on`) |

## 0013-stMcpDrive-F10-diagnostic.patch

Diagnostic build of `stMcpDrive` (F-10). Built from a copy in `/tmp/f10d`; the sources in `~/stMcp` are unchanged.

| Change | File |
|---|---|
| Log every link loss: cause (`rx timeout`, `rx parse error`, `rx unexpected bytes`), the pending request header and type, its state, time waited, transactions sent / replies OK (total and since the last event), and up to 48 raw bytes received | `lib/MotorControlProtocol/aspep/src/aspepDriver.c` |
| New read-only MCP action `MAE_GET_VOLTAGE_THRESHOLDS` (GET_DATA_ELEMENT of 16-bit registers 112/113), read once at the first connection (max 3 tries) and logged | `mcp/inc/mcpDefinition.h`, `mcp/inc/mcpManager.h`, `mcp/src/mcpManager.c`, `stMcpDrive.c` |

Installed on 2026-12-13 as `~/linuxcncLathe/bin/stMcpDrive` (commit `721901d`). The patch 0010 binary is kept as `bin/stMcpDrive.0010`. Rollback: `cp bin/stMcpDrive.0010 bin/stMcpDrive` and restart LinuxCNC. The log lines start with `stMcpDrive … DIAG` in `/tmp/linuxcnc.print.*`.

First results: see F-10 in `03-Review-Findings.md`. All losses are timeouts with no reply byte; the drive does not support the voltage threshold registers.

## 0014-stMcpDrive-F10-timing.patch

| Change | File |
|---|---|
| `INTRA_PACKET_PAUSE_NS` 1 ms → **5 ms** (pause between the ASPEP header and the payload) | `lib/MotorControlProtocol/aspep/src/aspepDriver.c` |
| `TIMEOUT_NS` 500 ms → **100 ms** (reply timeout) | same |
| Reply-time statistics printed every 60 s (`DIAG reply stats`) | same |

Applied on top of the 0013 diagnostic build. Installed on 2026-12-13 as `bin/stMcpDrive` (commit `7b777c3`); the 0013 binary is kept as `bin/stMcpDrive.0013`.

Result: 0 link losses in 3 min idle and 3 min at S500, against 6 + 6 with 0013. Replies take 6.5 ms on average, at most 14.6 ms. Details under F-10.


## 0015-stMcpDrive-F10-reassemble-replies.patch

| Change | File |
|---|---|
| The driver keeps received bytes in `mRxAccum` until the packet is complete (size from the header: 4 bytes for beacon/ping/error or a bad header CRC, 4 + payload length for request/response), then parses it. Extra bytes after a packet are logged and dropped. The buffer is cleared at each new request and at a timeout. Each partial read is logged (`rx partial reply, waiting for the rest`) | `lib/MotorControlProtocol/aspep/inc/aspepDriver.h`, `aspep/src/aspepDriver.c` |

Fixes the payload-length error seen once with 0014, where a 26-byte reply arrived as 20 + 6 bytes and the link reconnected. Installed on 2026-12-13 as `bin/stMcpDrive` (commit `c527a03`); the 0014 binary is kept as `bin/stMcpDrive.0014`.

## 0016a-spindle-ramp-250.patch and 0016b-stMcpDrive-release.patch

| Change | File |
|---|---|
| `setp spindle-ramp.maxv 120` → **250** rpm/s | `st-mcp-drive.hal` |
| Release build of `stMcpDrive` with the 0014/0015 fixes. The link logs one line when it goes down (`link down`) and one when it is back (`link up after N ms`), not every state. Only the first error of an outage is printed, and all are counted. Partial (split) replies are counted, not printed. A `link stats 10 min` line gives replies, mean/max reply time, split replies and errors. The voltage-threshold read (not supported by the drive) is removed | `stMcpDrive.c`, `lib/MotorControlProtocol/aspep/src/aspepDriver.c` |

Applied on the Pi on 2026-12-13 as commit `afa2257`. Rollback binaries in `bin/`: `stMcpDrive.0015` (diagnostic + reassembly), `.0014`, `.0013`, `.0010`. After the restart: `maxv` = 250, link up at the first attempt, bus 45 V.

Source of the release build: the copy of `~/stMcp/LinuxcncMcp` built in `/tmp/f10d` (not persistent). The patches 0013, 0014, 0015 and 0016b together give the full change against `~/stMcp/LinuxcncMcp`.

## 0017a-spindle-link-watchdog-F06.patch and 0017b-stMcpDrive-heartbeat-F06.patch

Spindle link watchdog (F-06, T-08.9).

| Change | File |
|---|---|
| New pins `spindle-vfd.heartbeat` (toggles on every fresh GetMotorValue reply, about 50–150/s) and `spindle-vfd.link-ok`. The library counts GetMotorValue replies (`mMotorValueCount`) | `stMcpDrive.c`, `lib/MotorControlProtocol/mcp/*/mcpManager.*` |
| `edge` (both edges) → `oneshot` 0.5 s retriggerable = link alive. `not` + `and2` with `spindle-on` = link lost. `or2` with the drive fault → `spindle.0.amp-fault-in` (LinuxCNC switches the machine off). `message`: "Spindle drive link lost (no reply for 0.5 s) - machine switched off". The pyVCP fault LED still shows the drive fault only | `st-mcp-drive.hal` |

Detects a lost serial link, a drive that stops answering, and a hung or killed `stMcpDrive`. There is no latch: the fault clears by itself when the spindle is off or the heartbeat returns. The machine stays off until the operator re-enables it.

**Limit:** the drive firmware has no command timeout. With a dead link the spindle keeps its last speed until the link returns (then `stMcpDrive` sends Stop, because `spindle-on` is off after machine-off), or until the 48 V is switched off or E-stop is pressed. A firmware timeout (BldcDrive) would close this gap.

Standalone `halrun` test of the HAL logic (2026-12-13), heartbeat toggled at 50 Hz by hand: spindle on without heartbeat → fault and message at once; heartbeat running → no fault; heartbeat stopped 0.3 s → no fault; stopped 0.7 s → fault and message; heartbeat back → fault clears; spindle off → no fault; drive fault alone → amp fault.

Applied on the Pi on 2026-12-13: `linuxcncLathe` `27b3ffd` (HAL + `bin/stMcpDrive`, md5 `73299851…`; rollback `bin/stMcpDrive.0016`). Source committed in `~/stMcp`: library `e6e8ce2`, `LinuxcncMcp` `e6555f8` (not pushed yet).

### 0017c and 0017d: start-up fixes for 0017

LinuxCNC refused to start twice after 0017a (it stopped cleanly; nothing moved):
- `0017c-watchdog-hal-order-fix.patch` (`01fbaf2`): `spindle-fault` was netted to `spindle-fault-or.in0` before `or2` was loaded. Both nets now sit after the `loadrt` block.
- `0017d-watchdog-single-loadrt.patch` (`0c4c883`): `edge`, `oneshot`, `not` and `and2` are already loaded by the pendant Spindle-button logic (patch 0012), and a realtime component can be loaded only once. The watchdog instances are added to those `loadrt` lines in `lathe-remora-nv-mpg.hal`.

The standalone `halrun` test loaded only the watchdog, so it caught neither problem.

After 0017d (13:34:49): LinuxCNC up, link up, bus 46 V, `link-ok` TRUE, heartbeat toggling, `spindle-link-alive` TRUE, no fault. The pendant button nets are unchanged.

## 0018: firmware command timeout (F-06), BldcDrive

Status: **flashed 2026-12-13** with the J-Link (verify OK). The flash read just before writing (`0018-firmware/before-f06.bin`) is SHA-256 `75e7a4d8…3ced64`, the verified as-flashed firmware. After restart: `wMcpTimeoutStops` = 0, `hMcpSilenceTicks` = 500 (no host connected, motor idle). Earlier status: prepared, not flashed. `BldcDrive` `main` `7402957`, tag `as-flashed-2026-12-13` (source `246ca06` + the flashed `Lathe.elf`), patch `0018-firmware-command-timeout-F06.patch`, build in `0018-firmware/` (`Lathe-f06.bin`, 36440 bytes, SHA-256 `6004dd7c…f378`).

Change (`Lathe/Src/mc_tasks.c`, USER CODE sections only, so CubeMX/MC Workbench regeneration keeps it):
- In the Medium Frequency Task (1 kHz), right after the MCP packet handling: count the ticks with no MCP packet.
- After 500 ticks (0.5 s), if the motor is driven (not IDLE, STOP, WAIT_STOP_MOTOR or a fault state), call `MCI_StopMotor()`, the same function the host Stop command uses. `wMcpTimeoutStops` counts these stop requests (readable with the J-Link at `0x2000069C`).
- The motor restarts only on a new Start command from the host.

Margin: `stMcpDrive` sends about 62 requests per second (one every 16 ms; measured on the Pi: 11 101 in 180 s); the longest normal gap is one 100 ms host timeout plus retry. 0.5 s matches the LinuxCNC watchdog of patch 0017.

Rollback: flash the tag `as-flashed-2025-01-31` (`Lathe/STM32CubeIDE/Debug/Lathe.elf`, SHA-256 `75e7a4d8…3ced64`). The flash script also saves the flash content before writing (`C:\Users\Public\jlink\before-f06.bin`).

## 0019-ec500-link-guard-F33.patch

EC500 link guard (F-33, also closes F-02). Status: **installed 2026-12-13** (`6e68a0f`), live tests T-13.2–13.6 passed the same day.

| Change | File |
|---|---|
| New file. Latches a "position no longer trusted" event while a joint is homed: **a)** `remora.status` falls while `remora.enable` is still on (Ethernet ERROR, bad payload, EC500 E-stop; a normal E-stop or machine-off drops `remora.enable` first, so it does not trigger), or **b)** X or Z `pos-fb` jumps ≥ 2 mm in one 1 ms servo period (`ddt` + `wcomp` ±2000 mm/s; MAX_VELOCITY is 11 mm/s, the largest normal spike-filter step in the logs is ≈ 1400 counts = 0.03 mm, the 2026-12-13 reset jumps were 648 666 and 777 284 counts). While latched: `iocontrol.0.emc-enable-in` is held off (E-stop), the message "EC500 link lost or position jump - X and Z un-homed - Home All before continuing" is shown, and once `motion.motion-enabled` is off, `halui.joint.0/1.unhome` are raised. The latch clears when neither joint is homed | `ec500-link-guard.hal` |
| `remora-status` no longer drives `iocontrol.0.emc-enable-in` directly (it goes through the guard's `and2`) | `lathe-remora-ec500.hal` |
| New HALFILE `ec500-link-guard.hal` after `st-mcp-drive.hal`. `NO_FORCE_HOMING = 0`: MDI and programs are refused until X and Z are homed | `lathe-remora-ec500.ini` |
| The `ec500-*` instances of `edge`, `not`, `and2` (in `lathe-remora-nv-mpg.hal`) and of `or2`, `message` (in `st-mcp-drive.hal`) are added to the existing `loadrt` lines (one `loadrt` per component, see 0017d). Stale watchdog comment updated (heartbeat ≈ 60/s; firmware timeout exists since 0018) | `lathe-remora-nv-mpg.hal`, `st-mcp-drive.hal` |

Why un-home only once motion is disabled: LinuxCNC refuses to un-home in teleop (world) mode ("must be in joint mode or disabled to unhome"); task accepts `EMC_JOINT_UNHOME` in the ESTOP state (checked in the 2.9.3 source, `emctaskmain.cc`, `command.c`, `homing.c`).

After an event: the machine goes to E-stop and both joints are un-homed. Reset the E-stop (if the link is back), machine on, **Home All**. Work offsets set before the event are valid again after the new homing; offsets set *after* an event without re-homing would be wrong, which this now prevents.

Side effects of `NO_FORCE_HOMING = 0`: before homing, no MDI (including the pendant Spindle button, which uses `halui.mdi-command-00`) and no world-mode jogging (the pendant jogs `axis.x/z`); jog in joint mode from AXIS, or home first.

Test: offline `halrun` test of the guard logic with stand-in signals (`0019-test/mk-guard-test.sh` builds the test HAL file, `0019-test/guard-run.sh` runs it; copied to `/tmp` on the Pi, runs only while LinuxCNC is stopped), then the live tests T-13.

Offline test 2026-12-13 (LinuxCNC stopped): 16/16 lines as expected: normal E-stop no trip; link lost while enabled latches and holds E-stop, un-home only once motion is off, latch clears only when both joints are un-homed; X steps 0.03 and 1.47 mm no trip; X −17.53 mm and Z +14.63 mm jumps trip; jump while un-homed no trip; message shown once per trip.

Live behaviour (T-13): link loss → E-stop (stays in E-stop until the link is back and F1 is pressed); feedback jump with the link up → `emc-enable-in` is low only ≈ 0.4 s, so task switches the machine off (abort, spindle off) rather than staying in E-stop. In both cases X and Z are un-homed within 0.5 s and the message is shown.

### 0019b-guard-threshold-0.5mm.patch

Installed 2026-12-13 (`d56a856`, applied live with `halcmd setp`, no restart). Jump threshold 2 mm → **0.5 mm** per 1 ms servo period (`wcomp` ±500 mm/s on X and Z).

Why: F-33 root cause is a 48 V power cycle (the EC500 is fed from the 48 V bus). If that happens while LinuxCNC is in E-stop, the Pi is not polling the EC500 and does not see the link loss; the restart is only caught on E-stop reset through the counter jump, which equals the distance between the tool and where the EC500 last started. With 0.5 mm, an undetected frame shift is at most 0.5 mm. Margin over the largest normal step (0.033 mm) ≈ 15×.

Tests: T-13.7, T-13.8.
