#!/bin/bash

if [[ "$CONFIG_FIRMWARE_PRODUCT_ID" == *"WR840N"* ]]; then
  PART_LINK="padavan-ng/trunk/configs/boards/$CONFIG_VENDOR/$CONFIG_FIRMWARE_PRODUCT_ID/partitions.config"
  PART_FILE="$(realpath "$PART_LINK")"
  echo ">>> 1. Modificando tabla de particiones real: $PART_FILE..."

  python3 -c '
import re, sys

path = sys.argv[1]
with open(path, "r") as f:
    text = f.read()

text, n1 = re.subn(r"(\"Firmware\"[^}]*?size:\s*)0x[0-9a-fA-F]+", r"\g<1>0x3D0000", text, flags=re.DOTALL)
text, n2 = re.subn(r"(\"Storage\"[^}]*?offset:\s*)0x[0-9a-fA-F]+", r"\g<1>0x3F0000", text, flags=re.DOTALL)
text, n3 = re.subn(r"(\"Storage\"[^}]*?size:\s*)0x[0-9a-fA-F]+", r"\g<1>0x3D0000", text, flags=re.DOTALL)

assert n1 == 1 and n2 == 1 and n3 == 1, f"Fallo al parchear: n1={n1}, n2={n2}, n3={n3}"

with open(path, "w") as f:
    f.write(text)
' "$PART_FILE" || exit 1

  echo ">>> 2. Desbloqueando limites de Storage (3.81 MB) y ampliando /etc a 5M en dev_init.sh..."
  grep -rlE "0x20000|0x40000" padavan-ng/trunk/user/rc/ padavan-ng/trunk/user/shared/ | xargs -r sed -i -E 's/0x20000|0x40000/0x3D0000/g'
  sed -i -E 's/131072|262144/3997696/g' padavan-ng/trunk/user/scripts/mtd_storage.sh
  sed -i -E 's|(mount -t tmpfs tmpfs /etc[[:space:]]+-o size=)2M|\15M|' padavan-ng/trunk/user/scripts/dev_init.sh
  grep -n "/etc" padavan-ng/trunk/user/scripts/dev_init.sh

  echo ">>> 3. Pre-cargando zapret.sh con exclusion de portales cautivos..."
  mkdir -p padavan-ng/trunk/user/scripts/files
  cat << 'EOF' > padavan-ng/trunk/user/scripts/files/zapret.sh
#!/bin/sh
WAN_IF=$(nvram get wan0_ifname)
[ -z "$WAN_IF" ] && WAN_IF="apcli0"

RULE_HTTP="-o $WAN_IF -p tcp -m multiport --dports 80,443 -m connbytes --connbytes-dir=original --connbytes-mode=packets --connbytes 1:6 -m mark ! --mark 0x40000000/0x40000000 -j NFQUEUE --queue-num 200 --queue-bypass"

case "$1" in
  stop)
    iptables -t mangle -D POSTROUTING $RULE_HTTP 2>/dev/null
    iptables -t mangle -D POSTROUTING -o "$WAN_IF" -d 10.0.0.0/8,172.16.0.0/12,192.168.0.0/16 -j RETURN 2>/dev/null
    killall nfqws 2>/dev/null
    ;;
  *)
    $0 stop
    modprobe nfnetlink_queue 2>/dev/null
    modprobe xt_NFQUEUE 2>/dev/null
    nfqws --daemon --qnum=200 --dpi-desync=fake,multidisorder --dpi-desync-split-pos=1,midsld --dpi-desync-fooling=badseq,md5sig &
    iptables -t mangle -I POSTROUTING $RULE_HTTP
    iptables -t mangle -I POSTROUTING -o "$WAN_IF" -d 10.0.0.0/8,172.16.0.0/12,192.168.0.0/16 -j RETURN
    ;;
esac
EOF
  chmod +x padavan-ng/trunk/user/scripts/files/zapret.sh
  echo "/etc/storage/zapret.sh start" >> padavan-ng/trunk/user/scripts/files/post_iptables_script.sh
fi
