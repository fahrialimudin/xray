#!/bin/bash
RED='\033[0;31m'
NC='\033[0m'
GREEN='\033[0;32m'
y="\033[0;1;37m"
wh="\033[0m"
clear
echo -e "\e[33m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\033[0m"
echo -e "$y            DNS CHANGER$wh"
echo -e "\e[33m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\033[0m"
if [ -f "/root/dns" ]; then
    echo -e "\nActive Custom DNS : $(cat /root/dns)"
else
    echo -e "\nCurrent DNS : $(grep '^nameserver' /etc/resolv.conf | awk '{print $2}' | tr '\n' ' ')"
fi
echo -e ""
echo -e " [\e[36m•1\e[0m] CHANGE DNS"
echo -e " [\e[36m•2\e[0m] Reset DNS To Default (8.8.8.8 / 1.1.1.1)"
echo -e " [\e[36m•3\e[0m] Back To Main Menu"
echo -e ""
read -p "Select From Options [ 1 - 3 ] :  " dns
echo -e "\e[33m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\033[0m"
case $dns in
1)
    clear
    read -p "Please Insert DNS (contoh 1.1.1.1): " dns1
    if [ -z "$dns1" ]; then
        echo "Please Insert DNS !"
        sleep 1
        m-dns
        exit
    fi
    echo "$dns1" > /root/dns
    if systemctl is-active systemd-resolved >/dev/null 2>&1; then
        mkdir -p /etc/systemd/resolved.conf.d
        printf "[Resolve]\nDNS=%s\nFallbackDNS=8.8.8.8 1.1.1.1\n" "$dns1" > /etc/systemd/resolved.conf.d/99-custom-dns.conf
        systemctl restart systemd-resolved
    else
        printf "nameserver %s\nnameserver 8.8.8.8\n" "$dns1" > /etc/resolv.conf
    fi
    echo -e "\e[032;1mDNS $dns1 successfully set in VPS\e[0m"
    sleep 2
    m-dns
    ;;
2)
    clear
    read -p "Reset To Default DNS [Y/N]: " -e answer
    if [ "$answer" = 'y' ] || [ "$answer" = 'Y' ]; then
        rm -f /root/dns /etc/systemd/resolved.conf.d/99-custom-dns.conf
        if systemctl is-active systemd-resolved >/dev/null 2>&1; then
            systemctl restart systemd-resolved
        else
            printf "nameserver 8.8.8.8\nnameserver 1.1.1.1\n" > /etc/resolv.conf
        fi
        echo -e "[ ${GREEN}INFO${NC} ] DNS reset to default"
    else
        echo -e "[ ${GREEN}INFO${NC} ] Operation Cancelled"
    fi
    sleep 1
    m-dns
    ;;
3)
    clear
    menu
    ;;
*)
    echo "Please enter a correct number"
    sleep 1
    m-dns
    ;;
esac
