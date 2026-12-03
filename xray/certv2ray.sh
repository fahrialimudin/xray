#!/bin/bash
green='\e[1;32m'
red='\e[1;31m'
NC='\e[0m'
clear
domain=$(cat /etc/xray/domain 2>/dev/null || cat /var/lib/ipvps.conf | cut -d'=' -f2)
echo -e "[ ${green}INFO${NC} ] Renewing SSL Certificate for: $domain"
systemctl stop haproxy nginx 2>/dev/null || true
sleep 1
/root/.acme.sh/acme.sh --set-default-ca --server letsencrypt
/root/.acme.sh/acme.sh --issue -d "$domain" --standalone -k ec-256 --force
/root/.acme.sh/acme.sh --installcert -d "$domain" --fullchainpath /etc/xray/xray.crt --keypath /etc/xray/xray.key --ecc
cat /etc/xray/xray.crt /etc/xray/xray.key > /etc/haproxy/hap.pem
chown root:haproxy /etc/haproxy/hap.pem 2>/dev/null || true
chmod 640 /etc/haproxy/hap.pem
cat /etc/xray/xray.crt /etc/xray/xray.key > /etc/stunnel/stunnel.pem
chmod 600 /etc/stunnel/stunnel.pem
echo "$domain" > /etc/xray/domain
echo "$domain" > /etc/v2ray/domain
systemctl start nginx haproxy
systemctl restart stunnel4 xray
echo -e "[ ${green}INFO${NC} ] Renew cert & restart services selesai!"
echo ""
read -n 1 -s -r -p "Press any key to back on menu"
menu
