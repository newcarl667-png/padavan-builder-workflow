#!/bin/bash
set -e

# Apply 4.5 MB Storage layout ONLY when building for WR840N v4
if [[ "$CONFIG_FIRMWARE_PRODUCT_ID" == *"WR840N"* ]]; then
  echo ">>> Customizing partitions.config for $CONFIG_FIRMWARE_PRODUCT_ID (4.5 MB /etc/storage)..."

  PART_FILE="padavan-ng/trunk/configs/boards/$CONFIG_VENDOR/$CONFIG_FIRMWARE_PRODUCT_ID/partitions.config"

  if [[ -f "$PART_FILE" ]]; then
    # Replace the Firmware (0x330000 = 3.18 MB) and Storage (0x480000 = 4.50 MB) entries
    sed -i -E \
      -e '/"Firmware"/,/}/ s/size\s*=\s*0x[0-9a-fA-F]+/size = 0x330000/' \
      -e '/"Storage"/,/}/ s/offset\s*=\s*0x[0-9a-fA-F]+/offset = 0x380000/' \
      -e '/"Storage"/,/}/ s/size\s*=\s*0x[0-9a-fA-F]+/size = 0x480000/' \
      "$PART_FILE"

    echo ">>> Updated $PART_FILE:"
    cat "$PART_FILE"
  else
    echo "ERROR: $PART_FILE not found!"
    exit 1
  fi

  # Unlock any 256KB (0x40000 / 262144) max size check in user/rc and mtd_storage.sh
  grep -rl "0x40000" padavan-ng/trunk/user/rc/ padavan-ng/trunk/user/shared/ | xargs -r sed -i 's/0x40000/0x480000/g'
  sed -i 's/262144/4718592/g' padavan-ng/trunk/user/scripts/mtd_storage.sh
fi
