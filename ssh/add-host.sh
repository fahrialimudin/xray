#!/bin/bash
MYIP=$(cat /etc/myipvps 2>/dev/null || curl -sS ifconfig.me)
clear
echo -e "\033[0;34m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\033[0m"
echo ""
read -rp "Domain/Host: " -e host
host="${host//[[:space:]]/}"
echo ""
if [ -z "$host" ]; then
    echo "Domain tidak boleh kosong!"
    echo -e "\033[0;34m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\033[0m"
    read -n 1 -s -r -p "Press any key to back on menu"
    menu
else
    mkdir -p /etc/xray /etc/v2ray
    echo "IP=$host" > /var/lib/ipvps.conf
    echo "$host" > /etc/xray/domain
    echo "$host" > /etc/v2ray/domain
    echo "$host" > /etc/xray/scdomain
    echo -e "\033[0;34m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\033[0m"
    echo "Domain updated to: $host"
    echo "Jangan lupa jalankan Renew Certificate (Menu Domain -> 2)!"
    echo ""
    read -n 1 -s -r -p "Press any key to back on menu"
    menu
fi
