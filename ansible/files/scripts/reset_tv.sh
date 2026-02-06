#!/bin/bash
# Wait 5 seconds to ensure the NVIDIA driver and GNOME are fully ready
sleep 5

# Overwrite the config with the TV-OFF version
cp /home/$(whoami)/.config/monitors_setup_working.xml /home/$(whoami)/.config/monitors.xml

# Tell GNOME to refresh the display layout
dbus-send --session --type=method_call --dest=org.gnome.Shell /org/gnome/Mutter/DisplayConfig org.gnome.Mutter.DisplayConfig.ApplyMonitorsConfig uint32:1 uint32:1 objpath:/org/gnome/Mutter/DisplayConfig/Current
