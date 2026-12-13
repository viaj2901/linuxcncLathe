#!/bin/bash
# Runs the EC500 guard logic test. LinuxCNC must NOT be running.
if pgrep -f "^/bin/bash /usr/bin/linuxcnc" >/dev/null || pgrep -x rtapi_app >/dev/null; then echo "ABORT: LinuxCNC or rtapi_app is running"; exit 1; fi
cd /tmp/p0019/test
H="halcmd"
w() { sleep 0.05; }
st() { printf "%-34s lost=%s enable-ok=%s unhome=%s\n" "$1" "$($H gets ec500-lost)" "$($H gets ec500-enable-ok)" "$($H gets ec500-unhome)"; }
halrun -U >/dev/null 2>&1
/usr/lib/linuxcnc/realtime start >/tmp/p0019/test/halrun.log 2>&1; halcmd -f guard-test.hal >>/tmp/p0019/test/halrun.log 2>&1 || { echo LOAD FAILED; cat /tmp/p0019/test/halrun.log; halrun -U; exit 1; }
sleep 0.5
$H sets j0pos-fb 10.0; $H sets j1pos-fb -50.0
$H sets ec500-x-homed 1; $H sets ec500-z-homed 1; $H sets ec500-motion-on 1
$H sets user-enable-out 1; $H sets remora-status 1; w
st "T1 normal (exp 0 1 0)"
$H sets user-enable-out 0; w; $H sets remora-status 0; w
st "T2 normal E-stop (exp 0 0 0)"
$H sets user-enable-out 1; w; $H sets remora-status 1; w
st "T2 restored (exp 0 1 0)"
$H sets remora-status 0; w
st "T3 link lost, motion on (exp 1 0 0)"
$H sets remora-status 1; w
st "T3 status back, still latched (1 0 0)"
$H sets ec500-motion-on 0; w
st "T3 motion off (exp 1 0 1)"
$H sets ec500-x-homed 0; w
st "T3 X unhomed only (exp 1 0 1)"
$H sets ec500-z-homed 0; w
st "T3 both unhomed (exp 0 1 0)"
$H sets ec500-x-homed 1; $H sets ec500-z-homed 1; $H sets ec500-motion-on 1; w
st "T3 re-homed (exp 0 1 0)"
$H sets j0pos-fb 10.03; w
st "T4 X step 0.03 mm (exp 0 1 0)"
$H sets j0pos-fb 11.5; w
st "T4 X step 1.47 mm (exp 0 1 0)"
$H sets j0pos-fb -6.03; w
st "T5 X jump -17.53 mm (exp 1 0 0)"
$H sets ec500-motion-on 0; w; $H sets ec500-x-homed 0; $H sets ec500-z-homed 0; w
st "T5 cleared (exp 0 1 0)"
$H sets j1pos-fb -35.37; w
st "T6 Z jump while unhomed (exp 0 1 0)"
$H sets ec500-x-homed 1; $H sets ec500-z-homed 1; $H sets ec500-motion-on 1; w
$H sets j1pos-fb -50.0; w
st "T7 Z jump +14.63 homed (exp 1 0 0)"
$H sets ec500-motion-on 0; w; $H sets ec500-x-homed 0; $H sets ec500-z-homed 0; w
st "T7 cleared (exp 0 1 0)"
$H show pin ec500-link-msg | tail -n +2
$H show funct | grep -c ec500
halrun -U >/dev/null 2>&1
echo "--- halrun log:"; cat /tmp/p0019/test/halrun.log
