#!/bin/sh
# Runs on the camera's Linux side (started by autoexec.ash from the RTOS).
# Joins the WiFi network named in ipcam.conf on the card as a client. The RTSP server is already
# running. Nothing is written to flash, and the firmware's configuration in /pref is left alone:
# the firmware's own scripts are run on a configuration kept in /tmp.
#
# Firmware V0.2.5 (2023.04.21) only. The memory addresses below are checked before use.
#
# ipcam.conf:
#   ESSID=network name        PASSWORD=its password
#   ESSID2=fallback network   (optional, same password; used when the first one cannot be joined)
#   TELNET=no                 (optional; stops the telnet server, which has a root login without password)
#   WEB=yes                   (optional; leaves the camera's web server running - it shows the whole
#                              card, including ipcam.conf with the WiFi password, at http://ADDRESS/DCIM/)
#   DIAG=yes                  (optional; saves the kernel log and the WiFi state to the card and
#                              leaves web server and telnet running)
SD=/tmp/SD0
LOG=$SD/ipcam.log
S=/usr/local/share/script
[ -e /tmp/ipcam.started ] && exit 0
touch /tmp/ipcam.started

# Auto power-off. The menu setting is not kept when power is cut (no battery), so after every start
# the camera is back at 3 minutes. The RTOS timer counts idle seconds in the word at 0x42544bc;
# as long as this loop keeps setting it to zero, the camera stays on. The addresses are valid for
# firmware V0.2.5 only, hence the check of two code words of the timer handler.
fw_ok() {
	[ "`devmem 0x89b68 32 2>/dev/null`" = "0xE3500002" ] && [ "`devmem 0x89b6c 32 2>/dev/null`" = "0x089DA818" ]
}
stay_on() {
	fw_ok || return
	while true; do
		devmem 0x42544bc 32 0
		sleep 20
	done
}
stay_on &

# With DIAG=yes only: whenever the RTOS writes to its log (ring buffer at 0x4011c4c, length 0x40000,
# write position in the word at 0x18e0580), the buffer is saved to the card. An idle RTOS writes
# nothing, so this happens only on events, for example when a shutdown starts. In the saved file
# the buffer begins at offset 0xc4c.
rtoslog() {
	fw_ok || return
	last=""
	while true; do
		h=`devmem 0x18e0580 32 2>/dev/null`
		if [ "$h" != "$last" ]; then
			last="$h"
			echo "`cat /proc/uptime` head $h" >> $SD/ipcam_rtos.txt
			dd if=/dev/mem of=$SD/ipcam_rtos.bin bs=4096 skip=16401 count=65 2>/dev/null
			sync
		fi
		sleep 1
	done
}

val() { grep "^$1=" $SD/ipcam.conf | head -n 1 | cut -d= -f2- | tr -d '\r'; }
has_ip() { ifconfig wlan0 2>/dev/null | grep -q 'inet addr'; }

# joins network $1; returns 0 when the camera got an address
join() {
	killall wpa_supplicant udhcpc 2>/dev/null
	# an old address would stay on the interface and make it look connected
	ifconfig wlan0 0.0.0.0 2>/dev/null
	grep -v -E '^(WIFI_MODE|ESSID|PASSWORD|STA_SKIP_SCAN)=' $S/wifi.conf > /tmp/ipcam_wifi.conf
	echo "WIFI_MODE=sta" >> /tmp/ipcam_wifi.conf
	echo "STA_SKIP_SCAN=no" >> /tmp/ipcam_wifi.conf
	echo "ESSID=$1" >> /tmp/ipcam_wifi.conf
	grep '^PASSWORD=' $SD/ipcam.conf | head -n 1 | tr -d '\r' >> /tmp/ipcam_wifi.conf
	# The firmware's script tells the RTOS "network ready" once it has an address. WiFi is off in
	# the camera's menu, and the RTOS contains code that stops WiFi again in that state. Whether it
	# would really do so was not confirmed; the report is not needed, so it is not sent.
	sed 's#/usr/bin/SendToRTOS net_ready 1#echo "(net_ready is not sent to the RTOS)"#' $S/sta_start.sh > /tmp/ipcam_sta_start.sh
	sed -e 's#/pref/wifi.conf#/tmp/ipcam_wifi.conf#g' -e 's#/usr/local/share/script/sta_start.sh#sh /tmp/ipcam_sta_start.sh#' $S/wifi_start.sh > /tmp/ipcam_wifi_start.sh
	if [ "`val DIAG`" = "yes" ]; then
		# DIAG=yes: load the driver so that it prints errors (details of a chip firmware crash)
		sed 's/dhd_msg_level=0x00/dhd_msg_level=0x01/' $S/load.sh > /tmp/ipcam_load.sh
		sed -i 's#/usr/local/share/script/load.sh#sh /tmp/ipcam_load.sh#' /tmp/ipcam_wifi_start.sh
	fi
	# the firmware's script prints the generated wpa_supplicant.conf; keep the password out of the log
	sh /tmp/ipcam_wifi_start.sh 2>&1 | grep -v -i -E 'psk=|wep_key|PASSWORD'
	# the driver did not find the chip: do not wait for an address, let the caller try again
	if ! ifconfig wlan0 > /dev/null 2>&1; then echo "== no wlan0 interface"; return 1; fi
	n=0
	while [ $n -lt 20 ]; do
		has_ip && break
		n=$(($n + 1))
		sleep 2
	done
	# WiFi power save (PM 2) gives response times of seconds; switch it off
	wl PM 0 2>/dev/null
	has_ip
}

main() {
	echo "== ipcam.sh start, uptime: `cat /proc/uptime`"
	if [ ! -e $SD/ipcam.conf ]; then echo "ipcam.conf is missing"; return 1; fi
	E1=`val ESSID`
	E2=`val ESSID2`
	CUR="$E1"
	echo "== sdio: `ls /sys/bus/sdio/devices 2>/dev/null`"
	if join "$E1"; then
		echo "== joined the first network"
	elif [ -n "$E2" ] && join "$E2"; then
		CUR="$E2"
		echo "== joined the fallback network"
	else
		echo "== NOT CONNECTED"
	fi
	echo "== result, uptime: `cat /proc/uptime`"
	ifconfig wlan0 2>&1
	ps 2>&1 | grep -E 'wpa_supplicant|udhcpc|RTSP|telnetd' | grep -v grep
	if [ "`val DIAG`" != "yes" ]; then
		if [ "`val TELNET`" = "no" ]; then killall telnetd 2>/dev/null; echo "telnet stopped"; fi
		if [ "`val WEB`" != "yes" ]; then killall cherokee cherokee-worker 2>/dev/null; echo "web server stopped"; fi
	fi
	echo "== start finished"
}

# Does the chip answer the driver? Careful: when it does not, "wl" prints its error to standard
# output, not to standard error - so check that the answer really is a power-save mode number.
chip_alive() {
	case "`wl PM 2>/dev/null`" in
		0|1|2) return 0 ;;
	esac
	return 1
}
# (The file /tmp/ipcam.test_dead exists only to test the recovery: "touch" it and the script
# behaves as if the chip had crashed.)
chip_ok() {
	[ -e /tmp/ipcam.test_dead ] && return 1
	chip_alive
}

# The WiFi chip's firmware crashes now and then (kernel log: "FIRMWARE HALTED", "Dongle trap",
# "chip crash eventing"); after that the chip does not answer the driver. What real crashes and
# tests showed:
#  - after a real crash the chip is not usable after the FIRST new firmware download (the driver
#    finds it, but "failed to sync with dongle", commands time out, no network is found); the
#    SECOND download brings it back;
#  - between removing and loading the driver the controller is made to detect the SDIO card again
#    (/proc/ambarella/mmc_fixed_cd, as the firmware's script does when WiFi is switched on).
#    Whether this step is needed was not separated from the point above;
#  - on a healthy chip a reload sometimes fails at the probe (error -110) and the next one works;
#    the pattern is not understood. So the chip is asked after every reload, and a chip that
#    answers is not reset again.
# Procedure: repeat reset + load until the chip answers (4 times at most), and only then join.
chip_reset() {
	ifconfig wlan0 down 2>&1
	$S/unload.sh 2>&1
	M=`grep mmc /proc/ambarella/mmc_fixed_cd | awk '{print $1}' | cut -c 4 | tail -n 1`
	# "pull" the card and wait until it is really gone; then "insert" it and wait until it shows up.
	# Without these waits the driver was loaded before the chip had been found, and the attempt failed.
	echo "$M 0" > /proc/ambarella/mmc_fixed_cd
	n=0
	while [ -n "`ls /sys/bus/sdio/devices 2>/dev/null`" ] && [ $n -lt 10 ]; do
		n=$(($n + 1))
		sleep 1
	done
	echo "$M 1" > /proc/ambarella/mmc_fixed_cd
	n=0
	while [ -z "`ls /sys/bus/sdio/devices 2>/dev/null`" ] && [ $n -lt 20 ]; do
		n=$(($n + 1))
		sleep 1
	done
	sleep 1
	echo "== `cat /proc/uptime` chip reset, sdio: `ls /sys/bus/sdio/devices 2>/dev/null | tr '\n' ' '`"
}

# loads the driver and the chip firmware with the same script that join uses
chip_load() {
	if [ -e /tmp/ipcam_load.sh ]; then sh /tmp/ipcam_load.sh sta 2>&1; else $S/load.sh sta 2>&1; fi
	n=0
	while ! ifconfig wlan0 > /dev/null 2>&1 && [ $n -lt 3 ]; do
		n=$(($n + 1))
		sleep 1
	done
	sleep 1
	ifconfig wlan0 up 2>&1
}

FORCE=0
recover() {
	echo "== `cat /proc/uptime` WiFi recovery, attempt $1"
	killall wpa_supplicant udhcpc 2>/dev/null
	ifconfig wlan0 0.0.0.0 2>/dev/null
	# FORCE=1: last time the chip answered but joining failed - reset it as well, to be safe
	if [ "$FORCE" = "1" ] || ! chip_ok; then
		rm -f /tmp/ipcam.test_dead
		k=0
		while [ $k -lt 4 ]; do
			k=$(($k + 1))
			chip_reset
			chip_load
			if chip_alive; then echo "== `cat /proc/uptime` chip answers after load $k"; break; fi
			echo "== `cat /proc/uptime` chip does not answer after load $k"
		done
	fi
	if join "$CUR"; then FORCE=0; echo "== `cat /proc/uptime` recovered"; return 0; fi
	FORCE=1
	echo "== `cat /proc/uptime` recovery failed"
	return 1
}

# Watches the connection: power save comes back after every new association with the access point;
# when WiFi goes down, it is brought back.
keep() {
	DIAG=`val DIAG`
	[ "$DIAG" = "yes" ] && rtoslog &
	bad=0
	n=0
	while true; do
		sleep 5
		n=$(($n + 1))
		if [ "$DIAG" = "yes" ] && [ $(($n % 3)) -eq 0 ]; then
			dmesg -c >> $SD/ipcam_dmesg.log
			echo "`cat /proc/uptime` PM=`wl PM 2>&1` rssi=`wl rssi 2>&1` rate=`wl rate 2>&1` ip=`ifconfig wlan0 2>/dev/null | grep -c 'inet addr'` apo=`devmem 0x42544b4 32`/`devmem 0x42544b8 32`/`devmem 0x42544bc 32`" >> $SD/ipcam_mon.log
		fi
		if chip_ok; then
			if ps | grep -v grep | grep -q wpa_supplicant; then
				bad=0
				[ "`wl PM 2>/dev/null`" = "0" ] || wl PM 0 2>/dev/null
				continue
			fi
			# the chip is alive, only wpa_supplicant is not running: wait for a second confirmation
			bad=$(($bad + 1))
			echo "== `cat /proc/uptime` wpa_supplicant is not running ($bad)" >> $LOG
			[ $bad -lt 2 ] && continue
		else
			bad=$(($bad + 1))
			echo "== `cat /proc/uptime` WiFi chip does not answer ($bad)" >> $LOG
		fi
		[ "$DIAG" = "yes" ] && dmesg -c >> $SD/ipcam_dmesg.log
		recover $bad >> $LOG 2>&1
		[ "$DIAG" = "yes" ] && dmesg -c >> $SD/ipcam_dmesg.log
		# after five failed attempts try only once in about five minutes
		[ $bad -ge 6 ] && sleep 240
	done
}
# The log is written in appended pieces (>>) so that it survives a sudden power cut. A redirection
# held open for the whole run left an empty file on the card.
[ -e $LOG ] && mv -f $LOG $SD/ipcam.old.log
(main >> $LOG 2>&1 && keep > /dev/null 2>&1) &
