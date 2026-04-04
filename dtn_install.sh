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
    echo "net.ipv4.ip_forward=1" > /etc/sysctl.d/99-dtn.conf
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
    echo -e "${DIM}lightweight relay entry point${NC}"
    echo -e "${DIM}запуск / run:${NC} ${WHITE}dtn${NC}"
    echo ""

    echo -e "${WHITE}DTN${NC} ${DIM}— a lightweight tunneling utility for deploying an isolated entry point${NC}"
    echo -e "${DIM}that performs transparent, pass-through traffic forwarding to a primary node.${NC}"
    echo -e "${DIM}It operates as a transparent tunnel without inspection, modification, or decryption,${NC}"
    echo -e "${DIM}separating the entry point from the core infrastructure.${NC}"
    echo ""

    echo -e "${WHITE}DTN${NC} ${DIM}— это лёгкая утилита для организации изолированной точки входа,${NC}"
    echo -e "${DIM}выполняющая прозрачное сквозное перенаправление трафика на основной узел.${NC}"
    echo -e "${DIM}Работает как прозрачный туннель без анализа, изменений и дешифровки,${NC}"
    echo -e "${DIM}разделяя точку входа и основную инфраструктуру.${NC}"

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
    local NAME=$5
    local MODE=${6:-""}

    IFACE=$(ip route | awk '/default/ {print $5; exit}')
    [ -z "$IFACE" ] && exit 1

    sysctl -w net.ipv4.ip_forward=1 >/dev/null 2>&1

    iptables -t nat -D PREROUTING -p "$PROTO" --dport "$IN_PORT" \
        -j DNAT --to-destination "$TARGET_IP:$OUT_PORT" 2>/dev/null

    iptables -t nat -C PREROUTING -p "$PROTO" --dport "$IN_PORT" \
        -j DNAT --to-destination "$TARGET_IP:$OUT_PORT" 2>/dev/null || \
    iptables -t nat -A PREROUTING -p "$PROTO" --dport "$IN_PORT" \
        -j DNAT --to-destination "$TARGET_IP:$OUT_PORT"

    iptables -t nat -C POSTROUTING -o "$IFACE" -d "$TARGET_IP" \
        -j MASQUERADE 2>/dev/null || \
    iptables -t nat -A POSTROUTING -o "$IFACE" -d "$TARGET_IP" \
        -j MASQUERADE

    iptables -C FORWARD -j ACCEPT 2>/dev/null || \
    iptables -A FORWARD -j ACCEPT

    save_rules

    [[ "$MODE" == "silent" ]] && return
    _print_result "$NAME" "$PROTO" "$IN_PORT" "$TARGET_IP" "$OUT_PORT"
}

# --- RULE ---
configure_rule() {
    local PROTO=$1
    local NAME=$2

    echo -e "${BLOOD}IP назначения / target ip:${NC}"
    read -p "  : " IP

    echo -e "${BLOOD}Порт / port:${NC}"
    read -p "  : " PORT

    apply_iptables_rules "$PROTO" "$PORT" "$PORT" "$IP" "$NAME"
}

# --- SPLIT PORTS ---
configure_split_rule() {
    echo -e "${BLOOD}IP назначения / target ip:${NC}"
    read -p "  : " IP

    echo -e "${BLOOD}Входящий порт / inbound${NC} ${DIM}(этот сервер / this DTN node):${NC}"
    read -p "  : " IN_PORT

    echo -e "${BLOOD}Исходящий порт / outbound${NC} ${DIM}(целевой сервер / target node):${NC}"
    read -p "  : " OUT_PORT

    echo -e "${BLOOD}Протокол (tcp/udp):${NC}"
    read -p "  : " PROTO

    apply_iptables_rules "$PROTO" "$IN_PORT" "$OUT_PORT" "$IP" "Custom Split"
}

# --- PROXY ---
configure_proxy() {
    echo "1  SOCKS5"
    echo "2  MTProto"
    read -p "> " c

    case $c in
        1) configure_rule tcp "SOCKS5" ;;
        2) configure_rule tcp "MTProto" ;;
    esac
}

# --- CUSTOM ---
configure_custom() {
    echo "1 TCP"
    echo "2 UDP"
    echo "3 TCP + UDP"
    read -p "> " c

    case $c in
        1) configure_rule tcp "Custom TCP" ;;
        2) configure_rule udp "Custom UDP" ;;
        3)
            configure_rule tcp "Custom"
            configure_rule udp "Custom"
        ;;
    esac
}

# --- COUNT ---
count_rules() {
    iptables -t nat -S PREROUTING | grep -c DNAT
}

# --- LIST ---
list_rules() {
    clear
    echo -e "${BLOOD}узлы / nodes${NC}"
    echo ""

    iptables -t nat -S PREROUTING | grep DNAT || \
        echo -e "${DIM}пусто / empty${NC}"

    echo ""
    read -p "  [enter] ..."
}

# --- DELETE ---
delete_rule() {
    read -p "порт / port: " PORT
    iptables -t nat -S PREROUTING | grep "$PORT" | while read -r line; do
        iptables -t nat ${line/-A/-D}
    done
    save_rules
}

# --- FLUSH ---
flush_rules() {
    iptables -t nat -F
    iptables -F
    save_rules
}

# --- MENU ---
show_menu() {
    while true; do
        show_banner

        local ext_ip
        ext_ip=$(hostname -I | awk '{print $1}')
        [ -z "$ext_ip" ] && ext_ip="n/a"

        local tcount
        tcount=$(count_rules)

        echo -e "${DIM}точка входа / entry point:${NC} ${WHITE}${ext_ip}${NC}"
        echo ""

        if [ "$tcount" -gt 0 ]; then
            echo -e "${DIM}активных узлов / nodes:${NC} ${NEON}${tcount}${NC}"
        else
            echo -e "${DIM}активных узлов / nodes:${NC} ${DIM}нет / none${NC}"
        fi

        echo ""
        echo -e "${BLOOD}подключение / connect${NC}"
        echo "1  Xray / V2Ray   (TCP)"
        echo "2  WireGuard      (UDP)"
        echo "3  Proxy          (SOCKS5 / MTProto)"
        echo "4  Custom         (TCP / UDP / Both)"
        echo "5  Custom         (Split Ports)"
        echo ""

        echo -e "${BLOOD}управление / manage${NC}"
        echo "6  список / list"
        echo "7  удалить / delete"
        echo "8  сброс / flush"
        echo ""

        echo "0  выход / exit"
        echo ""

        read -p "> " c

        case $c in
            1) configure_rule tcp "Xray / V2Ray" ;;
            2) configure_rule udp "WireGuard" ;;
            3) configure_proxy ;;
            4) configure_custom ;;
            5) configure_split_rule ;;
            6) list_rules ;;
            7) delete_rule ;;
            8) flush_rules ;;
            0) exit ;;
        esac
    done
}

# --- START ---
check_root
prepare_system
show_menu
