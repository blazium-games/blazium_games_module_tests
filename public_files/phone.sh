# Starts Android in the emulator with a small screen. It knows only the stand-in on this computer.
set -x; API=36
sudo sysctl -w net.ipv4.ip_unprivileged_port_start=443
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm.rules > /dev/null; sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
export ANDROID_AVD_HOME=$PWD/avd; mkdir -p avd shots; TOOLS=$(ls -d $ANDROID_HOME/cmdline-tools/*/bin | head -1); export PATH=$TOOLS:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH
IMAGE="system-images;android-$API;google_apis;x86_64"
sdkmanager emulator "$IMAGE" < /dev/null > sdk.txt 2>&1 || tail -3 sdk.txt; echo no | avdmanager create avd -n p -k "$IMAGE" -d pixel_6 | tail -1
# A phone has no keys. With them the engine leaves the keyboard on the screen away.
sed -i '/^hw.keyboard *=/d' avd/p.avd/config.ini; echo 'hw.keyboard=no' >> avd/p.avd/config.ini
adb start-server
emulator -avd p -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 4096 > shots/emulator.log 2>&1 &
timeout 300 adb wait-for-device || { tail -20 shots/emulator.log; exit 1; }
for i in $(seq 150); do [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] && break; sleep 4; done
adb root; sleep 5; timeout 60 adb wait-for-device; adb shell setenforce 0
adb shell settings put secure immersive_mode_confirmations confirmed; adb shell settings put global hide_error_dialogs 1; adb shell settings put secure show_ime_with_hard_keyboard 1
printf '127.0.0.1 localhost\n::1 ip6-localhost\n10.0.2.2 api.blazium.online\n' > hosts; adb push hosts /data/local/tmp/hosts; adb shell chmod 644 /data/local/tmp/hosts; adb shell mount -o bind /data/local/tmp/hosts /system/etc/hosts
for i in $(seq 30); do adb shell ping -c 1 -W 2 api.blazium.online 2>&1 | grep -q "PING.*10.0.2.2" && break; sleep 3; done
adb shell ping -c 1 -W 2 api.blazium.online | head -1 | grep -q 10.0.2.2 || { echo "the address is not the stand-in"; exit 1; }
adb shell wm size 390x844; adb shell wm density 160; sleep 5; adb shell getprop ro.build.version.release
# The emulator has a key device all the same. It goes away with its file.
for i in $(seq 0 20); do adb shell "getevent -lp /dev/input/event$i 2> /dev/null" | grep -qw KEY_Q && adb shell "getevent -lp /dev/input/event$i | grep name; rm /dev/input/event$i"; done; sleep 4
adb shell am get-config | head -1; adb shell am get-config | grep -q nokeys || adb shell dumpsys input | grep -E '^ *(-?[0-9]+: |Classes|KeyboardType)' | head -60
adb install -r games/game.apk
python3 -u public_files/phone.py games
