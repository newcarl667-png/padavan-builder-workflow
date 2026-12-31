#!/bin/bash

if [[ "$CONFIG_FIRMWARE_PRODUCT_ID" == *"WR840N"* ]]; then
  PART_LINK="padavan-ng/trunk/configs/boards/$CONFIG_VENDOR/$CONFIG_FIRMWARE_PRODUCT_ID/partitions.config"
  PART_FILE="$(realpath "$PART_LINK")"
  echo ">>> Modificando tabla de particiones real: $PART_FILE..."

  python3 -c '
import re, sys

path = sys.argv[1]
with open(path, "r") as f:
    text = f.read()

# 1. Cambiar size de Firmware (offset 0x20000) a 0x3D0000 (3.81 MB)
text, n1 = re.subn(
    r"(\"Firmware\"[^}]*?size:\s*)0x[0-9a-fA-F]+",
    r"\g<1>0x3D0000",
    text,
    flags=re.DOTALL
)

# 2. Cambiar offset de Storage a 0x3F0000 y size a 0x3D0000 (3.81 MB)
text, n2 = re.subn(
    r"(\"Storage\"[^}]*?offset:\s*)0x[0-9a-fA-F]+",
    r"\g<1>0x3F0000",
    text,
    flags=re.DOTALL
)
text, n3 = re.subn(
    r"(\"Storage\"[^}]*?size:\s*)0x[0-9a-fA-F]+",
    r"\g<1>0x3D0000",
    text,
    flags=re.DOTALL
)

assert n1 == 1 and n2 == 1 and n3 == 1, f"Fallo al parchear: n1={n1}, n2={n2}, n3={n3}"

with open(path, "w") as f:
    f.write(text)
' "$PART_FILE" || exit 1

  echo ">>> Nuevo contenido de $PART_FILE:"
  cat "$PART_FILE"

  # Desbloquear límite de 128KB (0x20000 / 131072) o 256KB (0x40000 / 262144) en user/
  grep -rlE "0x20000|0x40000" padavan-ng/trunk/user/rc/ padavan-ng/trunk/user/shared/ | xargs -r sed -i -E 's/0x20000|0x40000/0x3D0000/g'
  sed -i -E 's/131072|262144/3997696/g' padavan-ng/trunk/user/scripts/mtd_storage.sh

  # Ampliar tmpfs de /etc en RAM de 2M a 5M desde el inicio del arranque
  grep -rl "mount.*tmpfs.*/etc" padavan-ng/trunk/user/rc/ | xargs -r sed -i 's/size=2M/size=5M/g; s/size=2048k/size=5120k/g'
fi
