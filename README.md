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

このリポジトリは、[iMasanari 氏のオリジナル版](https://github.com/iMasanari/cmd-eikana)をもとにした [dominion525 版](https://github.com/dominion525/cmd-eikana) のフォークです。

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

### 更新後に許可済みなのに動かない場合

GitHub Actions の配布版はアドホック署名です。更新で署名が変わると、システム設定に以前の許可が表示されていても、macOS が新しいアプリにその許可を適用できないことがあります。

1. メニューの「権限…」で実行中のアプリの場所を確認し、cmd-eikana を終了します。
2. 「プライバシーとセキュリティ」で「システムとアプリの保護の上書き」（macOS 27.0〜27.2 は「アクセシビリティ」）と「入力監視」を開き、両方から古い cmd-eikana の登録を「−」で削除します。
3. それぞれの「＋」から手順 1 で確認した `cmd-eikana.app` を追加し直し、許可します。macOS 27.3 以降では「システム保護を上書き」を選びます。
4. cmd-eikana を起動し、除外していないアプリで左右の ⌘ を単独で押して確認します。

## ビルドの確認

メニューの「cmd-eikana について」（About cmd-eikana）を開きます。GitHub Actions 版の表示例 `0.0.1 (42.1 · abc1234)` は、バージョン `0.0.1`、Build ワークフローの実行番号 `42`、試行 `1`、コミット `abc1234` を表します。コミットが指定されていないローカルビルドでは、バージョンとビルド番号だけを表示します。

## オリジナル版からの移行

オリジナル版（iMasanari/cmd-eikana）から移行する場合、Bundle IDが異なるため権限設定が競合することがあります。

1. オリジナル版のcmd-eikanaを終了
2. システム設定 →「プライバシーとセキュリティ」→「システムとアプリの保護の上書き」（macOS 27.0〜27.2 は「アクセシビリティ」）を開く
3. 古いcmd-eikanaのエントリを削除（-ボタン）
4. 本フォーク版を起動し、上記の手順で権限を許可

## 設定

メニューバーの「⌘」から「設定…」を開きます。

- **キー変換**：入力キーと変換先の欄をクリックし、キーを押すか候補から選びます。複数の割り当てが一致すると、上から最初の有効な行が優先されます。右端の「…」で行を移動・削除できます。
- **除外アプリ**：キー変換を使わないアプリにチェックを入れます。一覧にないアプリは、一度そのアプリに切り替えてから設定画面に戻ると表示されます。
- **一般**：メニューバーのアイコン表示とログイン時の自動起動を変更できます。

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
  CMD_EIKANA_COMMIT="$(git rev-parse HEAD)" \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
app="build/DerivedData/Build/Products/Release/cmd-eikana.app"
codesign --force --sign - "$app/Contents/Library/LoginItems/cmd-eikana-helper.app"
codesign --force --sign - "$app"
```

**注意:** このビルドは Apple の公証を受けていないため、初回起動時に Gatekeeper が起動を制限する場合があります。

## 開発とテスト

- `AppDelegate` がアプリの切り替えやスリープ解除を検知します。`PermissionsController` は通常時は60秒間隔で権限を確認し、システム設定に切り替えたとき、そこから戻ったとき、スリープ解除時、監視の復旧に失敗したときはすぐに再確認します。許可待ちが続く場合は確認間隔を1秒、5秒、30秒と延ばします。
- `PreferenceWindowPresenter` は初めて設定を開くときに画面を読み込みます。閉じた画面は再利用し、メモリが不足したときはウインドウの位置・サイズと選択中のタブを記憶して解放します。
- `MappingStore` が設定の移行と保存を担当し、変更時に有効な行を表示順に `KeyBindings` にまとめます。設定画面では追加・移動・削除した行だけを更新します。`ApplicationList` は除外アプリだけを保存し、最近使用したアプリはメモリ内に保持します。
- `KeyEvent` が macOS のイベントからキーコードとフラグを値型の `KeyStroke` として取り出し、`KeyRemapper` が単押しと変換先を判定します。修飾キーの単押し候補だけ、押下時と解放時にマウス操作の累計回数を比較します。キーのリピート・解放には押下時の変換先を使います。設定の編集中は `ShortcutRecorder` が入力を受け取ります。

テストでは擬似イベントとテスト専用の設定領域を使います。キー監視の権限は不要です。

```bash
xcodebuild test -project cmd-eikana.xcodeproj -scheme cmd-eikana \
  -destination 'platform=macOS,arch=arm64' \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

## Credits

- Original Author: [iMasanari](https://github.com/iMasanari)
- Fork Maintainer: [dominion525](https://github.com/dominion525)
- Fork Maintainer: [Wis (Glyzinie)](https://github.com/glyzinie)

## ライセンス

MIT License

- Copyright (c) 2016 iMasanari
- Copyright (c) 2025 Dominion525
- Copyright (c) 2026 Wis
