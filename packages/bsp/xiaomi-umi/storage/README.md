# umi 存储寿命

手机当 7×24 服务器时，UFS 的写入量比正常使用更值得关注。这里放四件事：

1. **rsyslog 过滤**（`rsyslog/10-umi-drop-systemd-debug.conf`）
   旧版 0044 DTS 的 bootargs 带 `systemd.log_level=debug systemd.log_target=kmsg`，
   systemd 的每条 debug 都进 `/dev/kmsg`，rsyslog 再写进 `/var/log/syslog`：
   实测约 **3.3 KB/s ≈ 290 MB/天**，一周能写 2 GB 以上。0044 已删掉这些
   flags；这个 drop-in 是给仍启动旧 DTB 的设备的兜底。除了 D-Bus 的
   `message type=`，还过滤了 `systemd-resolved` 的 DNS 包日志。
2. **运行时压掉 systemd debug**（`umi-log-level.service` + 三个 drop-in）
   `systemd.log_level=debug` 每个 systemd 进程都从 `/proc/cmdline` 读，所以
   PID1、`systemd-udevd`、`systemd-journald`、`systemd-resolved` 都会 debug，
   journald 仍会把这些写盘（20M 上限内反复写）。处理：
   - `umi-log-level.service` 开机执行 `systemctl log-level info`（PID1）
   - `systemd-udevd` / `systemd-journald`：`SYSTEMD_LOG_LEVEL=info`
   - `systemd-resolved`：`SYSTEMD_LOG_LEVEL=warning`
3. **UFS 磨损周检**（`umi-storage-health` + timer）
   读 `/sys/devices/platform/soc@0/1d84000.ufshc/health_descriptor/` 的
   `eol_info` / `life_time_estimation_a,b`，每周写一条到 journal 和
   `/var/lib/umi/storage-health.log`。JEDEC 编码：0x01=0-10%，0x02=10-20%，
   0x03=20-30%……100%+ 为 0x0b。
4. **挂载/轮转**（`userpatches/customize-image.sh`）
   root 加 `noatime`；`/etc/logrotate.d/rsyslog` 加 `maxsize 50M`，防止任何
   单文件日志再次涨到 GB 级。

## 设备端另外建议（一次性）

    # Docker 日志轮转（新容器生效）
    /etc/docker/daemon.json:
      "log-driver": "local",
      "log-opts": { "max-size": "10m", "max-file": "3" },
      "live-restore": true

    # 清理
    docker builder prune -f
    docker image prune -f
    journalctl --vacuum-size=20M

`mhi-efs-sync.service` 也已去掉 `-v`（原先每收/发一个 EFS 包写几行）。

## 实测（2026-11-30）

| 指标 | 改前 | 改后 |
| --- | --- | --- |
| `/var/log/syslog` | 3.3 KB/s (290 MB/天) | 30 秒 **0 字节** |
| journal 内核行 | 1750 行/30s（其中 662 行 `message type=`） | **3 行/30s** |
| 整盘写入（idle） | ~1.2 MB/s（journald debug 刷盘） | ~140 KB/s（1Panel/DSH/Docker 的应用写入） |

`/var/log/syslog.1` 曾在旧 DTB 下一周写到 2.2 GB；现在 rsyslog 过滤 +
`maxsize 50M`，即使旧 DTB 也不会再出现。

基线（2026-11-30，本机 UFS）

    eol=0x01  life_a=20-30%  life_b=10-20%

之后每周看 `journalctl -t umi-storage-health` 或
`/var/lib/umi/storage-health.log` 的变化即可。
