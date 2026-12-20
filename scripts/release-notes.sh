#!/bin/bash
set -euo pipefail
previous=${1:-}
range=HEAD
if [[ -n "$previous" ]]; then
  range="$previous..HEAD"
  echo "## 相较于 ${previous#budsbloom-v} 的更新"
else
  echo '## 首次发布'
fi
echo
git log --reverse --no-merges --format='- %s (%h)' "$range"
if [[ -n "$previous" ]]; then
  echo
  echo "[查看完整差异](https://github.com/${GITHUB_REPOSITORY:-luohhua/BudsBloom}/compare/$previous...$(git rev-parse HEAD))"
fi
cat <<'NOTES'

## 下载安装

支持 macOS 14 及以上。Apple Silicon 请选择 `BudsBloom-arm64.dmg`，Intel 请选择 `BudsBloom-x86_64.dmg`。退出旧版，将应用拖入「应用程序」后启动。

应用采用临时签名，未经 Apple 公证。Intel 版本尚未在真机验证。找不到小组件时，请打开「设置 → 小组件管理」检查注册状态。
NOTES
