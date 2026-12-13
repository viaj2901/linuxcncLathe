# 02: Software configuration (as-is)

## 1. Raspberry Pi 5

| Item | Value |
|---|---|
| OS | Raspberry Pi OS 12 (Bookworm), 64-bit |
| Kernel | 6.6.32-v8-16k PREEMPT_RT, installed with `install-kernel` (7.3-Software/7.3.2-LinuxCNC) |
| Kernel cmdline additions | `isolcpus=2,3 rcu_nocbs=2,3 nohz_full=2,3` (also `max.processor.cstate=1`, which is a typo and does nothing on ARM) |
| LinuxCNC | **Package** `linuxcnc-uspace 1:2.9.3` (`/usr/bin/linuxcnc`, desktop launcher → standard config picker) ✅. A run-in-place build of v2.9.3 also exists in `~/linuxcnc-source-dir` (not used by the launcher) |
| Remora HAL components | `/usr/lib/linuxcnc/modules/`: `remora-eth-3.0.so` + `nvmpg.so` (2024-11-22), `PRUencoder.so` (2025-01-24), from `~/Remora-RT1052-cpp` @ `fd152f3` = **v3.1.3** (2024-07-27) ✅ |
| Spindle component | `/usr/bin/stMcpDrive` (built 2025-01-26) ✅. Serial link: **FTDI US232R** USB→RS-232 (`/dev/serial/by-id/usb-FTDI_US232R_FTHGC1AW-if00-port0` → ttyUSB0) + **RS-232 → 3.3 V level converter** at the drive ✅ |
| Network | eth0 static 10.10.10.11/24 (Remora only, 100 Mbit/s full duplex), wlan0 DHCP 192.168.3.54 (SSH, key auth). EC500 answers at **10.10.10.10** ✅. DHCP also installs an odd `default via 8.8.8.8` route (harmless) |
| Real-time | CPUs 2–3 isolated ✅. Servo latency (60 s, idle, `latency-histogram --nobase --nox`): **−6.0 / +6.8 µs**, σ 0.2 µs ✅. CPU governor **`performance`** on all cores, set at boot by `/etc/systemd/system/cpu-performance.service` (installed 2026-12-11; undo: `sudo systemctl disable --now cpu-performance` + reboot) |
| Power | ⚠ **Repeated under-voltage** in the kernel log on 2026-12-11 (one episode 18:48 → 20:15); `vcgencmd get_throttled` = 0x50000; EXT5V = 4.84 V (F-21) |
| Config directory | **`~/linuxcncLathe`** (git, `origin` = github.com/viaj2901/linuxcncLathe; baseline commit `60dc1e6 As-is 2026-12-11`, then `9c3d3fe` safety config patch 0001; not pushed). Byte-identical to `7.3-Software/7.3.5-ExportFromRaspberry/linuxcncLathe` (checked 2026-12-11). `~/linuxcnc/subroutines` and `~/linuxcnc/m_codes` (INI paths) do not exist |
| Touchscreen | Elo IntelliTouch 2500U, calibrated with a udev rule (7.3.1-Touchscreen) |
| On-screen keyboard | wvkbd (7.3.3-VirtualKeyboard) |

The exported copy has uncommitted changes: the Remora JSON step length went from 5 to 1, plus changes to the tool table and `linuxcnc.var`. Commit them on the Pi so that the repository matches the machine.

## 2. LinuxCNC configuration files

| File | Role |
|---|---|
| `lathe-remora-ec500.ini` | Main INI (machine "Lathe-Remora-EC500") |
| `lathe-remora-ec500.hal` | Remora component, joints, home switches, spindle encoder |
| `lathe-remora-nv-mpg.hal` | NVMPG pendant and hand-wheel (software encoder on WHA/WHB) |
| `st-mcp-drive.hal` | Spindle drive (`stMcpDrive`), speed ramp, at-speed, faults, fan |
| `myLathe.hal` | Spindle feedback to motion, MPG rpm display, abs/scale/lowpass, manual tool-change loop-back |
| `axis_manualtoolchange.hal` | Not in the export, so it is loaded from the LinuxCNC library (`lib/hallib`) |
| `postgui_call_list.hal` → `custom_postgui.hal` | pyVCP panel connections |
| `custompanel.xml` | pyVCP panel: spindle power, temperature, voltage, command, speed, faults, limit LEDs |
| `lathe-tool.tbl` | Tool table (`T1 P1 X0 Z0`) |
| `linuxcnc.var` | Parameters (G54 = X −57.4116, Z −123.1934 at export) |
| `remora-ec500.ini/.hal`, `remora-nv-mpg.hal` | Original 3-axis mill templates, **not used** |
| `Remora/lathe-ec500-rt1052-DMA.txt` | Remora JSON for this lathe (**the active one**) |
| `Remora/ec500-rt1052-DMA.txt` | Remora template, not used |
| `Remora/upload_config.py` | Uploads a JSON over TFTP to 10.10.10.10 |

### 2.1 Key INI values

| Section / key | Value | Comment |
|---|---|---|
| `[DISPLAY] DISPLAY` / `LATHE` | axis / 1 | Lathe mode, front tool |
| `[KINS]` | trivkins `coordinates=xz`, 2 joints | joint 0 = X, joint 1 = Z |
| `[RS274NGC] RS274NGC_STARTUP_CODE` | `G7 G18 G21 G40 G90 G54` | Diameter mode at start (F-01, since `9c3d3fe`) |
| `[EMCMOT] SERVO_PERIOD` | 1 000 000 ns (1 kHz) | No base thread (Remora does the stepping) |
| `[TRAJ] NO_FORCE_HOMING` | 0 (patch 0019; was 1) | 1: programs can run without homing (F-02). Patch 0019 sets 0: MDI and programs are refused until homed (F-33) |
| `[TRAJ] MAX_LINEAR_VELOCITY` | 11 mm/s | |
| `[JOINT_0]` X | SCALE 44346.5 (patch 0004; was 44557), vel 11, acc 40, STEPGEN_MAXACCEL 440, limits −120…0 (joint max 0.5, patch 0007; HOME −0.05, patch 0008), FERROR 1.0 | |
| `[JOINT_1]` Z | SCALE −44346.5 (patch 0004; was −44138), vel 11, acc 40, STEPGEN_MAXACCEL 440, BACKLASH 0.20 (patch 0005, nut play), limits −300…0 (joint max 0.5, patch 0007; HOME −0.05, patch 0008) | `[AXIS_Z] MAX_ACCELERATION` 40 (was 400, F-12) |
| Homing (both) | SEARCH +5, LATCH +2, FINAL 5 (was −5), OFFSET 1.0 / 1.5, HOME 0, SEQUENCE 1, IGNORE_LIMITS YES | Switches at + end; homes both axes together |
| `[DISPLAY] MAX_FEED_OVERRIDE` | 1.5 | 150 % (was 10, F-12) |

### 2.2 HAL signal map

| Signal | Writer → readers | Purpose |
|---|---|---|
| `user-enable-out` | iocontrol.0.user-enable-out → remora.enable | Machine on → EC500 enable |
| `user-request-enable` | iocontrol.0.user-request-enable → remora.reset, spindle-vfd.err-reset | Reset Remora and spindle faults when the user turns the machine on |
| `remora-status` | remora.status → iocontrol.0.emc-enable-in, nvmpg.comms-status | **Only** E-stop chain: Remora comms OK |
| `ec500-enable-ok` (patch 0019) | ec500-enable-and.out → iocontrol.0.emc-enable-in | E-stop chain after 0019: `remora-status` AND no un-cleared EC500 link/position loss (`ec500-link-guard.hal`, F-33) |
| `ec500-lost` / `ec500-unhome` (patch 0019) | ec500-lost-latch.out → message; ec500-unhome-and.out → halui.joint.0/1.unhome | Latched on link loss while enabled or a pos-fb jump ≥ 0.5 mm in 1 ms (0019b; was 2 mm); un-homes X and Z once motion is disabled |
| `j0pos-cmd` / `j0pos-fb` / `j0enable` | joint.0 ↔ remora.joint.0 | X position loop (Remora PGAIN 10) |
| `j1pos-cmd` / `j1pos-fb` / `j1enable` | joint.1 ↔ remora.joint.1 | Z |
| `both-home-x` | remora.input.13 → joint.0.home-sw-in, joint.0.**pos**-lim-sw-in, pyvcp.x-limit-switch | F-05 fixed |
| `both-home-z` | remora.input.14 → joint.1.home-sw-in, joint.1.**pos**-lim-sw-in, pyvcp.z-limit-switch | F-05 fixed |
| `encoder-count` | remora.PV.0 → encoder.3.raw_count | QDC count (×4, 80/rev) |
| `spindle-position` | encoder.3.position → spindle.0.revs | G33 / G76 / G95 |
| `spindle-velocity` | encoder.3.velocity → lowpass.0.in | rev/s, raw (12.5 rev/s steps); position-scale **−80** so M3 is positive (patch 0002) |
| `spindle-fb-filtered-rps` | lowpass.0.out (gain 0.01 ≈ 100 ms) → spindle.0.speed-in, abs.0.in | rev/s, signed (patch 0002, F-24) |
| (index) | `spindle.0.index-enable` not connected | G33 cannot sync to the index (F-08) |
| `spindle-cmd` | spindle.0.speed-out → spindle-ramp.in, near.0.in1 | rpm, signed |
| `spindle-ramped` | spindle-ramp.out (120 rpm/s) → spindle-vfd.speed-command, pyvcp.spindle-command | |
| `spindle-on` | spindle.0.on → spindle-vfd.spindle-on, nvmpg.spindle-on | |
| `spindle-speed-from-vfd` | spindle-vfd.spindle-RPM → near.0.in2, nvmpg.spindle-rpm | Drive-reported spindle rpm |
| `spindle-at-speed` | near.0.out (scale 1.02, difference 10) → spindle.0.at-speed, pyVCP LED | Motion waits for ±2 % or ±10 rpm (patch 0002, F-14) |
| `spindle-fault` | spindle-vfd.fault → spindle.0.amp-fault-in | Any drive fault → machine fault |
| `stMcpDriveActivateCoolingFan` | spindle-vfd.activate-cooling-fan → remora.output.04 | OT05 |
| `mpg-*` | nvmpg / encoder.0 / halui → axis.x/z.jog-* | MPG jog, x-select / z-select |
| `tool-prepare-loopback` | iocontrol.0.tool-prepare → tool-prepared | Manual tool change |

### 2.3 Remora JSON (`lathe-ec500-rt1052-DMA.txt`)

| Thread | Rate | Modules |
|---|---|---|
| DMA | 500 kHz nominal, 1 µs slots | 6 × DMAstepgen (joints 0–5; only 0 and 1 used), Step Length 1, Step Space 1 |
| Base | 40 kHz | QDC encoder (PV 0, ChA P4_13, ChB P4_14, Index P3_25, index data bit 4, filter PER 10 / CNT 4) |
| Servo | 1 kHz | 32 digital inputs (all Invert = True except IN10 and IN11), 16 digital outputs, NVMPG |

Upload procedure (from the Pi):

```bash
cd ~/Remora-RT1052-cpp/LinuxCNC && source my-venv/bin/activate
python3 upload_config.py ~/linuxcnc/configs/<lathe>/Remora/lathe-ec500-rt1052-DMA.txt
# power-cycle the EC500, then check the boot log on the UART (115200)
```

The last boot log (`tmp/EMC500Output.txt`) shows the lathe JSON loaded: QDC module present, 6 DMA stepgens, DMA thread 500000, NVMPG. Step Length is not printed in the log.

## 3. Spindle: `stMcpDrive` (Pi side)

| Item | Value |
|---|---|
| Type | LinuxCNC userspace component, `loadusr -Wn spindle-vfd stMcpDrive -n spindle-vfd` |
| Library | `MotorControlProtocol` (own implementation of ST ASPEP + MCP, unit-tested with GoogleTest) |
| Serial | hard-coded `/dev/ttyUSB0`, 115200 8N1, non-blocking (`O_NDELAY`, VMIN = VTIME = 0) |
| Behaviour | When `spindle-on` goes high and the drive is IDLE: ClearFault + Start. While RUN: SetSpeed if the error is > 4 rpm. When `spindle-on` is low: SetSpeed 0 + Stop (sent on every loop). `err-reset` is honoured only while the spindle is off |
| Conversion | motor rpm = spindle rpm × 48 / 24 (parameters `motor-pulley-nb-teeth` = 24, `spindle-pulley-nb-teeth` = 48) |
| Telemetry pins | motor-RPM, spindle-RPM, input-volt, output-power, temperature, error-code, fault bits |
| Fan | `activate-cooling-fan` = temperature > `fan-activation-threshold` (30 °C), hysteresis param (default 0) |
| Parameters with no effect | `loop-time`, `max-motor--rpm` (2000, never applied), `min-motor-rpm` (200, never applied), `tolerance` (used only for the internal `at-speed` pin, which is not connected) |
| Build | `stMcp/stMcp/LinuxcncMcp`, CMake. Expects `/home/john/linuxcnc-source-dir` and `/home/john/stMcp/MotorControlProtocol` |

## 4. Spindle drive firmware (EVLDRIVE101-HPD)

| Item | Value | Source |
|---|---|---|
| **Production source** | `7.3.6-BLDCFirmware/BldcDrive/Lathe` (STM32CubeIDE project, Workbench `BldcDrive/Lathe.stwb6`). Last source change `main.c` 2025-01-31 19:23; `STM32CubeIDE/Debug/Lathe.elf` built 19:24, and no source file is newer than the ELF. **Confirmed flashed** (T-08.0, 2026-12-13): source → ELF and ELF → chip flash are byte-identical, image 36 352 bytes, SHA-256 `75e7a4d8…3ced64`. The build links with an absolute path to `C:\Users\John Doe\Documents\Lathe\BldcDrive\…\STM32G071KBUX_FLASH.ld`: a second copy of the project (identical linker script and ELF). Git: the real project `C:\Users\John Doe\Documents\Lathe\BldcDrive` has the first commit `84cc16c` "As-flashed 2025-01-31", tag `as-flashed-2025-01-31`, pushed to the private GitHub repository `viaj2901/BldcDrive` (byte-exact via `.gitattributes * -text`; build intermediates ignored, `Lathe.elf` kept). The old staged index is on the local branch `staged-index-before-2026-12-13`. The cloud copy `7.3.6-BLDCFirmware/BldcDrive` is an identical duplicate with its own uncommitted `.git` | 2026-12-11, 2026-12-13 |
| Experimental copy | `7.3.6-BLDCFirmware/Spindle/Spindle` (CMake, 2025-01-25): adds Scrutiny debug and open-loop modes; speed PID Kp 8124 / KIDIV 1024; **POLE_PAIR_NUM 8 (wrong)**. Not for production | 2026-12-11 |
| MCU / SDK | STM32G071KB, X-CUBE-MCSDK 6.3 FOC, STM32CubeIDE (production) / CMake + VS Code (experimental), J-Link | `BldcDrive/Lathe` |
| Control | Speed mode, Hall sensors 120°, `HALL_PHASE_SHIFT` 305° | `pmsm_motor_parameters.h` |
| `POLE_PAIR_NUM` | **4** in production `BldcDrive` ✅ (8-pole motor). Defined in `Inc/pmsm_motor_parameters.h:31`, used as `.bElToMecRatio` in `Src/mc_config.c` / `mc_config_common.c`. Generated from the Workbench `.stwb6` (`"polePairs"`): change it there, not by hand. The experimental `Spindle` copy still has 8 | F-07 |
| Speed limits / PID | MAX_APPLICATION_SPEED 3000 rpm, default target 200 rpm; speed PID Kp 1500 (01Hz unit), KIDIV 64 (production) | `drive_parameters.h` |
| Protection | OV 52 V (turn off PWM), UV 8 V, OT 110 °C, nominal current 20 A | `drive_parameters.h`, `pmsm_motor_parameters.h` |
| PWM | 16 kHz | |
| Comms | USART1 PB6 TX / PB7 RX, 115200, ASPEP / MCP (ST Motor Pilot compatible) | `Spindle.ioc` |
| Comm-loss behaviour | **No timeout** in either source: the motor keeps its last command | F-06 |
| Debug | SEGGER RTT, scrutiny-embedded | |

Earlier six-step attempt (2024): `7.1-Electronic/BLDCDrive/MotionControlProject` (MCSDK project `Lathe.stwb6`). Hall delay measurement: `7.1-Electronic/Motor/QW86F4H03L30750/HallDelayPhase1`.

## 5. CAM: Fusion 360 post (`linuxcnc turning.cps`)

- Outputs **G7 (diameter mode)**, with X values doubled (`xFormat scale:2`).
- Retract is selectable between G28 and G53. Older programs contain `G28 U0` / `G28 W0`, which LinuxCNC does **not** understand as incremental X/Z (U and W are separate axes there). Newer programs use `G53 G0 X0` / `G53 G0 Z0`, commented out in the latest test files.
- Every program uses G95 (feed/rev) and G96 CSS with `D1500` (spindle max 1500 rpm), so both need working encoder feedback.
- With manual tool change it outputs `T1 M6` (plus G43 only if the tool is flagged as manual change).
