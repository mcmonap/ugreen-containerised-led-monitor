#!/usr/bin/env bash

set -u

# ============================================================
# Configuration (overridable using environment variables)
# ============================================================

# Hardware configuration
NUM_BAYS=${NUM_BAYS:-4} # Set to the number of bays in your device
NETWORK_INTERFACE=${NETWORK_INTERFACE:-enp3s0} # Network interface the LED responds to
ATA_PORTS=${ATA_PORTS:-"1 2 3 4"} # ATA ports corresponding to bays 1-4, in order

# LED configuration
LED_BRIGHTNESS=${LED_BRIGHTNESS:-32} # Default 12.5% brightness
LED_POWER_COLOR=${LED_POWER_COLOR:-"255 255 255"} # Default white
LED_NETWORK_COLOR=${LED_NETWORK_COLOR:-"255 255 0"} # Default yellow
LED_DISK_COLOR=${LED_DISK_COLOR:-"0 255 0"} # Default green

# Activity monitoring
POLL_INTERVAL=${POLL_INTERVAL:-0.2} # Polling every 200 milliseconds
DISCOVERY_INTERVAL=${DISCOVERY_INTERVAL:-5} # Rediscover disks every 5 seconds

CLI=/usr/local/bin/ugreen_leds_cli

# ============================================================
# Initialise LEDs
# ============================================================

echo "Initialising UGREEN LEDs"

$CLI all -off

$CLI power -color $LED_POWER_COLOR -brightness "$LED_BRIGHTNESS" -on

$CLI netdev -color $LED_NETWORK_COLOR -brightness "$LED_BRIGHTNESS"

for ((bay=1; bay<=NUM_BAYS; bay++)); do
    $CLI "disk$bay" -color $LED_DISK_COLOR -brightness "$LED_BRIGHTNESS"
done

# ============================================================
# Disk discovery
# ============================================================

declare -A disk_map
declare -A previous_disk
declare -A led_state

discover_disks() {
    local name path port
    local -a ports=($ATA_PORTS)

    disk_map=()

    for device in /sys/block/sd*; do
        [[ -e "$device" ]] || continue

        name=${device##*/}
        path=$(readlink -f "$device/device")

        for ((bay=1; bay<=NUM_BAYS; bay++)); do
            port=${ports[$((bay-1))]:-}

            if [[ -n "$port" && "$path" == *"/ata$port/"* ]]; then
                disk_map[$bay]=$name
            fi
        done
    done
}

# ============================================================
# Read disk activity
# ============================================================

read_disk_activity() {
    local disk=$1

    while read -r major minor name reads rm sectors ms writes wm ws wms rest; do

        if [[ "$name" == "$disk" ]]; then
            echo "$reads:$writes"
            return
        fi

    done < /proc/diskstats

    echo "0:0"
}

# ============================================================
# Read network activity
# ============================================================

read_network_activity() {
    local iface=$NETWORK_INTERFACE

    if [[ -d "/sys/class/net/$iface/statistics" ]]; then
        local rx tx
        read -r rx < "/sys/class/net/$iface/statistics/rx_bytes"
        read -r tx < "/sys/class/net/$iface/statistics/tx_bytes"
        echo "$rx:$tx"
    else
        echo "0:0"
    fi
}

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    echo "Stopping LED monitor"

    $CLI netdev -off

    for ((bay=1; bay<=NUM_BAYS; bay++)); do
        $CLI "disk$bay" -off
    done
}

trap cleanup EXIT
trap 'exit 0' INT TERM

# ============================================================
# Main monitoring loop
# ============================================================

discover_disks

echo "Detected disks:"
for bay in "${!disk_map[@]}"; do
    echo "  Bay $bay: ${disk_map[$bay]}"
done

for ((bay=1; bay<=NUM_BAYS; bay++)); do
    led_state[$bay]=off

    if [[ -n "${disk_map[$bay]:-}" ]]; then
        previous_disk[$bay]=$(read_disk_activity "${disk_map[$bay]}")
    fi
done

previous_network=$(read_network_activity)
network_state=off

last_discovery=$SECONDS

echo "Monitoring activity..."

while sleep "$POLL_INTERVAL"; do

    # Rediscover disks periodically
    if (( SECONDS - last_discovery >= DISCOVERY_INTERVAL )); then

        declare -A old_disk_map=()

        for bay in "${!disk_map[@]}"; do
            old_disk_map[$bay]=${disk_map[$bay]}
        done

        discover_disks

        for ((bay=1; bay<=NUM_BAYS; bay++)); do
            if [[ "${disk_map[$bay]:-}" != "${old_disk_map[$bay]:-}" ]]; then
                unset 'previous_disk[$bay]'
            fi
        done

        last_discovery=$SECONDS
    fi

    # Monitor disk activity
    for ((bay=1; bay<=NUM_BAYS; bay++)); do

        disk=${disk_map[$bay]:-}

        if [[ -z "$disk" ]]; then
            new_state=off
            unset 'previous_disk[$bay]'
        else
            current=$(read_disk_activity "$disk")

            if [[ -n "${previous_disk[$bay]:-}" &&
                  "$current" != "${previous_disk[$bay]}" ]]; then
                new_state=on
            else
                new_state=off
            fi

            previous_disk[$bay]=$current
        fi

        if [[ "$new_state" != "${led_state[$bay]}" ]]; then
            $CLI "disk$bay" "-$new_state"
            led_state[$bay]=$new_state
        fi

    done

    # Monitor network activity
    current_network=$(read_network_activity)

    if [[ "$current_network" != "$previous_network" ]]; then
        new_state=on
    else
        new_state=off
    fi

    if [[ "$new_state" != "$network_state" ]]; then
        $CLI netdev "-$new_state"
        network_state=$new_state
    fi

    previous_network=$current_network

done
