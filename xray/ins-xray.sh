#!/bin/bash
export DEBIAN_FRONTEND=noninteractive
export DEBCONF_NONINTERACTIVE_SEEN=true
export UCF_FORCE_CONFFOLD=1
export NEEDRESTART_MODE=a
export NEEDRESTART_SUSPEND=1
if command -v debconf-set-selections >/dev/null 2>&1; then
    echo "iptables-persistent iptables-persistent/autosave_v4 boolean true" | debconf-set-selections 2>/dev/null || true
    echo "iptables-persistent iptables-persistent/autosave_v6 boolean true" | debconf-set-selections 2>/dev/null || true
fi

MYIP=$(wget -qO- ipv4.icanhazip.com)
echo "Checking VPS"
clear
echo ""
date
echo ""
domain=$(cat /etc/xray/domain 2>/dev/null || cat /root/domain 2>/dev/null)
sleep 0.5

# warna
green='\e[0;32m'
yell='\e[1;33m'
NC='\e[0m'

mkdir -p /etc/xray /etc/haproxy /etc/stunnel
echo -e "[ ${green}INFO${NC} ] Checking..."
apt install iptables iptables-persistent -y
apt install -y net-tools screen haproxy
sleep 0.5
echo -e "[ ${green}INFO${NC} ] Setting timezone"
timedatectl set-timezone Asia/Jakarta
timedatectl set-ntp true
sleep 0.5
echo -e "[ ${green}INFO${NC} ] Setting dll"
apt clean all && apt update
apt install -y curl socat xz-utils wget apt-transport-https gnupg gnupg2 gnupg1 dnsutils lsb-release bash-completion cron openssl zip pwgen netcat-openbsd haproxy 2>/dev/null || apt install -y curl socat xz-utils wget apt-transport-https gnupg dnsutils lsb-release bash-completion cron openssl zip pwgen haproxy

# install xray core
sleep 0.5
echo -e "[ ${green}INFO${NC} ] Downloading & Installing xray core"
domainSock_dir="/run/xray"
mkdir -p "$domainSock_dir" /var/log/xray /etc/xray
touch /var/log/xray/access.log /var/log/xray/error.log /var/log/xray/access2.log /var/log/xray/error2.log
chown -R www-data:www-data "$domainSock_dir" /var/log/xray
chmod 755 "$domainSock_dir" /var/log/xray

# Install Xray core (tanpa flag -u yang sudah dihapus dari upstream XTLS/Xray-install)
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install --no-update-service
if [ ! -x /usr/local/bin/xray ]; then
    echo -e "[ ${yell}WARNING${NC} ] Retry installing Xray core..."
    bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install
fi

# Kembalikan kepemilikan /var/log/xray & /run/xray ke www-data
# (Xray-install otomatis membuat user xray:xray dengan mode 700 pada /var/log/xray)
mkdir -p "$domainSock_dir" /var/log/xray /etc/xray
touch /var/log/xray/access.log /var/log/xray/error.log /var/log/xray/access2.log /var/log/xray/error2.log
chown -R www-data:www-data "$domainSock_dir" /var/log/xray
chmod 755 "$domainSock_dir" /var/log/xray

## crt xray (Let's Encrypt via acme.sh)
systemctl stop haproxy nginx 2>/dev/null || true
mkdir -p /root/.acme.sh
curl -sL https://acme-install.netlify.app/acme.sh -o /root/.acme.sh/acme.sh
chmod +x /root/.acme.sh/acme.sh
/root/.acme.sh/acme.sh --upgrade --auto-upgrade
/root/.acme.sh/acme.sh --set-default-ca --server letsencrypt
/root/.acme.sh/acme.sh --issue -d "$domain" --standalone -k ec-256 || true
~/.acme.sh/acme.sh --installcert -d "$domain" --fullchainpath /etc/xray/xray.crt --keypath /etc/xray/xray.key --ecc || true

# Fallback self-signed jika DNS belum pointing agar HAProxy & Stunnel tetap bisa menyala
if [ ! -s /etc/xray/xray.crt ] || [ ! -s /etc/xray/xray.key ]; then
    echo -e "[ ${yell}WARNING${NC} ] SSL Let's Encrypt gagal (cek pointing DNS). Membuat sertifikat sementara..."
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout /etc/xray/xray.key -out /etc/xray/xray.crt \
        -subj "/CN=${domain:-localhost}" 2>/dev/null
fi

# Sinkronkan sertifikat Let's Encrypt ke HAProxy & Stunnel4
cat /etc/xray/xray.crt /etc/xray/xray.key > /etc/haproxy/hap.pem
chown root:haproxy /etc/haproxy/hap.pem 2>/dev/null || true
chmod 640 /etc/haproxy/hap.pem

cat /etc/xray/xray.crt /etc/xray/xray.key > /etc/stunnel/stunnel.pem
chmod 600 /etc/stunnel/stunnel.pem

# Auto-renew SSL script (sinkron HAProxy + Stunnel4 + Nginx + Xray)
cat > /usr/local/bin/ssl_renew.sh << 'RENEWEOF'
#!/bin/bash
systemctl stop haproxy nginx
"/root/.acme.sh"/acme.sh --cron --home "/root/.acme.sh" &> /root/renew_ssl.log
cat /etc/xray/xray.crt /etc/xray/xray.key > /etc/haproxy/hap.pem
chown root:haproxy /etc/haproxy/hap.pem 2>/dev/null || true
chmod 640 /etc/haproxy/hap.pem
cat /etc/xray/xray.crt /etc/xray/xray.key > /etc/stunnel/stunnel.pem
chmod 600 /etc/stunnel/stunnel.pem
systemctl start nginx haproxy
systemctl restart stunnel4 xray
RENEWEOF
chmod +x /usr/local/bin/ssl_renew.sh
if ! crontab -l 2>/dev/null | grep -q 'ssl_renew.sh'; then
    (crontab -l 2>/dev/null; echo "15 03 */3 * * /usr/local/bin/ssl_renew.sh") | crontab -
fi

mkdir -p /home/vps/public_html

# set uuid
uuid=$(cat /proc/sys/kernel/random/uuid)

# xray config (dengan trustedXForwardedFor agar IP asli terbaca dari Nginx/HAProxy)
cat > /etc/xray/config.json << END
{
  "log" : {
    "access": "/var/log/xray/access.log",
    "error": "/var/log/xray/error.log",
    "loglevel": "warning"
  },
  "inbounds": [
      {
      "listen": "127.0.0.1",
      "port": 10085,
      "protocol": "dokodemo-door",
      "settings": {
        "address": "127.0.0.1"
      },
      "tag": "api"
    },
   {
     "listen": "127.0.0.1",
     "port": "14016",
     "protocol": "vless",
      "settings": {
          "decryption":"none",
            "clients": [
               {
                 "id": "${uuid}"
#vless
             }
          ]
       },
       "streamSettings":{
         "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
         "network": "ws",
            "wsSettings": {
                "path": "/vless"
          }
        }
     },
     {
     "listen": "127.0.0.1",
     "port": "23456",
     "protocol": "vmess",
      "settings": {
            "clients": [
               {
                 "id": "${uuid}",
                 "alterId": 0
#vmess
             }
          ]
       },
       "streamSettings":{
         "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
         "network": "ws",
            "wsSettings": {
                "path": "/vmess"
          }
        }
     },
    {
      "listen": "127.0.0.1",
      "port": "25432",
      "protocol": "trojan",
      "settings": {
          "decryption":"none",
           "clients": [
              {
                 "password": "${uuid}"
#trojanws
              }
          ],
         "udp": true
       },
       "streamSettings":{
           "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
           "network": "ws",
           "wsSettings": {
               "path": "/trojan-ws"
            }
         }
     },
    {
         "listen": "127.0.0.1",
        "port": "30300",
        "protocol": "shadowsocks",
        "settings": {
           "clients": [
           {
           "method": "aes-128-gcm",
          "password": "${uuid}"
#ssws
           }
          ],
          "network": "tcp,udp"
       },
       "streamSettings":{
          "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
          "network": "ws",
             "wsSettings": {
               "path": "/ss-ws"
           }
        }
     },
      {
        "listen": "127.0.0.1",
     "port": "24456",
        "protocol": "vless",
        "settings": {
         "decryption":"none",
           "clients": [
             {
               "id": "${uuid}"
#vlessgrpc
             }
          ]
       },
          "streamSettings":{
             "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
             "network": "grpc",
             "grpcSettings": {
                "serviceName": "vless-grpc"
           }
        }
     },
     {
      "listen": "127.0.0.1",
     "port": "31234",
     "protocol": "vmess",
      "settings": {
            "clients": [
               {
                 "id": "${uuid}",
                 "alterId": 0
#vmessgrpc
             }
          ]
       },
       "streamSettings":{
         "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
         "network": "grpc",
            "grpcSettings": {
                "serviceName": "vmess-grpc"
          }
        }
     },
     {
        "listen": "127.0.0.1",
     "port": "33456",
        "protocol": "trojan",
        "settings": {
          "decryption":"none",
             "clients": [
               {
                 "password": "${uuid}"
#trojangrpc
               }
           ]
        },
         "streamSettings":{
         "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
         "network": "grpc",
           "grpcSettings": {
               "serviceName": "trojan-grpc"
         }
      }
   },
   {
    "listen": "127.0.0.1",
    "port": "30310",
    "protocol": "shadowsocks",
    "settings": {
        "clients": [
          {
             "method": "aes-128-gcm",
             "password": "${uuid}"
#ssgrpc
           }
         ],
           "network": "tcp,udp"
      },
    "streamSettings":{
     "sockopt": { "trustedXForwardedFor": ["127.0.0.1"] },
     "network": "grpc",
        "grpcSettings": {
           "serviceName": "ss-grpc"
          }
       }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "settings": {}
    },
    {
      "protocol": "blackhole",
      "settings": {},
      "tag": "blocked"
    }
  ],
  "routing": {
    "rules": [
      {
        "type": "field",
        "ip": [
          "0.0.0.0/8",
          "10.0.0.0/8",
          "100.64.0.0/10",
          "169.254.0.0/16",
          "172.16.0.0/12",
          "192.0.0.0/24",
          "192.0.2.0/24",
          "192.168.0.0/16",
          "198.18.0.0/15",
          "198.51.100.0/24",
          "203.0.113.0/24",
          "::1/128",
          "fc00::/7",
          "fe80::/10"
        ],
        "outboundTag": "blocked"
      },
      {
        "inboundTag": [
          "api"
        ],
        "outboundTag": "api",
        "type": "field"
      },
      {
        "type": "field",
        "outboundTag": "blocked",
        "protocol": [
          "bittorrent"
        ]
      }
    ]
  },
  "stats": {},
  "api": {
    "services": [
      "StatsService"
    ],
    "tag": "api"
  },
  "policy": {
    "levels": {
      "0": {
        "statsUserDownlink": true,
        "statsUserUplink": true
      }
    },
    "system": {
      "statsInboundUplink": true,
      "statsInboundDownlink": true,
      "statsOutboundUplink" : true,
      "statsOutboundDownlink" : true
    }
  }
}
END

rm -rf /etc/systemd/system/xray.service.d
rm -rf /etc/systemd/system/xray@.service
cat << 'EOF' > /etc/systemd/system/xray.service
[Unit]
Description=Xray Service
Documentation=https://github.com/xtls
After=network.target nss-lookup.target

[Service]
User=www-data
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ExecStart=/usr/local/bin/xray run -config /etc/xray/config.json
Restart=on-failure
RestartPreventExitStatus=23
LimitNPROC=500
LimitNOFILE=51200

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/runn.service << 'EOF'
[Unit]
Description=Mantap-Sayang
After=network.target

[Service]
Type=simple
ExecStartPre=-/usr/bin/mkdir -p /var/run/xray
ExecStart=/usr/bin/chown www-data:www-data /var/run/xray
Restart=on-abort

[Install]
WantedBy=multi-user.target
EOF

# ============================================================
# Nginx config - internal 8080 (WS) & 8443 (gRPC H2C) + port 81
# ============================================================
cat > /etc/nginx/conf.d/xray.conf << 'EOF'
# Nginx port 81 - halaman web internal
server {
    listen 81;
    server_name _;
    root /home/vps/public_html;
    index index.html;
}

# Internal HTTP/1.1 listener (di-route oleh HAProxy dari port 80 & 443)
server {
    listen 127.0.0.1:8080 proxy_protocol;
    server_name _;
    set_real_ip_from 127.0.0.1;
    real_ip_header proxy_protocol;
    root /home/vps/public_html;

    # Xray Vmess WS (/vmess atau /prefix/vmess)
    location ~ ^(/.*)?/vmess/?$ {
        proxy_redirect off;
        proxy_pass http://127.0.0.1:23456/vmess$is_args$args;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $http_host;
    }

    # Xray Vless WS (/vless atau /prefix/vless)
    location ~ ^(/.*)?/vless/?$ {
        proxy_redirect off;
        proxy_pass http://127.0.0.1:14016/vless$is_args$args;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $http_host;
    }

    # Xray Trojan WS (/trojan-ws atau /prefix/trojan-ws)
    location ~ ^(/.*)?/trojan-ws/?$ {
        proxy_redirect off;
        proxy_pass http://127.0.0.1:25432/trojan-ws$is_args$args;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $http_host;
    }

    # Xray Shadowsocks WS (/ss-ws atau /prefix/ss-ws)
    location ~ ^(/.*)?/ss-ws/?$ {
        proxy_redirect off;
        proxy_pass http://127.0.0.1:30300/ss-ws$is_args$args;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 86400s;
        proxy_send_timeout 86400s;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $http_host;
    }

    location / {
        try_files $uri $uri/ =404;
    }
}

# Internal HTTP/2 (h2c) listener untuk Xray gRPC (di-route oleh HAProxy TLS 443)
server {
    listen 127.0.0.1:8443 http2 proxy_protocol;
    server_name _;
    set_real_ip_from 127.0.0.1;
    real_ip_header proxy_protocol;
    root /home/vps/public_html;

    # Xray gRPC - Vless
    location ^~ /vless-grpc {
        grpc_set_header X-Real-IP $remote_addr;
        grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        grpc_set_header Host $http_host;
        grpc_read_timeout 86400s;
        grpc_send_timeout 86400s;
        grpc_pass grpc://127.0.0.1:24456;
    }

    # Xray gRPC - Vmess
    location ^~ /vmess-grpc {
        grpc_set_header X-Real-IP $remote_addr;
        grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        grpc_set_header Host $http_host;
        grpc_read_timeout 86400s;
        grpc_send_timeout 86400s;
        grpc_pass grpc://127.0.0.1:31234;
    }

    # Xray gRPC - Trojan
    location ^~ /trojan-grpc {
        grpc_set_header X-Real-IP $remote_addr;
        grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        grpc_set_header Host $http_host;
        grpc_read_timeout 86400s;
        grpc_send_timeout 86400s;
        grpc_pass grpc://127.0.0.1:33456;
    }

    # Xray gRPC - Shadowsocks
    location ^~ /ss-grpc {
        grpc_set_header X-Real-IP $remote_addr;
        grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        grpc_set_header Host $http_host;
        grpc_read_timeout 86400s;
        grpc_send_timeout 86400s;
        grpc_pass grpc://127.0.0.1:30310;
    }

    location / {
        try_files $uri $uri/ =404;
    }
}
EOF

# ============================================================
# HAProxy config - front-end port 80 & 443 (SSH SSL + SSH WS + Xray WS + Xray gRPC)
# ============================================================
cat > /etc/haproxy/haproxy.cfg << 'EOF'
global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin
    stats timeout 30s
    user haproxy
    group haproxy
    daemon
    maxconn 4096
    tune.ssl.default-dh-param 2048
    ssl-default-bind-ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305:ECDHE-ECDSA-AES128-SHA:ECDHE-RSA-AES128-SHA:AES128-GCM-SHA256:AES256-GCM-SHA384:AES128-SHA:AES256-SHA
    ssl-default-bind-options ssl-min-ver TLSv1.2

defaults
    log     global
    mode    tcp
    option  tcplog
    option  dontlognull
    timeout connect 5s
    timeout client  300s
    timeout server  300s
    timeout tunnel  1h

frontend http-in
    mode tcp
    bind *:80
    tcp-request inspect-delay 3s

    acl is_ssh     req.payload(0,4) -m str 'SSH-'
    acl has_crlf   req.payload(0,0),hex -m sub 0D0A
    tcp-request content accept if is_ssh or has_crlf

    # 1. Xray WebSocket paths (Non-TLS port 80)
    acl is_xray_ws req.payload(0,0) -m reg -i '^(GET|POST|HEAD|OPTIONS)[[:space:]]+[^[:space:]]*/(vmess|vless|trojan-ws|ss-ws)([[:space:]?/]|$)'
    use_backend bk_nginx_http if is_xray_ws

    # 2. Direct SSH pada port 80
    acl no_data req.len eq 0
    use_backend bk_dropbear if is_ssh or no_data

    # 3. Semua payload SSH WS & HTTP Injector pada port 80
    default_backend bk_ws_dropbear

frontend https-in
    mode tcp
    bind *:443 ssl crt /etc/haproxy/hap.pem alpn h2,http/1.1
    tcp-request inspect-delay 3s

    acl is_ssh     req.payload(0,4) -m str 'SSH-'
    acl is_h2      req.payload(0,14) -m str 'PRI * HTTP/2.0'
    acl has_crlf   req.payload(0,0),hex -m sub 0D0A
    tcp-request content accept if is_ssh or is_h2 or has_crlf

    # 1. Direct SSH SSL/TLS pada port 443 (NetMod SSL, HTTP Injector SSL, HTTP Custom SSL)
    acl no_data req.len eq 0
    use_backend bk_dropbear if is_ssh or no_data

    # 2. HTTP/2 (Xray gRPC: vless-grpc, vmess-grpc, trojan-grpc, ss-grpc)
    use_backend bk_nginx_h2 if is_h2

    # 3. Xray WebSocket TLS paths (/vmess, /vless, /trojan-ws, /ss-ws)
    acl is_xray_ws req.payload(0,0) -m reg -i '^(GET|POST|HEAD|OPTIONS)[[:space:]]+[^[:space:]]*/(vmess|vless|trojan-ws|ss-ws)([[:space:]?/]|$)'
    use_backend bk_nginx_http if is_xray_ws

    # 4. Semua payload SSH WS SSL/TLS pada port 443
    default_backend bk_ws_stunnel

backend bk_dropbear
    mode tcp
    server dropbear 127.0.0.1:109

backend bk_ws_dropbear
    mode tcp
    server ws_dropbear 127.0.0.1:2095

backend bk_ws_stunnel
    mode tcp
    server ws_stunnel 127.0.0.1:700

backend bk_nginx_http
    mode tcp
    server nginx_http 127.0.0.1:8080 send-proxy-v2

backend bk_nginx_h2
    mode tcp
    server nginx_h2 127.0.0.1:8443 send-proxy-v2
EOF

echo -e "$yell[SERVICE]$NC Restart All service"
mkdir -p /var/log/xray /run/xray
chown -R www-data:www-data /var/log/xray /run/xray
chmod 755 /var/log/xray /run/xray
systemctl daemon-reload
sleep 0.5
echo -e "[ ${green}ok${NC} ] Enable & restart xray, nginx, haproxy, stunnel4"
systemctl enable xray nginx haproxy stunnel4 runn
systemctl reset-failed xray 2>/dev/null || true
systemctl restart xray
systemctl restart nginx
systemctl restart haproxy
systemctl restart stunnel4
systemctl restart runn

cd /usr/bin/
GHBASE="https://raw.githubusercontent.com/fahrialimudin/xray/main"
# vmess
wget -O add-ws "$GHBASE/xray/add-ws.sh"
wget -O trialvmess "$GHBASE/xray/trialvmess.sh"
wget -O renew-ws "$GHBASE/xray/renew-ws.sh"
wget -O del-ws "$GHBASE/xray/del-ws.sh"
wget -O cek-ws "$GHBASE/xray/cek-ws.sh"

# vless
wget -O add-vless "$GHBASE/xray/add-vless.sh"
wget -O trialvless "$GHBASE/xray/trialvless.sh"
wget -O renew-vless "$GHBASE/xray/renew-vless.sh"
wget -O del-vless "$GHBASE/xray/del-vless.sh"
wget -O cek-vless "$GHBASE/xray/cek-vless.sh"

# trojan
wget -O add-tr "$GHBASE/xray/add-tr.sh"
wget -O trialtrojan "$GHBASE/xray/trialtrojan.sh"
wget -O del-tr "$GHBASE/xray/del-tr.sh"
wget -O renew-tr "$GHBASE/xray/renew-tr.sh"
wget -O cek-tr "$GHBASE/xray/cek-tr.sh"

# shadowsocks
wget -O add-ssws "$GHBASE/xray/add-ssws.sh"
wget -O trialssws "$GHBASE/xray/trialssws.sh"
wget -O del-ssws "$GHBASE/xray/del-ssws.sh"
wget -O renew-ssws "$GHBASE/xray/renew-ssws.sh"
wget -O cek-ssws "$GHBASE/xray/cek-ssws.sh"

for _xsc in add-ws trialvmess renew-ws del-ws cek-ws add-vless trialvless renew-vless del-vless cek-vless add-tr trialtrojan del-tr renew-tr cek-tr add-ssws trialssws del-ssws renew-ssws cek-ssws; do
    sed -i -e 's/\r$//' "/usr/bin/${_xsc}" 2>/dev/null || true
    chmod +x "/usr/bin/${_xsc}"
done

sleep 0.5
yellow() { echo -e "\\033[33;1m${*}\\033[0m"; }
yellow "xray/Vmess"
yellow "xray/Vless"

if [ -f /root/domain ]; then
    mv /root/domain /etc/xray/domain
fi
rm -f /root/scdomain >/dev/null 2>&1
clear
rm -f /root/ins-xray.sh
