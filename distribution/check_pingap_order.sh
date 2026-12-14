#!/usr/bin/env bash
# 校验 pingap 配置里 [locations.lyco_dl] 必须排在 [locations.lyco] 之前。
#
# 为什么是硬约束（issue #12 第 5 条）：
#   pingap 按 locations 声明顺序做**前缀匹配**，`lyco` 是 `lyco_dl` 的前缀；
#   一旦 `lyco` 在前，`/lyco-dl/...` 会被它先吞掉，分发点静默 404/走错插件。
#   过去只靠 README 一句话 + 人记，改错无测试保护。本脚本把这条隐性不变量
#   变成可执行判据：配置顺序错了就非零退出（可挂 CI / 上线前 preflight）。
#
# 用法:
#   bash distribution/check_pingap_order.sh /etc/pingap.toml
#   bash distribution/check_pingap_order.sh            # 默认 /etc/pingap.toml
#
# 退出码: 0 = 顺序正确（或缺少相关 location → 无前缀冲突，PASS）
#         2 = 参数/文件错误
#         3 = lyco 排在 lyco_dl 之前（顺序错误）
set -euo pipefail

conf="${1:-/etc/pingap.toml}"
if [[ ! -f "$conf" ]]; then
  echo "pingap 配置文件不存在: $conf" >&2
  echo "用法: bash distribution/check_pingap_order.sh <pingap.toml>" >&2
  exit 2
fi

# 逐行扫描 [locations.<name>] 表头，取首次出现行号。
# 判据刻意窄：只认完整表头行（允许前后空白 + 行尾注释），不猜多行/内联写法。
# 先剥行尾注释，避免注释里的假表头干扰；逐字处理，不依赖 TOML 库。
read -r dl_line lyco_line < <(awk '
  {
    line = $0
    sub(/#.*/, "", line)
    if (line ~ /^[[:space:]]*\[locations\.[A-Za-z0-9_-]+\][[:space:]]*$/) {
      name = line
      sub(/^[[:space:]]*\[locations\./, "", name)
      sub(/\][[:space:]]*$/, "", name)
      if (name == "lyco_dl" && dl == 0)    dl = NR
      if (name == "lyco"    && plain == 0) plain = NR
    }
  }
  END { print dl+0, plain+0 }
' "$conf")

if (( dl_line == 0 && lyco_line == 0 )); then
  echo "PASS: $conf 未定义 locations.lyco*，无需顺序检查"
  exit 0
fi
if (( dl_line == 0 )); then
  echo "PASS: $conf 仅有 [locations.lyco]（无 lyco_dl 前缀冲突），无需顺序检查"
  exit 0
fi
if (( lyco_line == 0 )); then
  echo "PASS: $conf 仅有 [locations.lyco_dl]（无 lyco 抢先匹配）"
  exit 0
fi

if (( dl_line < lyco_line )); then
  echo "PASS: $conf 中 [locations.lyco_dl] (L$dl_line) 在 [locations.lyco] (L$lyco_line) 之前，前缀不会误吞"
  exit 0
fi

echo "FAIL: $conf 中 [locations.lyco] (L$lyco_line) 排在 [locations.lyco_dl] (L$dl_line) 之前" >&2
echo "      /lyco-dl/... 会被 lyco 前缀抢先匹配 → 静态产物 404/走错插件" >&2
echo "      修复：把 [locations.lyco_dl] 整段移到 [locations.lyco] 之前，reload pingap 后重跑本脚本" >&2
exit 3
