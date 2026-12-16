cmd-eikana
===

![Test](https://github.com/glyzinie/cmd-eikana/actions/workflows/test.yml/badge.svg)
![Build](https://github.com/glyzinie/cmd-eikana/actions/workflows/build.yml/badge.svg)
![License](https://img.shields.io/github/license/glyzinie/cmd-eikana)
![Platform](https://img.shields.io/badge/platform-macOS%2027.0%2B-blue)

This is a fork of [iMasanari/cmd-eikana](https://github.com/iMasanari/cmd-eikana) for Apple Silicon Macs.

左右のコマンドキーを単体で押した時に英数/かなを切り替えるアプリです。
設定をいじることでキーリマップアプリとしても利用できます。

## Fork版について

このリポジトリは [iMasanari](https://github.com/iMasanari) 氏による [オリジナル版](https://github.com/iMasanari/cmd-eikana) のフォークにさらに変更を加えたものです。

### オリジナル版との違い
- Apple Silicon (arm64) ネイティブ専用ビルド
- 最小動作要件: macOS 27.0 以降
- Swift 6 / Xcode 27 系ツールチェーン
- ログイン項目の登録に最新の ServiceManagement API (`SMAppService`) を使用
- Bundle ID: `net.cmd-eikana`

### 差分の確認

GitHubのcompare URLでは、`...` の左側が基準、右側が比較対象です。
fork間で比較する場合は、比較対象を `OWNER:REPO:BRANCH` の形式で指定できます。

- [オリジナル版との差分](https://github.com/iMasanari/cmd-eikana/compare/master...glyzinie:cmd-eikana:main)
- [dominion525版との差分](https://github.com/dominion525/cmd-eikana/compare/master...glyzinie:cmd-eikana:main)
- [オリジナル版とdominion525版の差分](https://github.com/iMasanari/cmd-eikana/compare/master...dominion525:cmd-eikana:master)

## 必要な権限

### macOS 27.0〜27.2

「システム設定」→「プライバシーとセキュリティ」で「アクセシビリティ」と「入力監視」の両方に cmd-eikana を許可してください。

### macOS 27.3 以降

macOS 27.3 で、従来の「アクセシビリティ / デバイスの制御とデータへのアクセス」は「システムとアプリの保護の上書き」と「アクセシビリティ」に分割されました。cmd-eikana は **システムとアプリの保護の上書き** のフルコントロールが必要です。

1. cmd-eikana を起動すると権限案内が表示されます。「システム設定を開く」をクリックします（メニューの「権限…」からいつでも確認できます）
2. 「プライバシーとセキュリティ」→「システムとアプリの保護の上書き」を開く
3. 「+」をクリックし、「最近のリクエスト」またはアプリケーション一覧から cmd-eikana を選択
4. **「アプリを選択」ではなく「システム保護を上書き」（または「システムの保護を回避」）を選択** し、警告を確認して許可する
5. 必要に応じて「入力監視」でも cmd-eikana を許可する
6. 許可の変更は自動で再確認します。「キー入力を確認しています」と表示される場合は文字キーを押してから、メニューの「権限…」を再度開いてください

**注意:**
- 「アプリを選択（Choose Apps）」や「最初に確認（Ask First）」では、システム全体のキーを取得・リマップできません
- 「アプリを選択」で追加した後にフルコントロールへ切り替えることはできません。「−」で削除してから「+」で追加し直してください
- ソースからビルドした ad-hoc 署名版は、再ビルドにより署名が変わると権限の再許可が必要になる場合があります

## オリジナル版からの移行

オリジナル版（iMasanari/cmd-eikana）から移行する場合、Bundle IDが異なるため権限設定が競合することがあります。

1. オリジナル版のcmd-eikanaを終了
2. システム設定 →「プライバシーとセキュリティ」→「システムとアプリの保護の上書き」（macOS 27.0〜27.2 は「アクセシビリティ」）を開く
3. 古いcmd-eikanaのエントリを削除（-ボタン）
4. 本フォーク版を起動し、上記の手順で権限を許可

## 終了方法

右上のステータスバーにある「⌘」アイコンを開き、「Quit」を選びます。
アイコンを非表示にした場合は、Finderから cmd-eikana をもう一度開くと設定画面を表示できます。

## アンインストール方法

cmd-eikana.appをゴミ箱に入れてください。
また、設定ファイルが`~/Library/Preferences/net.cmd-eikana.plist`にあります。
綺麗さっぱり消したいという場合はこちらもゴミ箱に入れてください。

## 動作確認環境

- macOS 27 以降 (Apple Silicon)

## ビルド方法

Xcode 27 と macOS 27 SDK を使います。以下は GitHub Actions と同じアドホック署名でローカルビルドする例です。

```bash
xcodebuild -project "cmd-eikana.xcodeproj" -scheme "cmd-eikana" \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DerivedData build \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
app="build/DerivedData/Build/Products/Release/cmd-eikana.app"
codesign --force --sign - "$app/Contents/Library/LoginItems/cmd-eikana-helper.app"
codesign --force --sign - "$app"
```

**注意:** このビルドは Apple の公証を受けていないため、初回起動時に Gatekeeper が起動を制限する場合があります。

## Credits

- Original Author: [iMasanari](https://github.com/iMasanari)
- Fork Maintainer: [dominion525](https://github.com/dominion525)
- Fork Maintainer: [Wis (Glyzinie)](https://github.com/glyzinie)

## ライセンス

MIT License

- Copyright (c) 2016 iMasanari
- Copyright (c) 2025 Dominion525
- Copyright (c) 2026 Wis
