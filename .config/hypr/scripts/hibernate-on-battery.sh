#!/bin/sh
[ "$(cat /sys/class/power_supply/ADP0/online)" = "1" ] && exit 0
systemctl hibernate
