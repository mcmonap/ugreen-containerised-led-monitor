## How it works

This container provides disk and network activity LED monitoring for
UGREEN NAS devices running Linux.

*This works on my UGREEN DXP4800 Plus, running the latest Fedora CoreOS (FCOS) directly from RAM.  I haven't tested it on any other hardware or operating system.  ATA port mappings may differ between UGREEN models. The container image currently supports x86-64 only.*

It uses the command-line LED controller developed by
[miskcoo](https://github.com/miskcoo/ugreen_leds_controller)
to communicate directly with the NAS hardware over I²C.

Unlike implementations that require a custom kernel module, this
container monitors standard Linux kernel statistics:

- `/proc/diskstats` for physical disk activity.
- `/sys/block/` for SATA disk discovery.
- `/sys/class/net/` for network activity.

The container automatically discovers installed SATA disks and
associates them with their corresponding front-panel LEDs.

Disk LEDs illuminate during activity and remain off when idle.
Empty drive bays remain unlit.

The power LED remains continuously illuminated.

### Container operating system

The runtime container uses **Alpine Linux**, a lightweight Linux
distribution designed for minimal resource consumption.

The container contains only:

- Alpine Linux and its basic utilities.
- Bash for the monitoring script.
- The statically compiled UGREEN LED controller.
- The monitoring script.

The LED controller is compiled separately using Fedora during
the container build process. Compilation tools are not included
in the final runtime image.

The container uses the host Linux kernel and does not require
Alpine or Fedora to be installed on the NAS.

## Configuration

All configuration options can be overridden using container
environment variables.

If no variables are supplied, the defaults below are used.

| Variable | Default | Description |
|---|---|---|
| `NUM_BAYS` | `4` | Number of physical drive bays |
| `ATA_PORTS` | `1 2 3 4` | ATA port numbers corresponding to each bay, in order |
| `NETWORK_INTERFACE` | `enp3s0` | Network interface monitored for activity |
| `LED_BRIGHTNESS` | `32` | LED brightness (0–255) |
| `LED_POWER_COLOR` | `255 255 255` | Power LED RGB colour (white) |
| `LED_NETWORK_COLOR` | `0 255 0` | Network LED RGB colour (green) |
| `LED_DISK_COLOR` | `0 128 255` | Disk LED RGB colour (blue) |
| `POLL_INTERVAL` | `0.2` | Activity polling interval in seconds |
| `DISCOVERY_INTERVAL` | `5` | Disk rediscovery interval in seconds |

### LED brightness

Brightness values range from 0 to 255.

Examples:

- `32` = approximately 12.5%
- `64` = approximately 25%
- `128` = approximately 50%
- `255` = maximum brightness

### Disk mapping

Disk activity is monitored using the physical ATA port rather than
Linux device names such as `/dev/sda`.

This avoids relying on device names that may change between boots.

For example:

```text
ATA_PORTS="1 2 3 4"

Bay 1 → ata1 → disk1 LED
Bay 2 → ata2 → disk2 LED
Bay 3 → ata3 → disk3 LED
Bay 4 → ata4 → disk4 LED
```

The ATA port mapping may differ between UGREEN models.

To identify the ATA ports used by your disks:

```bash
for disk in /sys/block/sd*; do
    echo*"${disk##*/}: $(readlink -f "$disk/device")"
done
```

The resulting paths should contain an ATA identifier such as
`ata1`, `ata2`, etc.

USB drives are excluded from SATA disk discovery.

### Network monitoring

The `NETWORK_INTERFACE` variable specifies the interface whose
traffic counters control the network LED.

For example:

```text
NETWORK_INTERFACE=enp3s0
```

For a bonded network interface:

```text
NETWORK_INTERFACE=bond0
```

The container monitors both received and transmitted traffic.

## Running with Podman

The container requires access to the NAS's I²C controller and
the host network interfaces.

Example:

```bash
sudo podman run --rm -it \
  --name ugreen-led-monitor \
  --network=host \
  --device=/dev/i2c-1 \
  ghcr.io/mcmonap/ugreen-containerised-led-monitor:latest
```

The example assumes the LED controller is accessible through
`/dev/i2c-1`.

This device path may differ between NAS models.

The host must have the `i2c-dev` kernel module loaded.

### Custom configuration

Environment variables can be supplied using Podman's `-e` option.

For example:

```bash
sudo podman run --rm -it \
  --name ugreen-led-monitor \
  --network=host \
  --device=/dev/i2c-1 \
  -e NUM_BAYS=4 \
  -e ATA_PORTS="1 2 3 4" \
  -e NETWORK_INTERFACE=enp3s0 \
  -e LED_BRIGHTNESS=64 \
  -e POLL_INTERVAL=0.2 \
  ghcr.io/mcmonap/ugreen-containerised-led-monitor:latest
```

### Security

The container has been tested with SELinux enforcing on
Fedora CoreOS.

It does not require:

- Privileged container mode.
- Disabling SELinux container isolation.
- Additional Linux capabilities.
- Write access to host storage.

Only the required I²C device is passed into the container.

## Compatibility

Initially developed and tested on:

- **UGREEN DXP4800 Plus**
- **Fedora CoreOS**
- **Podman**
- **x86-64 architecture**

Other UGREEN models may work with suitable configuration,
but have not been tested with this container.

The current published image supports `linux/amd64`.

## Updates

The container image is automatically rebuilt through GitHub Actions
on the 23rd of each month at 18:47 UTC.

Each scheduled build:

1. Downloads current build dependencies.
2. Compiles the upstream UGREEN LED controller.
3. Builds a fresh Alpine-based runtime image.
4. Publishes the resulting image to GitHub Container Registry.

The image is also rebuilt when changes are committed to the
repository's main branch.

Users can download the latest published image using:

```bash
sudo podman pull ghcr.io/mcmonap/ugreen-containerised-led-monitor:latest
```

## Acknowledgements

The underlying LED controller is developed by
[miskcoo](https://github.com/miskcoo/ugreen_leds_controller)
and distributed under the MIT licence.

This project provides an independent containerised implementation
of disk and network activity monitoring using that controller.

The original copyright and licence notices are retained in
the container image.
