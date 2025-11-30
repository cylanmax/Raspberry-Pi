#!/bin/bash
set -e

echo "==== Debian Trixie USB-C Ethernet Gadget Setup (Raspberry Pi 4) ===="

# -----------------------------------------------------------
# 1. Enable dwc2 overlay in /boot/firmware/config.txt
# -----------------------------------------------------------
CONFIG="/boot/firmware/config.txt"

if ! grep -q "dtoverlay=dwc2" "$CONFIG"; then
    echo "Adding dwc2 overlay to $CONFIG"
    echo "" >> "$CONFIG"
    echo "# Enable USB gadget mode" >> "$CONFIG"
    echo "dtoverlay=dwc2,dr_mode=peripheral" >> "$CONFIG"
else
    echo "dwc2 overlay already present."
fi

# -----------------------------------------------------------
# 2. Update cmdline.txt (must remain a single line)
# -----------------------------------------------------------
CMDLINE="/boot/firmware/cmdline.txt"

if ! grep -q "modules-load=dwc2,g_ether" "$CMDLINE"; then
    echo "Patching $CMDLINE for USB gadget modules..."

    ORIGINAL=$(cat "$CMDLINE")

    # add before rootwait
    UPDATED=$(echo "$ORIGINAL" | sed 's/rootwait/fsck.repair=yes modules-load=dwc2,g_ether rootwait/')

    echo "$UPDATED" > "$CMDLINE"
else
    echo "cmdline already contains gadget modules."
fi

# -----------------------------------------------------------
# 3. Configure systemd-networkd (Debian Trixie default)
# -----------------------------------------------------------
echo "Configuring systemd-networkd for usb0..."

mkdir -p /etc/systemd/network

cat > /etc/systemd/network/usb0.network <<EOF
[Match]
Name=usb0

[Network]
Address=10.55.0.1/29
ConfigureWithoutCarrier=true
EOF

systemctl enable systemd-networkd
systemctl restart systemd-networkd

# -----------------------------------------------------------
# 4. Install + configure dnsmasq (DHCP server)
# -----------------------------------------------------------
echo "Installing dnsmasq..."
apt-get update -y
apt-get install -y dnsmasq

echo "Creating dnsmasq config for usb0..."

cat > /etc/dnsmasq.d/usb0 <<EOF
interface=usb0
dhcp-range=10.55.0.2,10.55.0.6,1h
dhcp-option=3
leasefile-ro
EOF

systemctl restart dnsmasq

# -----------------------------------------------------------
# 5. dhcpcd removed on Debian Trixie (skip)
# -----------------------------------------------------------
echo "Debian Trixie does not use dhcpcd. Skipping dhcpcd configuration."

# -----------------------------------------------------------
# 6. Finish
# -----------------------------------------------------------
echo ""
echo "==== Setup complete! ===="
echo "Plug your Pi into your MacBook via USB-C."
echo "Pi static IP: 10.55.0.1"
echo "Mac gets DHCP (10.55.0.2 - 10.55.0.6)"
echo "You can SSH using: ssh pi@10.55.0.1"
echo ""

sleep 1
read -p "Reboot now? (y/n): " ans
if [[ "$ans" == "y" || "$ans" == "Y" ]]; then
    reboot
fi
