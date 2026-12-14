#!/usr/bin/env bash
# 生成分发产物的 SHA256SUMS 清单，供 distribution/bootstrap.ps1 校验。
#
# 用法:
#   bash distribution/gen_sha256sums.sh <产物目录>
#
# 产物目录需含 lycore.exe 与 packs.zip（即服务器 /var/www/lyco-dl/ 的内容）。
# 输出 <产物目录>/SHA256SUMS，格式兼容 GNU sha256sum 与 bootstrap.ps1 的解析：
#   <64 位十六进制>  <文件名>
#
# 发布流程：scp 产物上服务器后，必须把本脚本生成的 SHA256SUMS 一并上传，
# 否则小白脚本会进入「旧服务器兼容模式」（警告但不校验）。
set -euo pipefail

dir="${1:-}"
if [[ -z "$dir" || ! -d "$dir" ]]; then
  echo "用法: bash distribution/gen_sha256sums.sh <产物目录>" >&2
  exit 2
fi
cd "$dir"

mapfile -t artifacts < <(find . -maxdepth 1 -type f \
  \( -name 'lycore.exe' -o -name 'packs.zip' \) -printf '%f\n' | sort)

if [[ ${#artifacts[@]} -eq 0 ]]; then
  echo "产物目录里没有 lycore.exe / packs.zip，拒绝生成空清单" >&2
  exit 3
fi

{
  echo "# lyco-dl 分发产物校验清单（由 distribution/gen_sha256sums.sh 生成）"
  echo "# bootstrap.ps1 会对每个列出的文件做 SHA256 校验，不符即拒绝安装。"
  for f in "${artifacts[@]}"; do
    sha256sum "$f"
  done
} > SHA256SUMS

echo "已生成: $(pwd)/SHA256SUMS"
cat SHA256SUMS
