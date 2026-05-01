# twemoji-emoji2

Twemoji v17 を Android の `androidx.emoji2` (旧称 EmojiCompat) で扱える COLRv0 フォントとしてビルドする再現可能なパイプライン。

## なぜ存在するか

Android の Compose `Text` は、独自にロードした OpenType フォントの GSUB ligature を適用しない。Twemoji のような ZWJ シーケンス（`couple m-m`, `family m-w-g-b`, `keycap 1`, ...）は、シェイピング段階で結合されないと複数のグリフに分解されてしまう。

`androidx.emoji2` (EmojiCompat) はこの制約を、テキスト中の絵文字シーケンスを検出して PUA 単一コードポイントに置換することで回避する。そのために PUA メタデータが埋め込まれた専用フォントが必要。

このリポジトリは Twemoji v17 から、その専用フォントを再現可能にビルドする。

## ビルドパイプライン

```
jdecked/twemoji v17.0.2 SVG
        ↓ (win98se/twemoji-colr patch-15: Mozilla の grunt-webfont + FontForge)
Twemoji Mozilla.ttf (COLRv0, GSUB ligatures with FE0F)
        ↓ (googlefonts/emojicompat + FE0F-strip patch)
Twemoji.Mozilla.ttf (PUA メタデータ済み)
```

`googlefonts/emojicompat` は GSUB を走査して見つけたリガチャを EmojiCompat メタデータと照合するが、メタデータは **minimally-qualified** (FE0F なし) なのに対し Mozilla pipeline の出力は **fully-qualified** (FE0F あり)。このギャップで約 970 件のエントリが落ちる。

`scripts/patched_setup.py` は、直接マッチしなかった GSUB activation について FE0F を取り除いて再試行することで、このギャップを埋める。

## ローカルビルド

必要なもの: Docker, [Task](https://taskfile.dev/) (`scoop install task` / `winget install Task.Task` / `brew install go-task`)。

```sh
task docker:build   # 初回のみ。Ubuntu 24.04 ベースの builder image
task build          # build/Twemoji.Mozilla.ttf を生成 (~1.77 MB)
task verify         # HarfBuzz でサンプルシーケンスの shaping を確認
task clean          # build/ と _vendor/ を削除
task shell          # builder コンテナ内で bash
```

ビルド成果物は `build/Twemoji.Mozilla.ttf`。

## Pin 済み上流コミット

再現性のため `scripts/build.sh` で固定:

| 上流 | コミット | 役割 |
|---|---|---|
| `win98se/twemoji-colr` (`patch-15`) | `3e89966` | Mozilla pipeline + jdecked v17 SVG |
| `googlefonts/emojicompat` | `41b11dc` | EmojiCompat メタデータツール |

## CI

`.github/workflows/build.yml`:

- **`workflow_dispatch`** — Actions タブから手動 run
- **`release` (published)** — `gh release create` でタグ打ったときに発火し、`Twemoji.Mozilla.ttf` を release に自動添付

## Android アプリでの使い方

1. 起動時にアプリの `files/` ディレクトリへフォントを配置（同梱、または Release URL からダウンロード）
2. `androidx.startup` の `EmojiCompatInitializer` を `tools:node="remove"` で無効化
3. `Application.onCreate()` で `EmojiCompat.init()` をカスタム `MetadataRepoLoader` 付きで呼ぶ
4. Compose `Text` は自動で EmojiCompat を経由してレンダリングする（BOM 2023.03+）

サンプル実装は [yuuan/CalendarBoards](https://github.com/yuuan/CalendarBoards) を参照。

## ライセンス

このリポジトリのコード: MIT (`LICENSE` 参照)
ビルド成果物 (`Twemoji.Mozilla.ttf`): 上流の MIT / CC-BY 4.0 / Apache 2.0 を継承（詳細は `LICENSE`）
