# 伺服器指令與操作

Astroneer 伺服器主控台指令與日常操作的完整說明。架設方式見 [README](README.md)。

指令內容依據 [AstroTuxLauncher](https://github.com/birdhimself/AstroTuxLauncher) v1.1.13 的原始碼整理（2026-12），並依實際使用修正。目前映像檔裡的啟動器是 v1.1.11，如有差異，可在主控台輸入 `help` 確認。

## 目錄

- [進入與離開主控台](#進入與離開主控台)
- [指令總覽](#指令總覽)
- [伺服器資訊](#伺服器資訊)
- [存檔管理](#存檔管理)
- [玩家管理](#玩家管理)
- [白名單](#白名單)
- [關閉與重啟](#關閉與重啟)
- [Docker 操作](#docker-操作)
- [常見操作流程](#常見操作流程)
- [設定檔位置](#設定檔位置)

## 進入與離開主控台

主控台是啟動器的命令列，可以下指令給執行中的伺服器。

```bash
cd ~/astroneer-server
docker attach astroneer
```

進入後畫面不會有任何提示，直接輸入指令並按 Enter 即可。可以先按一次 Enter，或輸入 `help` 確認有沒有反應。

離開時依序按 **`Ctrl+P`、`Ctrl+Q`**。

> **不要按 `Ctrl+C`。** 這會直接關閉伺服器，而且不會存檔。

只想看輸出、不打算下指令時，改用 `docker compose logs -f`，在這個畫面按 `Ctrl+C` 只會離開 log。

### 名稱有空格時

玩家或存檔名稱有空格時，要用引號包起來：

```text
kick "Some Player"
```

## 指令總覽

| 指令 | 用途 |
|---|---|
| `help [指令] [子指令]` | 顯示說明 |
| `info` | 伺服器狀態 |
| `list [類別]` | 列出線上玩家 |
| `savegame save [名稱]` | 立即存檔 |
| `savegame list` | 列出所有存檔 |
| `savegame load <名稱>` | 切換存檔 |
| `savegame new [名稱]` | 開新存檔（在 Wine 下會當掉，見下文） |
| `kick <玩家>` | 踢出玩家 |
| `player get <玩家>` | 查詢玩家資料 |
| `player set <玩家> <類別>` | 設定玩家權限 |
| `whitelist enable` | 開啟白名單 |
| `whitelist disable` | 關閉白名單 |
| `whitelist status` | 查詢白名單狀態 |
| `shutdown` | 存檔並關閉遊戲伺服器，容器不一定會自動重啟 |
| `restart` | 尚未實作，沒有作用 |

`<>` 是必填，`[]` 是選填。`<玩家>` 可以填名稱或 GUID。

## 伺服器資訊

### `info`

```text
info
```

會顯示：

| 項目 | 說明 |
|---|---|
| Build | 伺服器版本，要和玩家的遊戲版本相同 |
| Server URL | 玩家加入用的位址 |
| Owner | 擁有者名稱 |
| Has Password | 是否設有密碼 |
| Whitelist | 白名單是否開啟 |
| Creative Mode | 是否為創造模式 |
| Save Game | 使用中的存檔 |
| Players | 人數與上限。這個數字不準，沒有人在線時也可能顯示 `4/8`，要看線上玩家請用 `list` |
| Average FPS | 伺服器平均 tick，有人在線時上限 30，沒人時約 3 |

剛啟動時可能顯示 `Server information not available right now`，等幾秒再試。

**有人在線時 Average FPS 明顯低於 30**，代表伺服器處理不過來，玩家會感到延遲。常見原因是記憶體不足或地形改動太多。

### `list`

```text
list
list admin
```

只會列出**目前在線**的玩家，格式為 `名稱(GUID)`。可以加類別篩選：

| 類別 | 說明 |
|---|---|
| `all` | 全部（預設） |
| `owner` | 擁有者 |
| `admin` | 管理員 |
| `whitelisted` | 白名單成員 |
| `unlisted` | 一般玩家 |
| `blacklisted` | 已封鎖的玩家 |

## 存檔管理

存檔檔案位於 `saved/SaveGames/`，副檔名為 `.savegame`。

### `savegame save`

```text
savegame save
savegame save BEFORE_UPDATE
```

- 不加名稱：立即存到目前的存檔。
- 加上名稱：另存成該名稱，可以當作手動備份點。

看到 `Saving the game...` 代表指令已送出，**實際寫入需要幾秒**，不要馬上關伺服器。

伺服器預設每 15 分鐘自動存檔，間隔可在 `AstroServerSettings.ini` 的 `AutoSaveGameInterval` 調整，單位為秒。

**每個存檔名稱只會保留最新的一個檔案。** 檔名後面的時間是最後存檔時間（UTC），每次存檔都會取代舊檔。載入舊存檔後繼續玩，也會蓋掉它。要保留某個時間點，請複製整個 `saved/`。

伺服器另外會每 2 小時備份到 `saved/Backup/SaveGames/`（`BackupSaveGamesInterval`），但同樣只留最新一份，不能取代手動備份。

### `savegame list`

```text
savegame list
```

列出所有存檔、日期，以及是否為創造模式存檔。

### `savegame load`

```text
savegame load SAVE_2
```

切換到指定存檔。限制如下：

- 名稱必須是 `savegame list` 裡有的。
- 不能載入目前正在使用的存檔。
- 切換前先 `savegame save`，避免遺失目前存檔的進度。
- 存檔名稱請用英文、數字和底線。中文名稱會顯示成 `??????`，不方便下指令。

切換會重新載入世界。如果要載入的存檔裡有人在窄地道等放不下角色的地方，他登入後會出現在太空站，見 [登入後出現在太空站](LOGIN_SPAWN.md)。

### `savegame new`

```text
savegame new
```

> **不要用。** 啟動器原始碼註明這個指令在 Wine 下會讓伺服器當掉。

改用以下任一種方式開新存檔：

- 擁有者進遊戲，到 Server admin > Manage game session > Start a new game。
- 停止伺服器，把 `AstroServerSettings.ini` 的 `ActiveSaveFileDescriptiveName` 改成新的名稱再啟動。用來切換到**已經存在**的存檔時確認有效，用來開新存檔則還沒驗證，改之前先備份。

## 玩家管理

### `kick`

```text
kick SomePlayer
kick 0123456789ABCDEF
```

把玩家踢出伺服器，玩家之後還能重新加入。要永久阻擋請用 `player set ... blacklisted`。

只能踢目前在線的玩家。

### `player get`

```text
player get SomePlayer
```

顯示玩家的名稱、GUID、類別和是否在線。玩家需要至少加入過一次。

### `player set`

```text
player set SomePlayer admin
player set SomePlayer blacklisted
player set SomePlayer unlisted
```

| 類別 | 權限 |
|---|---|
| `admin` | 管理員，可以使用遊戲內的 Server admin 分頁 |
| `whitelisted` | 白名單成員，白名單開啟時仍可加入 |
| `unlisted` | 一般玩家（預設） |
| `blacklisted` | 封鎖，無法加入 |

擁有者不能用這個指令設定，要改擁有者請見 README 的「修改設定」。

玩家需要至少加入過一次，伺服器才找得到。

## 白名單

開啟後，只有 `whitelisted`、`admin` 和擁有者可以加入。

```text
whitelist status
whitelist enable
whitelist disable
```

**開啟前先把要保留的玩家設成 `whitelisted`**，否則他們會進不來：

```text
player set FriendA whitelisted
player set FriendB whitelisted
whitelist enable
```

## 關閉與重啟

### `shutdown`

```text
savegame save
shutdown
```

讓遊戲伺服器自行關閉，比 `docker compose stop` 的強制結束安全。**關閉時會自動存檔**，已從存檔時間確認過。重要進度仍建議先手動存一次。

**容器不一定會自動重新啟動。** 雖然 `compose.yml` 設定了 `restart: unless-stopped`，但啟動器有時會停在 `Goodbye!` 沒有退出，容器就一直維持執行中，遊戲卻已經關閉。

要重啟的話，在 log 看到下面兩行後：

```text
Dedicated Server shut down gracefully
Goodbye!
```

如果幾秒內沒有開始重新啟動，就執行：

```bash
docker compose restart
```

這時遊戲已經存檔並關閉，重啟容器不會影響存檔。啟動時會檢查遊戲更新。

要完全停止的話，接著執行：

```bash
docker compose stop
```

### `restart`

尚未實作，輸入後只會顯示警告。要重啟請用上面的 `shutdown`，必要時再執行 `docker compose restart`。

## Docker 操作

以下指令在 repo 目錄執行。

| 動作 | 指令 |
|---|---|
| 啟動 | `docker compose up -d` |
| 停止（先存檔） | `docker compose stop` |
| 啟動已停止的容器 | `docker compose start` |
| 看即時 log | `docker compose logs -f` |
| 看最近 100 行 log | `docker compose logs --tail 100` |
| 查詢狀態 | `docker compose ps` |
| 查詢資源用量 | `docker stats --no-stream astroneer` |
| 進入主控台 | `docker attach astroneer` |
| 更新映像檔 | `docker compose pull && docker compose up -d` |

`docker stats` 的 CPU% 以單一執行緒為 100%。長時間卡在 100% 左右，可能是伺服器單核到頂。

伺服器本身不會輸出 log，`saved/Logs/` 是空的。能看的只有啟動器的紀錄，也就是 `docker compose logs` 的內容。

## 常見操作流程

### 每日關機或維護

先請大家在地面空曠處離線，避免下次登入時[出現在太空站](LOGIN_SPAWN.md)。

```text
docker attach astroneer
savegame save
（等幾秒）
Ctrl+P、Ctrl+Q
```

```bash
docker compose stop
```

### 遊戲改版

1. 請所有玩家在地面空曠處下線。
2. 主控台輸入 `savegame save BEFORE_UPDATE`，保留改版前的存檔。
3. 停止並備份：

   ```bash
   docker compose stop
   sudo cp -a saved "saved.bak-$(date +%F-%H%M)"
   docker compose start
   docker compose logs -f
   ```

4. 確認 log 中 `Started Dedicated Server process` 後面的版本，和遊戲主選單相同。
5. 進遊戲確認存檔正常。

### 封鎖搗亂的玩家

```text
list
player set BadPlayer blacklisted
kick BadPlayer
```

### 給朋友管理員權限

朋友先加入一次伺服器，再輸入：

```text
player set FriendName admin
```

### 切換到另一個存檔

```text
savegame save
savegame list
savegame load SAVE_2
```

## 設定檔位置

| 檔案 | 路徑 | 內容 |
|---|---|---|
| 伺服器設定 | `saved/Config/WindowsServer/AstroServerSettings.ini` | 名稱、密碼、擁有者、存檔、自動存檔間隔 |
| 引擎設定 | `saved/Config/WindowsServer/Engine.ini` | port |
| 存檔 | `saved/SaveGames/` | `.savegame` 檔案 |
| 自動備份 | `saved/Backup/SaveGames/` | 每 2 小時更新，每個存檔只留一份 |

修改設定檔前要先存檔並停止伺服器，伺服器執行中的修改會被蓋掉。由容器建立的檔案（例如存檔）要用 `sudo` 才能修改。
