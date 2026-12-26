#!/bin/bash
# Loads the NVIDIA driver into Home Assistant OS and makes the card usable for other apps.
set -Eeuo pipefail

DRIVER=$(cat /opt/nvidia/version)
# One driver build per kernel build and driver version
BUILT=/data/modules/$(uname -rv | sha256sum | cut -c1-12)-$DRIVER
GUARD=/data/loading
BUILD_LOG=/tmp/build.log

log() { echo "[$(date '+%F %T')] $*"; }
stop() { log "STOPPED. $*"; exit 1; }
fetch() {
    curl -fsSL --connect-timeout 15 --retry 8 --retry-all-errors "$@" ||
        stop "A download failed. Check the internet connection, then start this app again."
}
supervisor() { curl -fsS -m 300 --unix-socket "$SUPERVISOR_SOCKET" "http://supervisor$1" "${@:2}"; }
quiet() { "$@" >>"$BUILD_LOG" 2>&1 || { tail -n 20 "$BUILD_LOG"; stop "This step failed: $*"; }; }

# NVIDIA's own list tells which driver a card needs
check_card() {
    local file answer reason="There is no NVIDIA card in this box, or driver ${DRIVER%%.*} does not know it."
    for file in $(grep -lsx 0x10de /sys/bus/pci/devices/*/vendor || true); do
        answer=$(jq -r --arg id "$(cat "${file%vendor}device")" '
            first(.chips[] | select((.devid | ascii_downcase) == $id)) |
            if .legacybranch then "\(.name) needs the older driver \(.legacybranch), which this app does not have."
            elif .features | index("kernelopen") then "\(.name) is too new for this app. It is for Maxwell, Pascal and Volta cards."
            else "fits" end' /opt/nvidia/supported-gpus.json)
        if [ "$answer" = fits ]; then return; fi
        reason=${answer:-$reason}
    done
    stop "$reason"
}

check_box() {
    check_card
    [ "$(supervisor /addons/self/info | jq .data.protected)" = false ] ||
        stop "Turn off 'Protection mode' on the Info page of this app, then start it again."
    # The file is still there only if the box went down within an hour after loading the driver.
    # Then never load it by itself right after a boot, or the box could go down again and again.
    if [ -e "$GUARD" ] && [ "$(cut -d. -f1 /proc/uptime)" -lt 600 ]; then
        stop "The box went down soon after loading the driver last time (a crash or a power cut), so it stays off. To try again, start this app by hand, 10 minutes or more after the boot."
    fi
}

# The settings of a kernel, without the versions of the tools that built it
settings() { grep '^CONFIG_' | grep -vE '^CONFIG_(CC_VERSION_TEXT|GCC_VERSION|AS_VERSION|LD_VERSION)='; }

build_driver() {
    local version haos patches part file work=/tmp/build
    [ "$(df --output=avail -BG /data | tr -dc 0-9)" -ge 4 ] || stop "The build needs 4 GB of free disk space."
    version=$(uname -r | cut -d- -f1) # 6.18.58-haos -> 6.18.58
    haos=$(supervisor /info | jq -r .data.hassos)
    log "Home Assistant OS $haos needs its own driver build. This takes some minutes, once after each OS update."
    rm -rf "$work" "$BUILD_LOG"
    mkdir -p "$work/haos"
    cd "$work"

    # The running kernel, copied from its own partition. The partition is only read.
    for part in /dev/disk/by-partlabel/hassos-kernel*; do
        rm -rf image
        unsquashfs -q -n -d image "$part" >/dev/null 2>&1 || continue
        grep -qaF "$(uname -v)" image/bzImage && break
        rm -rf image
    done
    [ -e image/bzImage ] || stop "I cannot find the running kernel on the disk."

    log "Downloading the source of kernel $version"
    file=linux-$version.tar.xz
    fetch -O "https://cdn.kernel.org/pub/linux/kernel/v${version%%.*}.x/$file"
    fetch "https://cdn.kernel.org/pub/linux/kernel/v${version%%.*}.x/sha256sums.asc" | grep " $file\$" | sha256sum -c --quiet -
    tar -xf "$file"
    fetch -o haos.tar.gz "https://github.com/home-assistant/operating-system/archive/refs/tags/$haos.tar.gz"
    tar -xzf haos.tar.gz -C haos --strip-components=1
    patches=$work/haos/buildroot-external/patches/linux
    if [ -d "$patches/$version" ]; then patches=$patches/$version; fi

    log "Preparing the kernel source like Home Assistant does"
    cd "linux-$version"
    for file in "$patches"/*.patch; do quiet patch -p1 -i "$file"; done
    zcat /proc/config.gz >.config
    quiet make olddefconfig
    # With other settings the driver could load and then crash the box
    zcat /proc/config.gz | settings >settings-running
    settings <.config >settings-here
    diff settings-running settings-here ||
        stop "This Home Assistant OS was built with different tools. This app needs an update first."
    quiet nice make -j"$(nproc)" modules_prepare
    scripts/extract-vmlinux "$work/image/bzImage" >running-vmlinux
    python3 /opt/nvidia/symvers.py running-vmlinux >Module.symvers

    log "Building the driver"
    cp -r /opt/nvidia/kernel "$work/nvidia"
    cd "$work/nvidia"
    quiet nice make -j"$(nproc)" modules SYSSRC="$work/linux-$version" SYSOUT="$work/linux-$version" \
        NV_KERNEL_MODULES="nvidia nvidia-uvm" IGNORE_CC_MISMATCH=1

    rm -rf /data/modules
    mkdir -p /data/modules/new
    cp nvidia.ko nvidia-uvm.ko /data/modules/new/
    mv /data/modules/new "$BUILT"
    cd /
    rm -rf "$work"
    log "Driver built"
}

load_driver() {
    local loaded
    if loaded=$(cat /sys/module/nvidia/version 2>/dev/null); then
        [ "$loaded" = "$DRIVER" ] || stop "Driver $loaded is already loaded, but this app has $DRIVER. Restart the whole box, then start this app again. If Home Assistant OS now has its own NVIDIA driver, you can uninstall this app."
        log "The driver is already loaded"
    else
        log "Loading the driver"
        insmod "$BUILT/nvidia.ko"
    fi
    [ -d /sys/module/nvidia_uvm ] || insmod "$BUILT/nvidia-uvm.ko"
}

# The device files must be in /dev of the box, so all apps see them. An app sees /dev read-only,
# so open the same /dev a second time.
make_device_files() {
    local info minor uvm dev=/run/box-dev
    device_file() { rm -f "$dev/$1" && mknod -m 666 "$dev/$1" c "$2" "$3"; }
    mkdir -p "$dev"
    mountpoint -q "$dev" || mount -t devtmpfs devtmpfs "$dev"
    device_file nvidiactl 195 255
    for info in /proc/driver/nvidia/gpus/*/information; do
        minor=$(awk '/^Device Minor/ {print $3}' "$info")
        device_file "nvidia$minor" 195 "$minor"
    done
    uvm=$(awk '$2 == "nvidia-uvm" {print $1}' /proc/devices)
    device_file nvidia-uvm "$uvm" 0
    device_file nvidia-uvm-tools "$uvm" 1
}

# Other apps need the NVIDIA libraries in exactly the version of the driver
share_libraries() {
    local name
    mkdir -p /media/nvidia
    for name in libcuda libnvcuvid libnvidia-ml libnvidia-ptxjitcompiler; do
        cp -u --remove-destination "/usr/lib/x86_64-linux-gnu/$name.so.$DRIVER" "/media/nvidia/$name.so.1"
    done
}

restart_apps() {
    local app
    for app in $(jq -r '.restart_apps[]' /data/options.json); do
        supervisor "/addons/$app/info" | jq -e '.data.state | IN("startup", "started")' >/dev/null || continue
        log "Restarting $app, so it finds the card"
        # Right after a boot, Home Assistant refuses this for a while
        supervisor "/addons/$app/restart" -X POST --retry 10 --retry-delay 30 --retry-all-errors >/dev/null || log "That failed. Please restart it by hand."
    done
}

# Tells in the log every 2 minutes what the card is doing. One nvidia-smi stays open for this:
# each time the card is opened anew, some boxes write errors into their system log.
show_usage() {
    local line name decoder cores used total temperature state
    nvidia-smi --query-gpu=name,utilization.decoder,utilization.gpu,memory.used,memory.total,temperature.gpu \
        --format=csv,noheader --loop=120 |
        while read -r line; do
            IFS=, read -r name decoder cores used total temperature <<<"$line"
            case $used in
                " "[0-9]" MiB") state=idle ;; # an app that uses the card needs much more memory
                *MiB) state="in use" ;;
                *) log "$line"; continue ;;
            esac
            log "$name is $state: video decoder$decoder, computing$cores, memory$used of$total,$temperature °C"
        done
}

main() {
    local was_loaded=
    trap 'log "STOPPED at: $BASH_COMMAND"; dmesg | grep -iE "nvrm|nvidia" | tail -n 8 || true' ERR
    log "NVIDIA driver $DRIVER for kernel $(uname -r)"
    check_box
    if [ ! -e "$BUILT/nvidia-uvm.ko" ]; then
        # Building takes minutes. Let the rest of Home Assistant start.
        touch /run/healthy
        build_driver
    fi

    trap 'rm -f "$GUARD"' EXIT
    touch "$GUARD"
    sync "$GUARD"
    if [ -d /sys/module/nvidia ]; then was_loaded=yes; fi
    load_driver
    make_device_files
    nvidia-smi --query-gpu=name,driver_version,memory.total,temperature.gpu --format=csv,noheader
    card_test

    share_libraries
    if [ -z "$was_loaded" ]; then restart_apps; fi
    touch /run/healthy
    log "Ready. Other apps with full access can use the card now."
    show_usage &
    # Run until Home Assistant stops the app. After an hour the driver counts as stable.
    trap 'exit 0' TERM
    sleep 3600 &
    wait $!
    rm -f "$GUARD"
    sleep infinity &
    wait
}

# Run only when started, not when a test reads this file
if [ "${BASH_SOURCE[0]}" = "$0" ]; then main; fi
