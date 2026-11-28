#!/bin/bash
# 编译并把 Cardino 安装到已连接的 iPhone。
#
# 个人参数放在 Scripts/local.env（已在 .gitignore 中，不会提交）：
#   TEAM_ID=ABCDE12345
#   BUNDLE_ID=com.yourname.cardino
# 也可以直接用环境变量传入：
#   TEAM_ID=ABCDE12345 BUNDLE_ID=com.yourname.cardino bash Scripts/install.sh
set -uo pipefail
cd "$(dirname "$0")/.."

if [ -f Scripts/local.env ]; then
  set -a
  # shellcheck disable=SC1091
  . Scripts/local.env
  set +a
fi

TEAM_ID="${TEAM_ID:-}"
BUNDLE_ID="${BUNDLE_ID:-com.example.cardino}"
SCHEME="Cardino"

if [ -z "${TEAM_ID}" ]; then
  cat <<'EOT'
✗ 还没有配置 TEAM_ID。

  在 Xcode → Settings → Accounts 里能看到 Team ID（10 位，如 ABCDE12345）。
  然后创建 Scripts/local.env：

    TEAM_ID=ABCDE12345
    BUNDLE_ID=com.yourname.cardino

EOT
  exit 1
fi

echo "▸ 查找已连接的 iPhone…"
DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | grep -E 'connected|paired' | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}' | head -1)"
if [ -z "${DEVICE_ID}" ]; then
  echo "✗ 没有找到已连接的 iPhone。请用数据线连接，并在手机上点“信任”。"
  exit 1
fi
echo "  设备 UDID: ${DEVICE_ID}"

echo "▸ 检查开发者模式…"
xcrun devicectl device info details --device "${DEVICE_ID}" --json-output /tmp/cardino-device.json >/dev/null 2>&1
MODE="$(python3 -c "import json;d=json.load(open('/tmp/cardino-device.json'));print(d['result']['deviceProperties'].get('developerModeStatus','unknown'))" 2>/dev/null)"
if [ "${MODE}" != "enabled" ]; then
  cat <<'EOT'
✗ iPhone 的“开发者模式”还没打开，无法安装开发版 App。

  在 iPhone 上操作（只需一次）：
    设置 → 隐私与安全性 → 开发者模式 → 打开 → 按提示重启 → 重启后再确认一次
EOT
  exit 2
fi

echo "▸ 编译（首次会自动创建开发证书与描述文件，可能弹出钥匙串授权，请点“始终允许”）…"
xcodebuild -project Cardino.xcodeproj -scheme "${SCHEME}" -configuration Debug \
  -destination "id=${DEVICE_ID}" -derivedDataPath .build \
  DEVELOPMENT_TEAM="${TEAM_ID}" PRODUCT_BUNDLE_IDENTIFIER="${BUNDLE_ID}" \
  -allowProvisioningUpdates build \
  | tail -20
if [ "${PIPESTATUS[0]}" -ne 0 ]; then
  echo "✗ 编译/签名失败：检查 Team ID、Bundle ID 是否唯一，或在 Xcode 里选好 Team 后 Cmd+R。"
  exit 3
fi

APP=".build/Build/Products/Debug-iphoneos/${SCHEME}.app"
echo "▸ 安装到手机…"
xcrun devicectl device install app --device "${DEVICE_ID}" "${APP}"

echo "▸ 启动…"
xcrun devicectl device process launch --device "${DEVICE_ID}" "${BUNDLE_ID}" 2>&1 | tail -3

echo "✓ 完成。首次打开若提示“未受信任的开发者”，在手机上："
echo "  设置 → 通用 → VPN 与设备管理 → 开发者 App → 信任"
