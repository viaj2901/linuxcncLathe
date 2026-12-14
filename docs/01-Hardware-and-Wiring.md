# 01: Hardware and wiring (as-is)

Diagrams: [diagrams/Lathe-Wiring.drawio](diagrams/Lathe-Wiring.drawio).
Legend used in the tables below: ✅ confirmed by the owner, ⚠ to verify, ❓ unknown.

## 1. Component list

| Ref | Component | Key data | Source |
|---|---|---|---|
| PC | Raspberry Pi 5 | Raspberry Pi OS Bookworm, RT kernel 6.6.32-v8-16k, `isolcpus=2,3` | HowToInstallLinuxCNC.docx, cmdline.txt |
| CTRL | Digital Dream EC500 (NXP i.MX RT1052) | Remora RT1052 firmware, Ethernet, 16 opto inputs, 16 outputs, 6 step/dir channels | Remora EC500.docx |
| DRV-X, DRV-Z | Geckodrive G214 (**X replaced by the spare on 2026-12-13**: the original X drive lost steps and overheated the motor, F-28; T1 12 o'clock and T2 ≈ 50 % on both) | 18–80 VDC, 7 A max; DIP 1-off 2-off 3-off 4-on 5-off 6-on **7-off** 8-off 9-on 10-on = **256 µstep, 2.1 A** ✅ (changed 2026-12-11; was 7-on = 3.0 A) | 7.4-Datasheet/G214-Manual.pdf ¹ |
| MOT-X, MOT-Z | SOC Robotics SM3016 | NEMA23, 1.8°, 3.0 A/phase, 1.0 Ω, 1.6 mH, 13.5 kg·cm, 6 leads | 7.4-Datasheet/SM3016 Stepper Datasheet.pdf |
| LS-X, LS-Z | AUCHTE TL-W3 | Inductive, NPN, **NC**, 3 mm, 3-wire, 24 V ✅ | owner |
| ENC | Omron E6B2-CWZ6C | 20 P/R, A/B/Z, NPN open collector, 5–24 V; mounted directly on spindle (1:1) ✅ | owner |
| SPD-DRV | ST EVLDRIVE101-HPD | STDRIVE101 + STM32G071KB, custom MCSDK 6.3 FOC firmware, Hall sensors | 7.3.6-BLDCFirmware |
| SPD-MOT | QW86F4H03L30750 BLDC | 750 W, 48 V, 3000 rpm, 2.4 Nm, 8 poles, star, Hall 120°, Rs 0.4 Ω | BLDC Motor QW86F4H03L30750.docx |
| PWR | Power / shunt board "OverVoltageShuntRegulator" (EasyEDA, rev 2024-11-29) | Fed from the 48 V bus. 2 × LM2576HV bucks (+24 V, +5 V) and 2 × shunt channels (TLV9351 + LM4040 10 V + IPP110N20N3, external load resistors RES1/RES2), trip 48.3 V per schematic ⚠ (**schematic not up to date**) | 7.1-Electronic/OverVoltageShuntRegulator/SCH_Schematic1_2026-12-11.pdf |
| PSU-48 | 48 V PSU | Steppers + spindle drive ✅; model/rating ❓ | owner |
| (24 V) | 24 V rail = power board LM2576HV buck | EC500 supply ✅, switches + encoder ⚠ (assumed same rail) | owner, schematic |
| MPG | NVMPG pendant | On the EC500 MPG port, `nvmpg` HAL component | lathe-remora-nv-mpg.hal |
| E-STOP | None | **No physical E-stop** ✅ (see finding F-04) | owner |

¹ The PDF supplied as the G214 manual is titled "GR214V manual", which is the current revision of the drive. The pin numbers below follow that document. Check them against the labels on your drive.

## 2. Mechanics and axis scale

| | X | Z | Formula |
|---|---|---|---|
| Motor | 1.8° (200 full steps/rev) | 1.8° | |
| Microstep | 256 | 256 | G214 DIP |
| Motor pulley / screw pulley | 20 T / 44 T | 20 T / 40 T | |
| Lead screw | **10 TPI = 2.540 mm/rev** (10 crests = 25.40 mm) | **11 TPI = 2.3091 mm/rev** (10 crests = 23.09 mm) | Measured 2026-12-12 (F-26). Stepper.xlsx still has 2.528 / 2.32 |
| **SCALE** | **44 346.5 step/mm** (was 44 557) | **44 346.5 step/mm** (INI: −44346.5, sign = direction; was −44138) | 200 × 256 × (screw T / motor T) / lead; patch 0004 |
| Steps/s at 11 mm/s (INI max) | 490 127 | 485 517 | SCALE × v |
| Remora DMA stepgen max (1 µs + 1 µs) | 500 000 | 500 000 | see §5 |
| Motor speed at 11 mm/s | 574 rpm | 569 rpm | |
| Travel (soft limits) | −120 … 0 mm | −300 … 0 mm | INI |
| Direction | X+ = away from spindle centreline ✅ | Z+ = away from chuck ✅ | owner |

Spindle: BLDC pulley 24 T → spindle pulley 48 T (2:1 reduction) ✅. Motor 3000 rpm max, so the spindle maximum is 1500 rpm. The encoder is on the spindle, 1:1 ✅.

## 3. Connections

### 3.1 Raspberry Pi ↔ EC500 (Ethernet)

| From | To | Details | Status |
|---|---|---|---|
| Pi eth0, 10.10.10.11 | EC500 Ethernet, 10.10.10.10 | Direct cable. UDP, Remora protocol (`remora-eth-3.0`), 1 kHz servo thread | IP of Pi ✅, EC500 ⚠ (Remora default) |
| Pi wlan0, 192.168.3.54 | Home LAN | SSH `john@192.168.3.54`. The wired connection is set to "use only for resources on its network" | ✅ |

### 3.2 EC500 → G214 (step/dir), both axes

LinuxCNC joint 0 (X) uses Remora stepgen 0 = EC500 **X** connector. LinuxCNC joint 1 (Z) uses Remora stepgen 1 = EC500 **Y** connector ✅.

| EC500 | i.MX pin | → G214 | Status |
|---|---|---|---|
| XP+ | P1_22 (joint 0 step) | X: CN2-2 STEP | ✅ |
| XD+ | P1_17 (joint 0 dir) | X: CN2-3 DIR | ✅ |
| XP-, XD- | – | "GND" (power board GND = 48 V 0 V) | ⚠ is XP- an EC500 output? |
| YP+ | P1_24 (joint 1 step) | Z: CN2-2 STEP | ✅ |
| YD+ | P1_31 (joint 1 dir) | Z: CN2-3 DIR | ✅ |
| YP-, YD- | – | "GND" | ⚠ |
| – | – | CN2-4 +5 V opto common ← **power board +5 V** (shared X/Z) | ✅ level ⚠ (see §3.7) |
| – | – | CN2-5 ENABLE, CN2-6 RESET, CN2-7 FAULT, CN2-8 FULL STEP | not connected ✅ |

G214 signal-input behaviour (from the manual): the inputs are opto-isolated. CN2-4 is the common anode (+5 V or +3.3 V). STEP or DIR pulled LOW lights the opto LED, and stepping happens on the **rising edge** of STEP. The minimum high and low times are 200 ns each, the maximum rate is 2.5 MHz, and DIR needs 0 ns setup and 500 ns hold. The input current is about 5 mA at 5 V.

### 3.3 G214 → SM3016 and power

| G214 CN1 | Signal | Connected to | Status |
|---|---|---|---|
| 1 | Standby current set | open (trimpot used) | ⚠ |
| 2 | Current set (ext. resistor) | open (DIP used) | ⚠ |
| 3 | Power GND | 48 V PSU 0 V | ✅ |
| 4 | V+ | 48 V PSU + | ✅ |
| 5 / 6 | Phase /B, B | SM3016 winding B | ❓ colours |
| 7 / 8 | Phase /A, A | SM3016 winding A | ❓ colours |

The SM3016 is a 6-lead motor, and its datasheet rating (3.0 A, 1.0 Ω, 1.6 mH) is per *half* winding. The owner believes it is wired **full coil** (series: 2.0 Ω, ≈ 6.4 mH). The correct current for that is 3.0 / √2 ≈ **2.1 A**. The G214 was set to 2.1 A on 2026-12-11 (F-13). Still to confirm: the phase resistance at the drive (T-00.4: ≈ 2 Ω = full coil, ≈ 1 Ω = half coil) and that both drives were changed.

Supply check: Geckodrive's rule is V ≈ 32 × √L(mH) = 32 × √1.6 ≈ 40 V. 48 V is acceptable (drive max 80 V); the motors may run warmer.

### 3.4 Home and limit switches (EC500 inputs)

| Sensor | Wire | → | Remora | HAL | Status |
|---|---|---|---|---|---|
| TL-W3 X | Brown | +24 V | | | ✅ |
| | Blue | 0 V | | | ✅ |
| | Black (out) | EC500 **IN10** | P3_20, data bit 13, Invert = False | `remora.input.13` → net `both-home-x` | ✅ |
| TL-W3 Z | Black (out) | EC500 **IN11** | P4_00, data bit 14, Invert = False | `remora.input.14` → net `both-home-z` | ✅ |

Observed behaviour ✅: with the sensor *not* triggered, the EC500 input LED is ON and the HAL pin is FALSE (pyVCP LED red). With the sensor triggered, the HAL pin is TRUE. This polarity is correct for LinuxCNC. Because the sensor is NC, a broken wire also reads as "triggered", which is fail-safe.

Physical position: the switches sit at the **+** end of each axis (homing searches toward +). See finding F-05: HAL wires them to the *negative* limit input.

### 3.5 Spindle encoder (EC500 inputs)

| E6B2 wire (Omron standard colours) | → EC500 | Remora | Status |
|---|---|---|---|
| Brown, +V | +24 V | | ✅ |
| Blue, 0 V | 0 V | | ✅ |
| Black, phase A | **IN02** | P4_13 (QDC ChA) | ✅ |
| White, phase B | **IN03** | P4_14 (QDC ChB) | ✅ |
| Orange, phase Z | **IN01** | P3_25 (QDC index) | ✅ |
| Shield | ? | | ❓ |

There are no pull-ups ✅. None are needed: the NPN output sinks the EC500 opto input directly. Signal rate at 1500 rpm × 20 P/R is 500 Hz per channel, well under the ≈ 2.5 kHz where the EC500 input optos start distorting (LinuxCNC forum).

### 3.6 Spindle drive

| From | To | Details | Status |
|---|---|---|---|
| Pi USB | FTDI US232R (USB → RS-232) | `/dev/ttyUSB0`, 115200 8N1, no flow control | ✅ |
| US232R TXD / RXD / GND | RS-232 → 3.3 V level converter | RS-232 levels | ✅ (converter model ❓) |
| Converter TX / RX / GND | EVLDRIVE101 UART RX (PB7) / TX (PB6) / GND | ST ASPEP + MCP protocol, 3.3 V logic | ✅ |
| EVLDRIVE out 1 / 2 / 3 | Motor Green / Yellow / Blue | from 7.1-Electronic/Pinout.txt | ✅ |
| EVLDRIVE Hall H1 / H2 / H3 | PA15 / PB3 / PC6 | Motor Hall, open collector, 120° | colours ❓ |
| EVLDRIVE VBUS | 48 V PSU + shunt regulator | | ✅ |
| EC500 OT05 (`remora.output.04`) | Spindle-drive cooling fan ✅ | LinuxCNC turns OT05 on above 30 °C drive temperature | fan voltage/current and whether OT05 drives it directly ❓ |

PCB modifications on the EVLDRIVE101 (PcbModification.txt): C4 changed from 1 nF to 10 nF; C38, C39 and C40 (not fitted originally) are now 100 pF.

### 3.7 Power

| Supply | Feeds | Status |
|---|---|---|
| 48 V PSU | G214 X, G214 Z, EVLDRIVE101-HPD, power/shunt board (VCC). **Measured 47.89 V** (2026-12-11) | ✅ |
| Power board +24 V (LM2576HV, R3 18.7 kΩ / R4 1 kΩ → 1.23 × 19.7 = 24.2 V) | EC500 ✅, TL-W3 ×2 + E6B2 ⚠ | ✅ |
| Power board +5 V (LM2576HV) | G214 X + Z CN2-4 opto common, LED drivers. **Measured 5.046 V** (2026-12-11) | ✅ |
| Pi 5 | 5 V / 5 A USB-C supply (assumed) | ❓ |
| Mains switch, fuses, E-stop contactor | – | ❓ / none |

**Power board details** (from SCH_Schematic1_2026-12-11.pdf; the values were read from the PDF text, not from a rendered drawing):

- LM2576HV-ADJ output = 1.23 V × (1 + Rtop / Rbottom).
  - The 24 V buck (U8, R3 18.7 kΩ / R4 1 kΩ) gives 24.2 V ✅.
  - The 5 V buck (U11) shows R5 = R6 = 1 kΩ in the PDF (which would give 2.46 V). The rail **measures 5.046 V**, so the board differs from the schematic (F-20 closed). Because of that, the shunt values below must be confirmed on the board itself.
- Shunt channels (×2):
  - Trip per schematic = V_ref × (R8 + R9) / R9 = 10 V × 48.3 / 10 = **48.3 V** (LM4040D ±1 %, so 47.8–48.8 V). The bus measures 47.89 V, only 0.4 V below the nominal trip and inside the tolerance band (F-09). Measure the real trip (T-01.4).
  - The LM4040 is biased from +24 V through 14 kΩ (1 mA).
  - LED indicators are driven through BSS138s.
- Grounds: the bucks share the 48 V 0 V. The EC500, the G214 opto common (+5 V) and XP-/XD- are therefore all referenced to the motor-power ground, so the G214 opto isolation is bypassed. This works, but keep the 48 V return wiring short and star-grounded.

## 4. EC500 / Remora I/O map (used pins only)

| Remora data bit | EC500 label | i.MX pin | HAL pin | Use |
|---|---|---|---|---|
| in 4 | IN01 | P3_25 | `remora.input.04` | Encoder Z (also QDC index, data bit 4) |
| in 5 | IN02 | P4_13 | `remora.input.05` | Encoder A (also QDC ChA) |
| in 6 | IN03 | P4_14 | `remora.input.06` | Encoder B (also QDC ChB) |
| in 13 | IN10 | P3_20 | `remora.input.13` | X home + limit |
| in 14 | IN11 | P4_00 | `remora.input.14` | Z home + limit |
| in 20 / 21 | WHA / WHB | P3_16 / P3_17 | `remora.input.20/21` | MPG hand-wheel A/B |
| out 4 | OT05 | P4_06 | `remora.output.04` | Spindle drive fan |
| PV 0 | QDC | – | `remora.PV.0` | Spindle encoder count → `encoder.3` |
| stepgen 0 | X | P1_22 / P1_17 | `remora.joint.0.*` | X axis |
| stepgen 1 | Y | P1_24 / P1_31 | `remora.joint.1.*` | Z axis |
| – | EP | P4_16 | `remora.input.30` | Unused (candidate for E-stop) |

The remaining inputs (FHA, FHB, SRO, SRJ, IN04–IN09, IN12–IN16, XIN… X10IN, TX/RX, INDEX) and outputs (OT01–OT16 except OT05) are declared in the JSON but not used in HAL.

## 5. Step-generation timing (Remora DMA stepgen)

These figures come from the Remora-RT1052-cpp source (`DMAstepgen.cpp`, `dma.cpp`, `configuration.h`):

- One DMA slot = 1 µs (the PIT runs at 2 × `DMA_FREQ` = 1 MHz).
- `Step Length` and `Step Space` are counted in slots. The current file uses 1 / 1, giving a 1 µs pulse and a 500 kHz maximum per axis. Above that, the firmware silently clamps the rate, and the feedback follows the steps actually generated, so a LinuxCNC following error is raised instead of steps being lost silently.
- `Dir Hold` / `Dir Setup` are not set in the JSON, so they default to 1 µs each. That is above the drive's 500 ns hold time ✅.
- The HAL loads `remora-eth-3.0 PRU_base_freq=500000`, so the component also clamps at 500 kHz.
- ⚠ The git-committed version of the JSON has Step Length/Space = 5, giving 100 kHz, which is 2.2 mm/s at 1/256. Which version is flashed on the board is not known. Re-upload the file to be sure (test T-02).
