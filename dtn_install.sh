#!/bin/bash
# DTN (Double Transit Node)
# запуск / run: dtn

VERSION="v1.0.0"

# --- ЦВЕТА ---
BLOOD='\033[31m'
LRED='\033[91m'
NEON='\033[92m'
WHITE='\033[97m'
GRAY='\033[37m'
DIM='\033[90m'
NC='\033[0m'

# --- ROOT ---
check_root() {
    [ "$EUID" -ne 0 ] && {
        echo -e "${BLOOD}✗ требуются права root / root required${NC}"
        exit 1
    }
}

# --- SAVE ---
save_rules() {
    mkdir -p /etc/iptables
    iptables-save > /etc/iptables/rules.v4
    ip6tables-save > /etc/iptables/rules.v6 2>/dev/null
    netfilter-persistent save >/dev/null 2>&1
}

# --- PREPARE ---
prepare_system() {
    local BIN="/usr/local/bin/dtn"
    local SELF
    SELF="$(realpath "$0")"

    if [ ! -f "$BIN" ]; then
        curl -Ls https://raw.githubusercontent.com/cyberfantomo/CBFSRV-DTN/main/dtn_install.sh -o "$BIN"
        chmod +x "$BIN"
    fi

    apt-get update -y >/dev/null 2>&1
    DEBIAN_FRONTEND=noninteractive apt-get install -y \
        iproute2 iptables iptables-persistent \
        netfilter-persistent kmod >/dev/null 2>&1

    systemctl enable netfilter-persistent >/dev/null 2>&1
    systemctl start netfilter-persistent >/dev/null 2>&1

    # --- ✅ ДОБАВЛЕН FIX АВТОЗАГРУЗКИ ---
    cat > /etc/systemd/system/dtn-iptables.service << 'EOF'
[Unit]
Description=DTN restore iptables
After=network.target

[Service]
Type=oneshot
ExecStart=/sbin/iptables-restore /etc/iptables/rules.v4
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable dtn-iptables.service >/dev/null 2>&1

    modprobe nf_conntrack 2>/dev/null
    sysctl -w net.ipv4.ip_forward=1 >/dev/null 2>&1
}

# --- БАННЕР ---
show_banner() {
    clear
    echo ""

    echo -e "${BLOOD} ██████╗ ████████╗███╗   ██╗${NC}"
    echo -e "${BLOOD} ██╔══██╗╚══██╔══╝████╗  ██║${NC}"
    echo -e "${BLOOD} ██║  ██║   ██║   ██╔██╗ ██║${NC}"
    echo -e "${BLOOD} ██║  ██║   ██║   ██║╚██╗██║${NC}"
    echo -e "${BLOOD} ██████╔╝   ██║   ██║ ╚████║${NC}"
    echo -e "${BLOOD} ╚═════╝    ╚═╝   ╚═╝  ╚═══╝${NC}"
    echo ""

    echo -e "${WHITE}DTN (Double Transit Node) ${NEON}${VERSION}${NC}"
    echo -e "${DIM}запуск / run:${NC} ${WHITE}dtn${NC}"
    echo ""

    echo -e "${WHITE}TRAFFIC ROUTE:${NC}  ${NEON}Client → ISP → DTN → VPN/Proxy → Internet${NC}"
    echo -e "${WHITE}МАРШРУТ ТРАФИКА:${NC} ${NEON}Клиент → Провайдер → DTN → VPN/Proxy → Интернет${NC}"
    echo ""

    echo -e "${DIM}repo:${NC} ${WHITE}github.com/cyberfantomo/CBFSRV-DTN${NC}"
    echo ""
}

# --- RESULT ---
_print_result() {
    local NAME=$1
    local PROTO=$2
    local IN=$3
    local IP=$4
    local OUT=$5

    echo ""
    echo -e "${NEON}✓ узел активен / node active${NC}"
    echo -e "${GRAY}протокол / proto   ${WHITE}${PROTO}${NC}"
    echo -e "${GRAY}слушает  / listen  ${WHITE}:${IN}${NC}"
    echo -e "${GRAY}форвард  / forward ${BLOOD}${IP}${NC}:${LRED}${OUT}${NC}"
    echo ""
    read -p "  [enter] ..."
}

# --- CORE ---
apply_iptables_rules() {
    local PROTO=$1
    local IN_PORT=$2
    local OUT_PORT=$3
    local TARGET_IP=$4

    IFACE=$(ip route | awk '/default/ {print $5; exit}')
    [ -z "$IFACE" ] && exit 1

    iptables -t nat -D PREROUTING -p "$PROTO" --dport "$IN_PORT" \
        -j DNAT --to-destination "$TARGET_IP:$OUT_PORT" 2>/dev/null

    iptables -t nat -A PREROUTING -p "$PROTO" --dport "$IN_PORT" \
        -j DNAT --to-destination "$TARGET_IP:$OUT_PORT"

    iptables -t nat -C POSTROUTING -o "$IFACE" -d "$TARGET_IP" \
        -j MASQUERADE 2>/dev/null || \
    iptables -t nat -A POSTROUTING -o "$IFACE" -d "$TARGET_IP" \
        -j MASQUERADE

    iptables -C FORWARD -j ACCEPT 2>/dev/null || \
    iptables -A FORWARD -j ACCEPT

    save_rules
    _print_result "$PROTO" "$IN_PORT" "$TARGET_IP" "$OUT_PORT"
}

# --- RULE ---
configure_rule() {
    local PROTO=$1

    read -p "IP: " IP
    read -p "PORT: " PORT

    apply_iptables_rules "$PROTO" "$PORT" "$PORT" "$IP"
}

# --- SPLIT ---
configure_split_rule() {
    read -p "IP: " IP
    read -p "IN: " IN
    read -p "OUT: " OUT
    read -p "PROTO: " PROTO

    apply_iptables_rules "$PROTO" "$IN" "$OUT" "$IP"
}

# --- MENU ---
show_menu() {
    while true; do
        show_banner

        echo "1 TCP"
        echo "2 UDP"
        echo "3 Proxy"
        echo "4 Custom"
        echo "5 Split"
        echo "0 exit"

        read -p "> " c

        case $c in
            1) configure_rule tcp ;;
            2) configure_rule udp ;;
            3) configure_rule tcp ;;
            4) configure_rule tcp ;;
            5) configure_split_rule ;;
            0) exit ;;
        esac
    done
}

check_root
prepare_system
show_menu
