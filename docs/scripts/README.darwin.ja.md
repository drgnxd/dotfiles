# macOS スクリプト

このディレクトリは、残っている macOS 補助スクリプトの説明です。基本的な設定は nix-darwin と home-manager により宣言的に適用します。

## 現在のスクリプト

- `scripts/darwin/setup_cloud_symlinks.nu`
  - `~/Library/CloudStorage` から `$HOME` へのシンボリックリンク作成を支援
  - `FORCE=1` が必要

## macOS 設定の所在

- `hosts/darwin/default.nix`
  - システム設定とセキュリティ
  - GUI アプリの cask/MAS 管理

- `hosts/darwin/launchd.nix`
  - nix-darwin による LaunchAgent 定義とログイン時アプリ起動
  - これとは別に、home-manager activation フックでアプリ側が作る旧 `LaunchAtLogin` Agent（Stats/Maccy）を無効化

- `home/default.nix`
  - Home Manager のユーザー設定エントリーポイント（各モジュールを読込）

- `home/modules/activation/`
  - `directories.nix`（ローカルディレクトリ作成）
  - `macos_defaults.nix`（GUIで永続化される CapsLock-to-Control を含む、`defaults -currentHost` が必要なユーザー設定）
  - `nushell_ensure.nix`（`local.nu` と Nushell キャッシュディレクトリの保証）
  - `opencode.nix`（OpenCode 設定とルール同期）

## 使用例
```nushell
$env.FORCE = "1"
nu scripts/darwin/setup_cloud_symlinks.nu
```

## 関連ドキュメント
- [リポジトリアーキテクチャ](../ARCHITECTURE.md)
- [セキュリティモデル](../architecture/security-model.ja.md)
