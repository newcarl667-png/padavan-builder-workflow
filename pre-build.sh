#!/bin/bash

if [[ "$CONFIG_FIRMWARE_PRODUCT_ID" == *"WR840N"* ]]; then
  # 1. Expand Storage partition to 3.81 MB (0x3D0000) while keeping factory partitions untouched
  PART_LINK="padavan-ng/trunk/configs/boards/$CONFIG_VENDOR/$CONFIG_FIRMWARE_PRODUCT_ID/partitions.config"
  PART_FILE="$(realpath "$PART_LINK")"
  echo ">>> 1. Updating partition table: $PART_FILE..."

  python3 -c '
import re, sys

path = sys.argv[1]
with open(path, "r") as f:
    text = f.read()

text, n1 = re.subn(r"(\"Firmware\"[^}]*?size:\s*)0x[0-9a-fA-F]+", r"\g<1>0x3D0000", text, flags=re.DOTALL)
text, n2 = re.subn(r"(\"Storage\"[^}]*?offset:\s*)0x[0-9a-fA-F]+", r"\g<1>0x3F0000", text, flags=re.DOTALL)
text, n3 = re.subn(r"(\"Storage\"[^}]*?size:\s*)0x[0-9a-fA-F]+", r"\g<1>0x3D0000", text, flags=re.DOTALL)

assert n1 == 1 and n2 == 1 and n3 == 1, f"Patch failed: n1={n1}, n2={n2}, n3={n3}"

with open(path, "w") as f:
    f.write(text)
' "$PART_FILE" || exit 1

  # 2. Update size limit in mtd_storage.sh and expand /etc tmpfs to 5M on boot
  sed -i -E 's/131072|262144/3997696/g' padavan-ng/trunk/user/scripts/mtd_storage.sh
  sed -i -E 's|(mount -t tmpfs tmpfs /etc[[:space:]]+-o size=)2M|\15M|' padavan-ng/trunk/user/scripts/dev_init.sh
  grep -n "/etc" padavan-ng/trunk/user/scripts/dev_init.sh
fi
