# claude-code-statusline

Claude Code のステータスラインに、使用率・レート制限・差分行数・ブランチ名を表示するスクリプトです。

<!-- スクリーンショットを追加したら以下のコメントを外してください -->
<!-- ![screenshot](screenshots/example.png) -->

## 表示される情報

- **モデル名** — 使用中のモデル（Opus 4.6 など）
- **ctx** — コンテキストウィンドウの使用率（色付き: 緑→黄→赤）
- **diff** — セッション中の追加/削除行数
- **br** — 現在の Git ブランチ名
- **5h / 7d** — レート制限の使用率（プログレスバー + リセット時刻）

### 色分け

| 使用率 | 色 |
|--------|-----|
| 0〜49% | 緑 |
| 50〜79% | 黄 |
| 80%〜 | 赤 |

## 必要な環境

- **Claude Code v2.1.80 以降**（`rate_limits` フィールドが必要）
- **bash**（Git Bash でも動作します）
- **Node.js**（JSON の処理に使用）

## インストール

### 1. スクリプトをダウンロード

```bash
curl -o ~/.claude/statusline-command.sh https://raw.githubusercontent.com/ykoba/claude-code-statusline/main/statusline-command.sh
```

### 2. settings.json に追加

`~/.claude/settings.json` に以下を追加してください。

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

### 3. Claude Code を再起動

設定が反映されます。

## カスタマイズ

### タイムゾーン

スクリプト冒頭の `TIMEZONE` を変更してください。

```bash
# ---------- Settings ----------
TIMEZONE="Asia/Tokyo"    # ← ここを変更
```

### 色の変更

`# ---------- ANSI Colors ----------` セクションの RGB 値を変更してください。

```bash
GREEN=$'\e[38;2;151;201;195m'     # 使用率 低
YELLOW=$'\e[38;2;229;192;123m'    # 使用率 中
RED=$'\e[38;2;224;108;117m'       # 使用率 高
```

### 色分けのしきい値

`color_for_pct()` 関数内の数値を変更してください。

```bash
if [ "$ipct" -ge 80 ]; then    # ← 赤になるライン
  ...
elif [ "$ipct" -ge 50 ]; then  # ← 黄になるライン
```

## 動作確認済み環境

- Windows 11 + Git Bash
- Claude Code v2.1.80

macOS / Linux でも動作するはずですが、未検証です。動作報告は Issue で歓迎します。

## Credits

- [loadbalance-sudachi-kun/claude-code-statusline](https://github.com/loadbalance-sudachi-kun/claude-code-statusline) をベースにしています

## License

MIT
