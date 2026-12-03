#!/bin/bash
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'
clear

source /etc/os-release
Tipe=$NAME
MYIP=$(cat /etc/myipvps 2>/dev/null || curl -s ifconfig.me)
Domen="$(cat /etc/xray/domain 2>/dev/null)"
kernelku=$(uname -r)

check_svc() {
    if systemctl is-active --quiet "$1"; then
        echo -e " ${GREEN}Running ${NC}( No Error )"
    else
        echo -e "${RED} Not Running ${NC}( Error )"
    fi
}

status_ssh=$(check_svc ssh)
status_dropbear=$(check_svc dropbear)
status_stunnel=$(check_svc stunnel4)
status_haproxy=$(check_svc haproxy)
status_nginx=$(check_svc nginx)
status_wsdrop=$(check_svc ws-dropbear)
status_wstls=$(check_svc ws-stunnel)
status_xray=$(check_svc xray)
status_fail2ban=$(check_svc fail2ban)
status_cron=$(check_svc cron)
status_vnstat=$(check_svc vnstat)
badvpn_cnt=$(pgrep -c badvpn-udpgw 2>/dev/null || echo 0)
if [ "$badvpn_cnt" -ge 1 ]; then
    status_badvpn=" ${GREEN}Running ${NC}( ${badvpn_cnt} ports )"
else
    status_badvpn="${RED} Not Running ${NC}( Error )"
fi

total_ram=$(grep "MemTotal: " /proc/meminfo | awk '{print $2}')
free_ram=$(grep "MemAvailable: " /proc/meminfo | awk '{print $2}')
used_ram=$(( (total_ram - free_ram) / 1024 ))
totalram=$(( total_ram / 1024 ))
cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1 2>/dev/null || echo "N/A")

echo -e ""
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;34m                 SYSTEM INFORMATION               \e[0m"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;32m Hostname  \e[0m: $HOSTNAME"
echo -e "\e[1;32m OS Name   \e[0m: $Tipe"
echo -e "\e[1;32m Kernel    \e[0m: $kernelku"
echo -e "\e[1;32m RAM Usage \e[0m: ${used_ram}MB / ${totalram}MB"
echo -e "\e[1;32m CPU Usage \e[0m: ${cpu_usage}%"
echo -e "\e[1;32m Public IP \e[0m: $MYIP"
echo -e "\e[1;32m Domain    \e[0m: $Domen"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;34m                SERVICE STATUS                    \e[0m"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;32m HAProxy (80/443)     \e[0m:$status_haproxy"
echo -e "\e[1;32m Nginx (81/Xray)      \e[0m:$status_nginx"
echo -e "\e[1;32m OpenSSH              \e[0m:$status_ssh"
echo -e "\e[1;32m Dropbear             \e[0m:$status_dropbear"
echo -e "\e[1;32m Stunnel4             \e[0m:$status_stunnel"
echo -e "\e[1;32m Websocket (WS)       \e[0m:$status_wsdrop"
echo -e "\e[1;32m Websocket SSL (WSS)  \e[0m:$status_wstls"
echo -e "\e[1;32m XRAY (All Protocols) \e[0m:$status_xray"
echo -e "\e[1;32m Badvpn UDPGW         \e[0m:$status_badvpn"
echo -e "\e[1;32m Fail2Ban             \e[0m:$status_fail2ban"
echo -e "\e[1;32m Cron                 \e[0m:$status_cron"
echo -e "\e[1;32m Vnstat               \e[0m:$status_vnstat"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;34m                SERVICE & PORT INFO               \e[0m"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;32m OpenSSH              \e[0m: 22, 9696"
echo -e "\e[1;32m Dropbear             \e[0m: 109, 143"
echo -e "\e[1;32m SSH SSL / TLS        \e[0m: 443, 222, 777"
echo -e "\e[1;32m SSH Websocket (WS)   \e[0m: 80, 2095"
echo -e "\e[1;32m SSH SSL WS (WSS)     \e[0m: 443, 2096"
echo -e "\e[1;32m Badvpn UDPGW         \e[0m: 7100-7400 (via SSH tunnel)"
echo -e "\e[1;32m Nginx                \e[0m: 81"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;32m Vmess WS TLS         \e[0m: 443  (/vmess)"
echo -e "\e[1;32m Vless WS TLS         \e[0m: 443  (/vless)"
echo -e "\e[1;32m Trojan WS TLS        \e[0m: 443  (/trojan-ws)"
echo -e "\e[1;32m Shadowsocks WS TLS   \e[0m: 443  (/ss-ws)"
echo -e "\e[1;32m Vmess WS none TLS    \e[0m: 80   (/vmess)"
echo -e "\e[1;32m Vless WS none TLS    \e[0m: 80   (/vless)"
echo -e "\e[1;32m Trojan WS none TLS   \e[0m: 80   (/trojan-ws)"
echo -e "\e[1;32m SS WS none TLS       \e[0m: 80   (/ss-ws)"
echo -e "\e[1;32m Vmess gRPC           \e[0m: 443  (vmess-grpc)"
echo -e "\e[1;32m Vless gRPC           \e[0m: 443  (vless-grpc)"
echo -e "\e[1;32m Trojan gRPC          \e[0m: 443  (trojan-grpc)"
echo -e "\e[1;32m Shadowsocks gRPC     \e[0m: 443  (ss-grpc)"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo -e "\e[1;34m                     t.me/fahrialimudin           \e[0m"
echo -e "\e[1;33m -------------------------------------------------\e[0m"
echo ""
read -n 1 -s -r -p "Press any key to back on menu"
menu
