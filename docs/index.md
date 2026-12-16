---
layout: default
title: cmd-eikana - Apple Silicon版
---

<div style="display: flex; align-items: center; gap: 16px;">
  <img src="img/icon.png" width="64" height="64" alt="cmd-eikana">
  <h1 style="margin: 0;">cmd-eikana - Apple Silicon版</h1>
</div>

macOSで左右のコマンドキーを単体で押したときに英数/かなを切り替えるユーティリティです。USキーボードでもJISキーボードの「英数」「かな」キーと同様の操作感を実現できます。

本アプリケーションは [iMasanari 氏のオリジナル版](https://github.com/iMasanari/cmd-eikana)をもとにした [dominion525 版](https://github.com/dominion525/cmd-eikana) のフォークです。オリジナル版の詳細な説明は[公式サイト](https://ei-kana.appspot.com/)をご覧ください。

---

## 差分の確認

- [オリジナル版との差分](https://github.com/iMasanari/cmd-eikana/compare/master...glyzinie:cmd-eikana:main)
- [dominion525版との差分](https://github.com/dominion525/cmd-eikana/compare/master...glyzinie:cmd-eikana:main)
- [オリジナル版とdominion525版の差分](https://github.com/iMasanari/cmd-eikana/compare/master...dominion525:cmd-eikana:master)

---

## 入手方法

動作環境：macOS 27.0 以降の Apple Silicon Mac

1. GitHub にログインし、[GitHub Actions の Build 一覧](https://github.com/glyzinie/cmd-eikana/actions/workflows/build.yml?query=branch%3Amain)を開きます。
2. `main` ブランチで成功した実行を開き、ページ下部の **Artifacts** から `cmd-eikana-Release.zip` をダウンロードします。
3. ZIP を展開し、`cmd-eikana.app` を「アプリケーション」に移動します。

ビルド成果物の保存期間は14日間です。成果物がない場合は、[ソースからのビルド手順](https://github.com/glyzinie/cmd-eikana#ビルド方法)をご覧ください。

このビルドはアドホック署名で、Appleの公証を受けていません。[必要な権限と注意事項](https://github.com/glyzinie/cmd-eikana#必要な権限)を確認してからご利用ください。

メニューの「cmd-eikana について」でビルド番号とコミットを確認できます。更新後にキーが切り替わらない場合は、[権限の再登録手順](https://github.com/glyzinie/cmd-eikana#更新後に許可済みなのに動かない場合)をご覧ください。

---

## キーバインド

| 入力 | 出力 | 備考 |
|:-----|:-----|:-----|
| 左⌘（単押し） | 英数 | 他のキーと組み合わせない場合 |
| 右⌘（単押し） | かな | 他のキーと組み合わせない場合 |
| ⌘ + 他のキー | 通常動作 | ショートカットとして機能 |

コマンドキーを単独で押して離したときに入力切り替えが発動します。⌘+C や ⌘+V などのショートカットは通常通り使用できます。

---

## クレジット

- オリジナル版: [iMasanari/cmd-eikana](https://github.com/iMasanari/cmd-eikana)
- オリジナル公式サイト: [https://ei-kana.appspot.com/](https://ei-kana.appspot.com/)
- Fork Maintainer: [dominion525](https://github.com/dominion525)
- Fork Maintainer: [Wis (Glyzinie)](https://github.com/glyzinie)

## ライセンス

MIT License

- Copyright (c) 2016 iMasanari
- Copyright (c) 2025 Dominion525
- Copyright (c) 2026 Wis
