#!/bin/bash
# Build /tmp/p0019/test/guard-test.hal from ec500-link-guard.hal: external pins
# (motion, iocontrol, halui) are replaced by free signals that halcmd can set/read.
set -e
cd /tmp/p0019 && mkdir -p test
{
echo "loadrt threads name1=servo-thread period1=1000000"
echo "loadrt edge names=ec500-status-fall"
echo "loadrt not names=ec500-fb-jump,ec500-none-homed,ec500-motion-off"
echo "loadrt and2 names=ec500-loss-and,ec500-fb-ok,ec500-enable-and,ec500-unhome-and"
echo "loadrt or2 names=ec500-event,ec500-any-homed"
echo 'loadrt message names=spindle-link-msg,ec500-link-msg messages="Spindle drive link lost (no reply for 0.5 s) - machine switched off,EC500 link lost or position jump - X and Z un-homed - Home All before continuing"'
sed -e 's/\tjoint\.0\.homed\t/\t/; s/\tjoint\.1\.homed\t/\t/; s/\tmotion\.motion-enabled\t/\t/' \
    -e 's/=> iocontrol\.0\.emc-enable-in//; s/=> halui\.joint\.0\.unhome halui\.joint\.1\.unhome//' \
    ec500-link-guard.hal
echo "start"
} > test/guard-test.hal
grep -n "joint\.\|motion\.\|iocontrol\|halui" test/guard-test.hal | grep -v "^[0-9]*:#" || echo "no external pins left"
