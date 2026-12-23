# ugreen-containerised-led-monitor
A lightweight, containerised LED activity monitor for UGREEN NAS devices running Fedora CoreOS.

This project builds upon the excellent [ugreen_leds_controller](https://github.com/miskcoo/ugreen_leds_controller) project by miskcoo, which provides the underlying I²C LED control functionality.

This implementation adds:

Containerised operation using Podman.
Disk activity monitoring without requiring a custom kernel module.
Network activity monitoring.
Support for ephemeral, RAM-booted Fedora CoreOS systems.
Systemd Quadlet integration.

Credit: The underlying LED controller was developed by miskcoo and is distributed under the MIT licence.
