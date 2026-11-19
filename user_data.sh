#!/bin/bash
set -euo pipefail

# Restrict permissions for all generated files
umask 077

#Install dependencies
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y \
    wireguard-tools \
    qrencode \
    curl \
    iptables

#Enable IPv4 forwarding
echo "net.ipv4.ip_forward=1" > /etc/sysctl.d/99-wireguard.conf
sysctl --system

#Detect default network interface
DEFAULT_IFACE=$(ip -4 route show default | awk 'NR==1 {print $5}')
if [ -z "$DEFAULT_IFACE" ]; then
    echo "ERROR: Could not determine default interface"
    exit 1
fi

#Prepare WireGuard directory
install -d -m 700 /etc/wireguard
cd /etc/wireguard

#Generate keys
wg genkey | tee server_private.key | wg pubkey > server_public.key
wg genkey | tee client_private.key | wg pubkey > client_public.key

SERVER_PRIV=$(cat server_private.key)
SERVER_PUB=$(cat server_public.key)
CLIENT_PRIV=$(cat client_private.key)
CLIENT_PUB=$(cat client_public.key)


#Get public IP using IMDSv2. Retry if failed
PUBLIC_IP=""
for i in {1..5}; do
    TOKEN=$(curl --fail --silent \
        --connect-timeout 5 --max-time 10 \
        -X PUT "http://169.254.169.254/latest/api/token" \
        -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" || true)
    if [ -n "$TOKEN" ]; then
        PUBLIC_IP=$(curl --fail --silent \
            --connect-timeout 5 --max-time 10 \
            -H "X-aws-ec2-metadata-token: $TOKEN" \
            http://169.254.169.254/latest/meta-data/public-ipv4 || true)
    fi
    if [ -n "$PUBLIC_IP" ]; then
        break
    fi
    echo "Waiting for Public IP (attempt $i/5)..."
    sleep 2
done

if [ -z "$PUBLIC_IP" ]; then
    echo "ERROR: Public IP not available after 5 attempts"
    exit 1
fi

#Server configuration
cat <<EOF > /etc/wireguard/wg0.conf
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = $SERVER_PRIV
PostUp = iptables -A FORWARD -i %i -o $DEFAULT_IFACE -j ACCEPT; iptables -A FORWARD -i $DEFAULT_IFACE -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o $DEFAULT_IFACE -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -o $DEFAULT_IFACE -j ACCEPT; iptables -D FORWARD -i $DEFAULT_IFACE -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -D POSTROUTING -s 10.8.0.0/24 -o $DEFAULT_IFACE -j MASQUERADE
[Peer]
PublicKey = $CLIENT_PUB
AllowedIPs = 10.8.0.2/32
EOF

chmod 600 /etc/wireguard/wg0.conf

#Client configuration
cat <<EOF > /home/ubuntu/client.conf
[Interface]
PrivateKey = $CLIENT_PRIV
Address = 10.8.0.2/32
DNS = 1.1.1.1
[Peer]
PublicKey = $SERVER_PUB
Endpoint = $PUBLIC_IP:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
EOF

chown ubuntu:ubuntu /home/ubuntu/client.conf
chmod 600 /home/ubuntu/client.conf

#Enable and start WireGuard
systemctl enable --now wg-quick@wg0
systemctl is-active --quiet wg-quick@wg0

echo "WireGuard successfully configured!"