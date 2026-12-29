#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Starts an Android emulator without a window on a GitHub Actions runner and
# waits until Android runs:
#
#   sh tools/ci-start-emulator.sh "system-images;android-36;google_apis;x86_64"
#
# Uses only the Android SDK the runner already has (ANDROID_HOME).

set -eu

image=$1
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
echo no | "$sdk/avdmanager" create avd --force -n ci -k "$image" -d pixel_6
nohup "$ANDROID_HOME/emulator/emulator" -avd ci -no-window -no-audio -no-boot-anim \
    -no-snapshot -gpu swiftshader_indirect -memory 4096 > "$log" 2>&1 &

adb="$ANDROID_HOME/platform-tools/adb"
tries=0
until [ "$(timeout 10 "$adb" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ]; do
    tries=$((tries + 1))
    if [ "$tries" -gt 120 ]; then
        echo "Android did not start in time. The end of the emulator's log:"
        tail -n 60 "$log"
        exit 1
    fi
    sleep 5
done
"$adb" shell input keyevent 82 # unlocks the screen
"$adb" shell getprop ro.build.fingerprint
