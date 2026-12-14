# lyco 分发管线（小白版）

目标：像 codex / claude code 桌面端一样「下载 → 就能用」，唯一区别是
lyco_agent 的模型是本地/自托管（lyco-router），记忆包（mpkg）本地拉取复用，
**不需要任何 API token，也不需要 python / node / uv 前置知识**。

## 组成

| 文件 | 作用 |
|---|---|
| `bootstrap.ps1` | 小白一键脚本：下载 lycore.exe → **SHA256 校验** → 写用户 PATH → 展开 mpkg 包 → 冒烟 |
| `index.html` | 分发点落地页 |
| （CI 产物）`lycore.exe` | Rust 单文件二进制，唯一运行时是 Windows 本身 |
| （CI 产物）`packs.zip` | `packs/` 目录打 zip，随脚本展开 |
| （发布产物）`SHA256SUMS` | 由 `gen_sha256sums.sh` 生成；bootstrap.ps1 据此校验，哈希不符拒绝安装 |

## 分发点

`https://lain42.top/lyco-dl/`（pingap directory 插件 → `/var/www/lyco-dl`）

小白入口（PowerShell 一行）：

```
powershell -ExecutionPolicy ByPass -c "irm https://lain42.top/lyco-dl/bootstrap.ps1 | iex"
```

## 服务器侧（lain42.top，root@）

- pingap 配置：`/etc/pingap.toml` 里 `[locations.lyco_dl]` + `[plugins.lyco_dir]`，
  `lyco_dl` 在 locations 数组中排在 `lyco` **之前**（防前缀误吞）；改完 autoreload 生效。
  **不要靠人记**：每次改完/上线前跑 `bash distribution/check_pingap_order.sh /etc/pingap.toml`，
  rc=3 即顺序错了（`lyco` 会抢先吞掉 `/lyco-dl/...`）。CI 的 `pingap location 顺序判据自查`
  job 用正反样例保证这条判据本身不退化。
- 文件根：`/var/www/lyco-dl/`（lycore.exe、packs.zip、bootstrap.ps1、index.html）。
- 备份：`/etc/pingap.toml.bak-*`（改动前的时间戳备份，回滚直接覆盖还原）。

## 更新流程（发新版本时）

1. CI（build.yml）跑 `Build & Test` → 下载 artifact `lycore-x86_64-pc-windows-msvc`
2. `packs/` 打 zip（保留顶层 `lab-python-env/` 目录结构）
3. **生成校验清单**：把 `lycore.exe` 和 `packs.zip` 放到同一临时目录，跑
   `bash distribution/gen_sha256sums.sh <临时目录>`，产出 `SHA256SUMS`
4. scp 上服务器 `/var/www/lyco-dl/`（覆盖 lycore.exe / packs.zip，**并上传 SHA256SUMS**）
5. 冒烟（HTTP + 哈希两道）：
   - `curl -fsSL https://lain42.top/lyco-dl/lycore.exe -o /dev/null -w '%{http_code} %{size_download}\n'`
   - `cd /var/www/lyco-dl && sha256sum -c SHA256SUMS`（全部 OK 才算发布成功）
6. （推荐）在 Windows 真机跑一次小白入口，确认 `sha256 OK` 提示与菜单自举冒烟

> ⚠️ **必须上传 `SHA256SUMS`**：bootstrap.ps1 在清单不存在时会打印警告并「兼容放行」（为了不让老用户装不上），
> 只有清单存在才强制校验。漏传清单 = 安全校验等于没开。发布后确认 `curl -I .../SHA256SUMS` 返回 200。
