# Astroneer 專用伺服器

用 Docker 在 Linux 上架設 Astroneer 專用伺服器的設定與操作紀錄。

官方只提供 Windows 版伺服器，這裡使用 [birdhimself/astroneer-docker](https://github.com/birdhimself/astroneer-docker)，透過 Wine 執行。遊戲伺服器檔案會在容器啟動時從 Steam 下載，不包含在這個 repo 裡。

已測試環境：Ubuntu Server 26.04、遊戲版本 1.47.12.0（2026-12）。

## 快速參考

以下指令都在 repo 目錄執行。

| 動作 | 指令 |
|---|---|
| 啟動 | `docker compose up -d` |
| 看 log | `docker compose logs -f` |
| 進入主控台 | `docker attach astroneer` |
| 離開主控台 | 依序按 `Ctrl+P`、`Ctrl+Q` |
| 手動存檔 | 在主控台輸入 `savegame save` |
| 停止 | 先手動存檔，再執行 `docker compose stop` |

**停止或重啟前一定要先手動存檔。** 原因見[存檔與停止](#存檔與停止)。

完整的主控台指令與操作流程見 [COMMANDS.md](COMMANDS.md)。登入後出現在太空站的原因與處理見 [LOGIN_SPAWN.md](LOGIN_SPAWN.md)。

## 需求

- Docker 與 Docker Compose
- 可用記憶體約 6 GB，硬碟空間約 15 GB
- 公開 IPv4，以及可以設定 port forwarding 的路由器

## 檔案

| 檔案 | 用途 |
|---|---|
| `compose.yml` | 容器設定 |
| `AstroServerSettings.example.ini` | 伺服器設定範本 |
| `backup.sh` | 自動備份腳本 |
| `backups/` | 自動備份，不進版控 |
| `saved/` | 存檔與實際設定，不進版控 |
| `COMMANDS.md` | 主控台指令與操作流程 |
| `LOGIN_SPAWN.md` | 登入後出現在太空站的原因與處理 |

`saved/Config/WindowsServer/AstroServerSettings.ini` 含有伺服器密碼、遠端管理密碼和公開 IP，不要 commit。

## 首次架設

### 1. 建立設定檔

```bash
mkdir -p saved/Config/WindowsServer
cp AstroServerSettings.example.ini saved/Config/WindowsServer/AstroServerSettings.ini
nano saved/Config/WindowsServer/AstroServerSettings.ini
```

| 設定 | 說明 |
|---|---|
| `PublicIP` | 公開 IPv4，可用 `curl -4 ifconfig.me` 查詢。不能填網域或區網 IP |
| `ServerName` | 伺服器名稱 |
| `ServerPassword` | 加入密碼，不要和其他帳號共用 |
| `OwnerName` | 擁有者的 Steam 顯示名稱 |
| `OwnerGuid` | 首次設定填 `0`，擁有者加入後會自動填入 |
| `ActiveSaveFileDescriptiveName` | 使用中的存檔名稱 |

沒寫到的設定會在啟動時補上預設值。

### 2. 設定路由器

| 外部 port | 內部 port | 協定 | 內部 IP |
|---|---|---|---|
| 7777 | 7777 | UDP | 伺服器的區網 IP |

不要開放 TCP 1234，那是遠端管理用的 port。

### 3. 啟動

```bash
docker compose pull
docker compose up -d
docker compose logs -f
```

第一次要下載遊戲檔案，約需 4 分鐘。看到 `Dedicated Server ready!` 即啟動完成。按 `Ctrl+C` 只會離開 log，不會停止伺服器。

### 4. 取得擁有者權限

擁有者要第一個加入伺服器。成功後，遊戲裡會有 Server admin 分頁可用。

如果卡在第一個任務，到 Server admin > Manage game session > Start a new game 開新遊戲。

## 加入伺服器

在遊戲主選單的 Dedicated Server 分頁新增：

```text
<公開IP>:7777
```

- 在家和在外都用公開 IP。遊戲不支援網域，也不能用區網 IP。
- 在家裡連線需要路由器支援 NAT loopback。
- 所有玩家的遊戲版本必須和伺服器相同。
- 伺服器預設開啟加密。玩家的 `Engine.ini` 如果加過 `net.AllowEncryption=False`，要移除才連得上。

## 存檔與停止

伺服器每 15 分鐘自動存檔，每個存檔名稱只保留最新的一份。這個容器不會處理 Docker 的停止訊號，`docker compose stop` 會在 10 秒後強制關閉它，而且不會存檔，所以要先手動存：

1. 執行 `docker attach astroneer`
2. 輸入 `savegame save`，看到 `Saving the game...` 後等幾秒
3. 依序按 `Ctrl+P`、`Ctrl+Q` 離開。不要按 `Ctrl+C`，那會關閉伺服器
4. 執行 `docker compose stop`

## 備份與還原

### 自動備份

`compose.yml` 裡的 `backup` 服務每 30 分鐘把使用中的存檔和 `AstroServerSettings.ini` 備份到 `backups/<日期_時間>/`，不需要停止伺服器。內容沒有變動就略過。

第一次使用前先建立資料夾，再啟動：

```bash
mkdir -p -m 700 backups
docker compose up -d backup
```

資料夾擁有者要是 UID 1000，不同的話請改 `compose.yml` 的 `user:`。

| 設定 | 預設 | 說明 |
|---|---|---|
| `INTERVAL` | 1800 | 檢查間隔，單位為秒 |
| `KEEP_ALL_DAYS` | 2 | 這幾天內每份都保留 |
| `KEEP_DAILY_DAYS` | 14 | 這幾天內每天保留最後一份，更舊的刪除 |

改完 `compose.yml` 後執行 `docker compose up -d backup`。

```bash
docker compose logs backup                         # 看備份紀錄
docker compose exec backup sh /backup.sh once      # 立即備份一次
```

備份和存檔在同一顆硬碟上，硬碟故障時救不回來。`backups/` 裡有伺服器密碼，不要 commit。

還原其中一份，把 `<時間>` 換成資料夾名稱：

```bash
docker compose stop
sudo cp backups/<時間>/*.savegame saved/SaveGames/
docker compose start
```

伺服器會載入設定檔裡 `ActiveSaveFileDescriptiveName` 指定的存檔。還原前先把 `saved/SaveGames/` 裡同名的舊檔移到別處，避免同一個名稱有兩個檔案。

### 手動備份

備份前先照上一節存檔並停止：

```bash
sudo cp -a saved "saved.bak-$(date +%F-%H%M)"
docker compose start
```

還原時，把 `<備份>` 換成備份資料夾名稱：

```bash
docker compose stop
sudo mv saved "saved.old-$(date +%F-%H%M)"
sudo cp -a <備份> saved
docker compose up -d
```

## 更新

### 遊戲版本

容器每次啟動都會檢查並更新伺服器，但執行中不會自動更新。遊戲改版後，先存檔、停止、備份，再啟動：

```bash
docker compose start
docker compose logs -f
```

確認 log 裡的版本和遊戲主選單相同。

### 映像檔

能正常運作時不需要更新映像檔，因為它和遊戲版本無關。要更新的話，先記下目前版本，以便退回：

```bash
docker image inspect ghcr.io/birdhimself/astroneer-server:latest --format '{{index .RepoDigests 0}}'
```

存檔、停止並備份後：

```bash
docker compose pull
docker compose up -d
```

新版有問題時，把 `compose.yml` 的 `image:` 改成剛才記下的內容，再執行 `docker compose up -d`。

## 修改設定

存檔並停止伺服器後再改，否則修改會被蓋掉：

```bash
sudo nano saved/Config/WindowsServer/AstroServerSettings.ini
docker compose start
```

更換擁有者時，把 `OwnerName` 改成新的名稱、`OwnerGuid` 改回 `0`，並讓新擁有者第一個加入。

更換 port 時，以下三處要改成同一個號碼，外部和內部 port 不能不同：

- `saved/Config/WindowsServer/Engine.ini` 的 `[URL]` 區段，`Port=`
- `compose.yml` 的 `ports:`
- 路由器的 port forwarding

## 疑難排解

### 一直重啟，顯示 `Error while updating WINE prefix`

Wine 無法啟動。先停止容器，再直接執行 Wine 確認：

```bash
docker compose stop
docker compose run --rm --entrypoint bash astroneer -c '
/opt/wine/bin/wine --version
WINEPREFIX=/tmp/pfx /opt/wine/bin/wine wineboot
echo "exit=$?"'
```

`exit=0` 為正常。`exit=139` 是 Wine 本身當掉。

2026-12 從原始碼自行 build 時遇過這個問題：基底映像檔帶到 Wine 11.20，而該版本有[啟動就當掉的問題](https://bugs.winehq.org/show_bug.cgi?id=60528)。改用現成映像檔後恢復正常：

```yaml
image: ghcr.io/birdhimself/astroneer-server:latest
```

### 啟動時顯示 `not from outside of the local network`

不一定代表外網連不到。實際架設時出現過這個警告，但從外網可以正常連線。請用下面的方法實測。

### 外網連不進來

Astroneer 使用 UDP。一般的 port 測試網站只測 TCP，顯示關閉或被過濾是正常的，不能當作依據。

在伺服器上監看封包：

```bash
sudo tcpdump -ni any udp port 7777
```

電腦改用手機熱點，在 PowerShell 執行：

```powershell
$u = New-Object Net.Sockets.UdpClient
$u.Connect("<公開IP>", 7777)
1..3 | % { [void]$u.Send([byte[]](1..10), 10); Start-Sleep 1 }
```

- 沒有封包：檢查路由器的 port forwarding，並重開路由器。
- 有封包：網路正常，檢查遊戲版本和加密設定。

從家裡測試只能確認 NAT loopback，不能證明外網可以連線。

### 用網域或區網 IP 連不到

這是遊戲的限制。伺服器以 `公開IP:port` 向官方服務註冊，玩家也必須用相同的位址才找得到。

### 登入後出現在太空站

存檔沒有壞，是伺服器在離線位置附近找不到能放人的地方。先不要換存檔，處理方式見 [LOGIN_SPAWN.md](LOGIN_SPAWN.md)。

## 參考資料

- [astroneer-docker](https://github.com/birdhimself/astroneer-docker)：Docker 映像檔
- [AstroTuxLauncher](https://github.com/JoeJoeTV/AstroTuxLauncher)：映像檔使用的啟動器原始專案
- [官方專用伺服器說明](https://astroneer.space/dedicatedserver)
- [Astroneer Server Check](https://astroservercheck.joejoetv.de/)：查詢伺服器狀態
