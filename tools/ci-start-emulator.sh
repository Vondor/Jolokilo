#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Starts an Android emulator without a window on a GitHub Actions runner and
# waits until Android runs:
#
#   sh tools/ci-start-emulator.sh "system-images;android-36;google_apis;x86_64" 4096
#
# The second value is the memory in MB. Android 7 hangs while starting with
# 4096 and starts in 15 seconds with 2048 (tried 2026-12-29).
#
# A third value, for example 100M, is the size of a memory card. Without it the
# phone has none.
#
# Uses only the Android SDK the runner already has (ANDROID_HOME).

set -eu

image=$1
memory=$2
card=${3:-}
sdk="$ANDROID_HOME/cmdline-tools/latest/bin"
log="$RUNNER_TEMP/emulator.log"

yes | "$sdk/sdkmanager" --licenses > /dev/null || true
"$sdk/sdkmanager" --install platform-tools emulator "$image" > /dev/null
echo "$ANDROID_HOME/platform-tools" >> "$GITHUB_PATH"

# Lets the runner's user use hardware acceleration.
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' |
    sudo tee /etc/udev/rules.d/99-kvm.rules > /dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --name-match=kvm

ANDROID_AVD_HOME="$RUNNER_TEMP/avd"
export ANDROID_AVD_HOME
mkdir -p "$ANDROID_AVD_HOME"
echo no | "$sdk/avdmanager" create avd --force -n ci -k "$image" -d pixel_6 \
    ${card:+--sdcard "$card"}
nohup "$ANDROID_HOME/emulator/emulator" -avd ci -no-window -no-audio -no-boot-anim \
    -no-snapshot -gpu swiftshader_indirect -memory "$memory" > "$log" 2>&1 &

adb="$ANDROID_HOME/platform-tools/adb"
started=$(date +%s)
until [ "$(timeout 10 "$adb" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ]; do
    if [ $(($(date +%s) - started)) -gt 300 ]; then
        echo "Android did not start within 5 minutes. What is known:"
        "$adb" devices -l
        timeout 20 "$adb" shell getprop | grep -E 'boot|svc|gles|qemu' || true
        timeout 20 "$adb" logcat -d -t 150 || true
        tail -n 60 "$log"
        exit 1
    fi
    sleep 5
done
echo "Android started after $(($(date +%s) - started)) s"
"$adb" shell input keyevent 82 # unlocks the screen
"$adb" shell getprop ro.build.fingerprint
