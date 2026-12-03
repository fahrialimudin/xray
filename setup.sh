#!/bin/bash
# ============================================================
# AUTO INSTALL SSH & XRAY MULTIPORT (MyXray Project)
# Author : Fahri Alimudin
# Repo   : https://github.com/fahrialimudin/xray
# Support: Ubuntu 22.04 LTS & Ubuntu 24.04 LTS
# ============================================================

# Suppress SEMUA dialog interaktif apt, dpkg, debconf, ucf, needrestart (Ubuntu 22/24)
export DEBIAN_FRONTEND=noninteractive
export DEBCONF_NONINTERACTIVE_SEEN=true
export UCF_FORCE_CONFFOLD=1
export NEEDRESTART_MODE=a
export NEEDRESTART_SUSPEND=1

if [ -d /etc/needrestart ]; then
    mkdir -p /etc/needrestart/conf.d
    cat > /etc/needrestart/conf.d/99-no-prompt.conf << 'NREOF'
$nrconf{restart} = 'a';
$nrconf{kernelhints} = 0;
$nrconf{ucodehints} = 0;
$nrconf{ui} = 'NeedRestart::UI::stdio';
NREOF
fi

if [ -d /etc/apt/apt.conf.d ]; then
    cat > /etc/apt/apt.conf.d/99-noninteractive << 'APTEOF'
Dpkg::Options {
   "--force-confdef";
   "--force-confold";
};
APTEOF
fi

if command -v debconf-set-selections >/dev/null 2>&1; then
    echo "iptables-persistent iptables-persistent/autosave_v4 boolean true" | debconf-set-selections 2>/dev/null || true
    echo "iptables-persistent iptables-persistent/autosave_v6 boolean true" | debconf-set-selections 2>/dev/null || true
fi

clear
rm -rf setup.sh
rm -rf /etc/xray/domain /etc/v2ray/domain /etc/xray/scdomain /etc/v2ray/scdomain /var/lib/ipvps.conf

red='\e[1;31m'
green='\e[0;32m'
yell='\e[1;33m'
tyblue='\e[1;36m'
BRed='\e[1;31m'
BGreen='\e[1;32m'
BYellow='\e[1;33m'
BBlue='\e[1;34m'
BCyan='\e[1;36m'
BWhite='\e[1;37m'
NC='\e[0m'

purple() { echo -e "\\033[35;1m${*}\\033[0m"; }
tyblue() { echo -e "\\033[36;1m${*}\\033[0m"; }
yellow() { echo -e "\\033[33;1m${*}\\033[0m"; }
green() { echo -e "\\033[32;1m${*}\\033[0m"; }
red() { echo -e "\\033[31;1m${*}\\033[0m"; }

# domain random
CDN="https://raw.githubusercontent.com/fahrialimudin/xray/main/ssh"
cd /root

# Cek root & virtualisasi
if [ "${EUID}" -ne 0 ]; then
    echo "You need to run this script as root"
    exit 1
fi
if [ "$(systemd-detect-virt)" == "openvz" ]; then
    echo "OpenVZ is not supported"
    exit 1
fi

localip=$(hostname -I | cut -d\  -f1)
hst=( $(hostname) )
dart=$(grep -w "$(hostname)" /etc/hosts | awk '{print $2}')
if [[ "$hst" != "$dart" ]]; then
    echo "$localip $(hostname)" >> /etc/hosts
fi

mkdir -p /etc/xray /etc/v2ray /var/lib
touch /etc/xray/domain /etc/v2ray/domain /etc/xray/scdomain /etc/v2ray/scdomain
echo "IP=" > /var/lib/ipvps.conf

# Ambil spesifikasi OS & VPS user untuk banner input domain (tanpa menjalankan apt dulu agar 0 popup!)
OS_NAME=$(grep -E '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2 | tr -d '"')
[ -z "$OS_NAME" ] && OS_NAME="$(uname -s) $(uname -r)"
KERNEL_VER=$(uname -r)
ARCH_VER=$(uname -m)
CPU_CORES=$(nproc 2>/dev/null || grep -c ^processor /proc/cpuinfo)
CPU_MODEL=$(awk -F: '/model name/ {gsub(/^[ \t]+/, "", $2); print $2; exit}' /proc/cpuinfo 2>/dev/null)
[ -z "$CPU_MODEL" ] && CPU_MODEL="Unknown CPU"
RAM_TOTAL=$(free -h 2>/dev/null | awk '/^Mem:/ {print $2}')
DISK_INFO=$(df -h / 2>/dev/null | awk 'NR==2 {print $2 " (" $4 " tersedia)"}')
VPS_IP=$(curl -sS --max-time 5 ipv4.icanhazip.com 2>/dev/null || hostname -I | awk '{print $1}')

while true; do
    clear
    echo -e "${BYellow}==================================================================${NC}"
    echo -e "${BCyan}        AUTO INSTALL SSH & XRAY MULTIPORT (MyXray Project)        ${NC}"
    echo -e "${BYellow}==================================================================${NC}"
    echo -e "  ${BGreen}Pembuat Script  ${NC}: ${BWhite}Fahri Alimudin${NC} (${BCyan}t.me/fahrialimudin${NC})"
    echo -e "  ${BGreen}Nama Auto Script${NC}: ${BWhite}Auto Install SSH & XRAY Multiport${NC}"
    echo -e "  ${BGreen}Link Repository ${NC}: ${BCyan}https://github.com/fahrialimudin/xray${NC}"
    echo -e "${BYellow}------------------------------------------------------------------${NC}"
    echo -e "${BBlue}                      SPESIFIKASI VPS ANDA                        ${NC}"
    echo -e "${BYellow}------------------------------------------------------------------${NC}"
    echo -e "  ${BGreen}OS / Sistem     ${NC}: ${BWhite}${OS_NAME}${NC}"
    echo -e "  ${BGreen}Kernel / Arch   ${NC}: ${BWhite}${KERNEL_VER} (${ARCH_VER})${NC}"
    echo -e "  ${BGreen}CPU             ${NC}: ${BWhite}${CPU_CORES} Core - ${CPU_MODEL}${NC}"
    echo -e "  ${BGreen}RAM             ${NC}: ${BWhite}${RAM_TOTAL}${NC}"
    echo -e "  ${BGreen}Disk (/)        ${NC}: ${BWhite}${DISK_INFO}${NC}"
    echo -e "  ${BGreen}IP Publik VPS   ${NC}: ${BWhite}${VPS_IP}${NC}"
    echo -e "${BYellow}==================================================================${NC}"
    echo -e "${BBlue}                        SETUP DOMAIN VPS                          ${NC}"
    echo -e "${BYellow}------------------------------------------------------------------${NC}"
    echo -e "  ${BYellow}Info:${NC} Pastikan domain sudah pointing A Record ke IP ${BWhite}${VPS_IP}${NC}"
    echo -e "  ${BYellow}Tips:${NC} Ketik ${BWhite}random${NC} jika ingin memakai domain random."
    echo -e "${BYellow}------------------------------------------------------------------${NC}"
    read -rp " Masukkan Nama Domain Anda (contoh: sg1.domain.com) : " dom
    dom="${dom//[[:space:]]/}"
    if [[ -z "$dom" ]]; then
        echo -e "${BRed}Domain tidak boleh kosong! Silakan masukkan nama domain Anda.${NC}"
        sleep 2
        continue
    elif [[ "${dom,,}" == "random" || "$dom" == "1" ]]; then
        clear
        apt-get install -y jq curl >/dev/null 2>&1
        wget -q -O /root/cf "${CDN}/cf" >/dev/null 2>&1
        sed -i -e 's/\r$//' /root/cf
        chmod +x /root/cf
        bash /root/cf | tee /root/install.log
        echo -e "${BGreen}Domain Random Done${NC}"
        break
    else
        echo "$dom" > /root/scdomain
        echo "$dom" > /etc/xray/scdomain
        echo "$dom" > /etc/xray/domain
        echo "$dom" > /etc/v2ray/domain
        echo "$dom" > /root/domain
        echo "IP=$dom" > /var/lib/ipvps.conf
        echo -e "${BGreen}Domain tersimpan: ${BWhite}${dom}${NC}"
        echo -e "${BGreen}Memulai instalasi otomatis sampai selesai...${NC}"
        break
    fi
done
sleep 1
clear

secs_to_human() {
    echo "Installation time : $(( ${1} / 3600 )) hours $(( (${1} / 60) % 60 )) minute's $(( ${1} % 60 )) seconds"
}
start=$(date +%s)
ln -fs /usr/share/zoneinfo/Asia/Jakarta /etc/localtime
sysctl -w net.ipv6.conf.all.disable_ipv6=1 >/dev/null 2>&1
sysctl -w net.ipv6.conf.default.disable_ipv6=1 >/dev/null 2>&1

echo -e "[ ${BGreen}INFO${NC} ] Checking headers & preparing packages (non-interactive)..."
totet=$(uname -r)
REQUIRED_PKG="linux-headers-$totet"
PKG_OK=$(dpkg-query -W --showformat='${Status}\n' "$REQUIRED_PKG" 2>/dev/null | grep "install ok installed")
if [ "" = "$PKG_OK" ]; then
    apt-get -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" install "$REQUIRED_PKG" >/dev/null 2>&1 || true
fi
apt-get -y install git curl python3 python3-pip python3-is-python >/dev/null 2>&1
echo -e "[ ${BGreen}INFO${NC} ] Installation file is ready!"
sleep 1
clear

# Install SSH & Setup VPS
echo -e "\e[33m-----------------------------------\033[0m"
echo -e "$BGreen      Install SSH & Setup VPS         $NC"
echo -e "\e[33m-----------------------------------\033[0m"
sleep 0.5
clear
wget -O ssh-vpn.sh https://raw.githubusercontent.com/fahrialimudin/xray/main/ssh/ssh-vpn.sh && sed -i -e 's/\r$//' ssh-vpn.sh && chmod +x ssh-vpn.sh && bash ssh-vpn.sh

# Install SSH Websocket (port 2095 & 700 internal -> di-route HAProxy 80/443)
echo -e "\e[33m-----------------------------------\033[0m"
echo -e "$BGreen      Install SSH Websocket           $NC"
echo -e "\e[33m-----------------------------------\033[0m"
sleep 0.5
clear
wget -O insshws.sh https://raw.githubusercontent.com/fahrialimudin/xray/main/sshws/insshws.sh && sed -i -e 's/\r$//' insshws.sh && chmod +x insshws.sh && bash insshws.sh

# Install Xray + HAProxy (80/443) + Nginx internal (8080/8443/81) + SSL Let's Encrypt
echo -e "\e[33m-----------------------------------\033[0m"
echo -e "$BGreen          Install XRAY              $NC"
echo -e "\e[33m-----------------------------------\033[0m"
sleep 0.5
clear
wget -O ins-xray.sh https://raw.githubusercontent.com/fahrialimudin/xray/main/xray/ins-xray.sh && sed -i -e 's/\r$//' ins-xray.sh && chmod +x ins-xray.sh && bash ins-xray.sh
clear

cat > /root/.profile << 'END'
# ~/.profile: executed by Bourne-compatible login shells.

if [ "$BASH" ]; then
  if [ -f ~/.bashrc ]; then
    . ~/.bashrc
  fi
fi

tty -s && mesg n || true
clear
menu
END
chmod 644 /root/.profile

rm -f /root/log-install.txt /etc/afak.conf >/dev/null 2>&1
[ ! -f "/etc/log-create-ssh.log" ] && echo "Log SSH Account " > /etc/log-create-ssh.log
[ ! -f "/etc/log-create-vmess.log" ] && echo "Log Vmess Account " > /etc/log-create-vmess.log
[ ! -f "/etc/log-create-vless.log" ] && echo "Log Vless Account " > /etc/log-create-vless.log
[ ! -f "/etc/log-create-trojan.log" ] && echo "Log Trojan Account " > /etc/log-create-trojan.log
[ ! -f "/etc/log-create-shadowsocks.log" ] && echo "Log Shadowsocks Account " > /etc/log-create-shadowsocks.log

history -c
serverV=$(curl -sS https://raw.githubusercontent.com/fahrialimudin/xray/main/menu/versi)
echo "$serverV" > /opt/.ver
curl -sS ipv4.icanhazip.com > /etc/myipvps

echo ""
echo "=================================================================="  | tee -a /root/log-install.txt
echo "      ___                                    ___         ___      "  | tee -a /root/log-install.txt
echo "     /  /\        ___           ___         /  /\       /__/\     "  | tee -a /root/log-install.txt
echo "    /  /:/_      /  /\         /__/\       /  /::\      \  \:\    "  | tee -a /root/log-install.txt
echo "   /  /:/ /\    /  /:/         \  \:\     /  /:/\:\      \  \:\   "  | tee -a /root/log-install.txt
echo "  /  /:/_/::\  /__/::\          \  \:\   /  /:/~/:/  _____\__\:\  "  | tee -a /root/log-install.txt
echo " /__/:/__\/\:\ \__\/\:\__   ___  \__\:\ /__/:/ /:/  /__/::::::::\ "  | tee -a /root/log-install.txt
echo " \  \:\ /~~/:/    \  \:\/\ /__/\ |  |:| \  \:\/:/   \  \:\~~\~~\/ "  | tee -a /root/log-install.txt
echo "  \  \:\  /:/      \__\::/ \  \:\|  |:|  \  \::/     \  \:\  ~~~  "  | tee -a /root/log-install.txt
echo "   \  \:\/:/       /__/:/   \  \:\__|:|   \  \:\      \  \:\      "  | tee -a /root/log-install.txt
echo "    \  \::/        \__\/     \__\::::/     \  \:\      \  \:\     "  | tee -a /root/log-install.txt
echo "     \__\/                       ~~~~       \__\/       \__\/ 1.0 "  | tee -a /root/log-install.txt
echo "=================================================================="  | tee -a /root/log-install.txt
echo ""
echo "   >>> Service & Port"  | tee -a /root/log-install.txt
echo "   - OpenSSH                  : 22, 9696"  | tee -a /root/log-install.txt
echo "   - Dropbear                 : 109, 143" | tee -a /root/log-install.txt
echo "   - Stunnel4                 : 443, 222, 777" | tee -a /root/log-install.txt
echo "   - SSH Websocket            : 80, 2095" | tee -a /root/log-install.txt
echo "   - SSH SSL Websocket        : 443, 2096" | tee -a /root/log-install.txt
echo "   - Badvpn                   : 7100-7400" | tee -a /root/log-install.txt
echo "   - Nginx                    : 81" | tee -a /root/log-install.txt
echo "   - Vmess WS TLS             : 443" | tee -a /root/log-install.txt
echo "   - Vless WS TLS             : 443" | tee -a /root/log-install.txt
echo "   - Trojan WS TLS            : 443" | tee -a /root/log-install.txt
echo "   - Shadowsocks WS TLS       : 443" | tee -a /root/log-install.txt
echo "   - Vmess WS none TLS        : 80" | tee -a /root/log-install.txt
echo "   - Vless WS none TLS        : 80" | tee -a /root/log-install.txt
echo "   - Trojan WS none TLS       : 80" | tee -a /root/log-install.txt
echo "   - Shadowsocks WS none TLS  : 80" | tee -a /root/log-install.txt
echo "   - Vmess gRPC               : 443" | tee -a /root/log-install.txt
echo "   - Vless gRPC               : 443" | tee -a /root/log-install.txt
echo "   - Trojan gRPC              : 443" | tee -a /root/log-install.txt
echo "   - Shadowsocks gRPC         : 443" | tee -a /root/log-install.txt
echo ""
echo "=============================Contact==============================" | tee -a /root/log-install.txt
echo "---------------------------t.me/fahrialimudin-----------------------------" | tee -a /root/log-install.txt
echo "==================================================================" | tee -a /root/log-install.txt
echo "" | tee -a /root/log-install.txt

rm -f /root/setup.sh /root/ins-xray.sh /root/insshws.sh /root/ssh-vpn.sh >/dev/null 2>&1
secs_to_human "$(($(date +%s) - ${start}))" | tee -a /root/log-install.txt
echo ""
echo -e "[ ${BGreen}DONE${NC} ] Instalasi selesai! VPS akan reboot otomatis dalam 5 detik..."
sleep 5
reboot
