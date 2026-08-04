# AIBar

macOS 選單列工具，用來查看 Codex 與多個 Claude Code 帳號的剩餘額度。

A macOS menu bar app for checking local Codex usage and multiple Claude Code account quotas.

支援多個 Claude Code 帳號監看，可在選單列與彈出視窗查看各帳號剩餘額度。

![AIBar 用量總覽](assets/usage-overview.png)

![AIBar 帳號設定](assets/account-settings.png)

## 功能重點

- 在 macOS 選單列顯示 Codex 與 Claude Code 剩餘額度
- 支援多個 Claude Code 帳號，可用 email 區分各帳號
- 可只顯示 Codex、只顯示 Claude，或同時顯示兩者
- 可拖曳卡片調整 Codex / Claude 帳號顯示順序
- 選單列版面可切換「數字」與「精簡」；精簡版面只顯示單一狀態圖示，預設仍是「數字」
- 可設定登入 macOS 時自動啟動 AIBar
- 設定與快取保存在本機；額外 Claude 帳號只向 Claude 官方查詢額度

## 環境要求

- macOS 13 或更新版本
- 若要從原始碼建置：Swift 5.9 相容工具鏈，或 Xcode Command Line Tools
- Codex：Codex CLI，或會寫入本機 `$CODEX_HOME/sessions/**/*.jsonl` 的 Codex / ChatGPT desktop app
- Claude：要監看的帳號需先用 Claude Code CLI 登入過一次

只登入 Claude Desktop 不足以提供 Claude Code 官方額度；AIBar 需要讀到 Claude Code CLI 在本機儲存的登入資訊。

## 多帳號（Claude）

從彈出視窗右下角的人像按鈕開啟「帳號設定」來管理要監看的 Claude 帳號。

- **監看中**：預設 Claude Code 帳號會自動出現並自動查詢額度，標示為「自動」；不需要時可按 `✕` 移除，AIBar 會記住這個選擇。
- **加入其他帳號**：AIBar 會列出這台 Mac 上其他已登入 Claude Code 的帳號，按 `+` 即可加入。
- **登入新帳號**：開啟終端機與瀏覽器，用獨立設定資料夾登入新的 Claude Code 帳號。
- **選擇資料夾**：手動指定放在非慣例位置的 `CLAUDE_CONFIG_DIR`。

有兩個以上 Claude 帳號時，卡片會以 email 區分；選單列則顯示所有帳號中最低的剩餘百分比，方便先看到最接近用完的帳號。

## 選單列版面

彈出視窗的「版面」可切換選單列項目的顯示方式，預設是「數字」。

- **數字**：原本的多行讀數，最多兩行，每行是圖示、代號與剩餘百分比。
- **精簡**：只顯示單一狀態圖示，選單列寬度固定約 22px。圖示平常是長條圖；當目前可見帳號中最低剩餘額度為 20% 或更低，或這次讀取出現錯誤時，會換成警告圖示。

兩種版面都不影響彈出視窗的卡片內容：把滑鼠停在選單列項目上仍會看到完整讀數，點一下也照樣打開彈出視窗。

## 登入時自動啟動

彈出視窗的「啟動」開關可設定登入 macOS 時自動啟動 AIBar。這個開關直接反映 macOS 自己的登入項目紀錄（`SMAppService`），AIBar 不另外保存狀態，每次打開彈出視窗都會重新讀取一次。

- 若系統回報需要核准，開關右側會出現「前往系統設定」，可直接跳到「系統設定 > 一般 > 登入項目」核准 AIBar；核准後才會生效。
- 若系統找不到此登入項目，會提示重新啟動 AIBar 後再試。
- 開啟或關閉失敗時，開關下方會顯示系統回報的原因。

## 從原始碼建置

```sh
scripts/build_app.sh
```

產出的 app bundle 會在：

```text
dist/AIBar.app
```

建置腳本最後會對 `dist/AIBar.app` 做 ad-hoc 簽章（`codesign --force --sign -`），並用 `codesign --verify --deep --strict` 驗證簽章結果。

## 資料來源與同步

- Codex CLI / ChatGPT desktop app：讀取 `$CODEX_HOME/sessions/**/*.jsonl`（預設 `~/.codex/sessions/**/*.jsonl`）裡的 `token_count` 事件與 rate-limit metadata。AIBar 會以 `100 - used_percent` 顯示剩餘額度。
- Claude Code 預設帳號：只要 macOS Keychain 裡有登入憑證，AIBar 就會自動向 Claude 官方查詢剩餘額度，不需任何設定。若同時有 `statusLine` hook 寫出的 `~/.ai-usage/claude-status/*.json`，也會一併採用。
- Claude Code 額外帳號：透過「帳號設定」加入後，AIBar 會使用該帳號在 macOS Keychain 裡的 Claude Code 登入憑證向 Claude 官方查詢剩餘額度。
- Claude 本機備援：若尚未取得官方額度，AIBar 仍可讀取 `~/.claude/projects/**/*.jsonl` 裡的 token usage，但不會用它推估官方剩餘百分比。

AIBar 每 60 秒自動重讀一次本機資料；打開彈出視窗或按 Reload 會立即重讀一次。Reload 只會重讀本機資料，不會主動讓 Codex / Claude 產生新的額度快照。

## 狀態文字

- `待更新`：重置時間已過，但本機來源尚未產生新的 rate-limit 記錄。
- `未同步`：尚未取得官方額度快照；AIBar 不會用本機 token usage 推估百分比。
- `顯示上次同步值`：官方查詢或憑證刷新暫時失敗；AIBar 會保留最後一次成功同步的值並在卡片標示原因。

## Claude 額度顯示說明

AIBar 只會把 Claude Code 官方回傳的額度顯示成剩餘百分比。若目前沒有可用的官方額度資料，畫面會顯示 `未同步`。

預設帳號只要在這台 Mac 上登入過 Claude Code，AIBar 就會直接向官方查詢額度，因此用 Claude 桌面版或網頁版也會持續更新，不需要開著 Claude Code CLI。若不想讓 AIBar 查詢預設帳號，可在「帳號設定」把該筆移除；這個選擇會記錄在 `~/.ai-usage/claude-default-optout`，不會在下次重整時自動加回，之後想恢復再從「加入其他帳號」按 `+` 即可。

`statusLine` hook 屬於選用的補充來源，它額外提供 context window 與 session 花費等資訊，但只在互動式 Claude Code TUI 裡才會產生快照，因此不裝也不影響額度更新。

官方 usage API 有限流保護。遇到 HTTP 429 時，AIBar 會遵守回應的 `Retry-After`（實測可達約 1 小時）暫停查詢，期間保留最後一次成功同步的值並標示「限流」，避免在懲罰時間內重試而讓限流一直延續。

透過「加入監看」加入的 Claude 帳號，AIBar 會用該帳號的 Claude Code 登入憑證查詢官方額度。若查詢暫時失敗，AIBar 會顯示上次成功同步的值與提示，不會用其他來源補上看似精準但不可靠的百分比。

## 進階：預設帳號 statusline hook

額度更新不需要這個 hook。若想額外取得 context window 與 session 花費等資訊，可安裝 statusline hook：

```sh
scripts/install_claude_statusline.sh
```

這支安裝腳本需要 `python3`。

若你用不同 `CLAUDE_CONFIG_DIR` 管理其他 Claude Code 設定資料夾，也可以手動替該資料夾安裝 hook：

```sh
CLAUDE_CONFIG_DIR="$HOME/.claude-work" scripts/install_claude_statusline.sh
```

如果要替 statusline 顯示的帳號指定名稱，啟動 Claude Code 時帶上 `AI_USAGE_CLAUDE_ACCOUNT`：

```sh
AI_USAGE_CLAUDE_ACCOUNT=個人 claude
AI_USAGE_CLAUDE_ACCOUNT=工作 CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude
```

Claude Code 只會在 session 收到第一個 API response 後送出 `rate_limits`，所以安裝 hook 後需要送出一則訊息，AIBar 才會看到新的官方額度快照。
