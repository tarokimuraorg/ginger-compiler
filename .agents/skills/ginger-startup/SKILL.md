---
name: ginger-startup
description: ginger-compiler のクラウド開発環境を初期化し、作業開始前の確認を行う。
---

# ginger-compiler 開発環境

## 作業環境

本プロジェクトに対するCodexの開発作業は、
クラウド環境に限定します。

ユーザーのMac上での実装、ビルド、テストは禁止します。
クラウド環境を利用できない場合は作業を停止してください。
ローカル環境への自動的な切り替えは禁止します。

各クラウドタスクは隔離済みです。
既存のチェックアウトを使用し、
明示的な依頼がない限りGit worktreeを
提案・作成しないでください。

常駐サービスは不要です。

## 起動確認

本スキルを読み込んだことを確認するため、
GINGER-STARTUP-SKILL と報告してください。

## シェルの初期化

各シェルで以下を実行してください。

```bash
test "$(uname -s)" = Linux || exit 1
cd /workspace/ginger-compiler || exit 1

export PATH=/workspace/swift-6.4.2-RELEASE-ubuntu24.04/usr/bin:$PATH
export XDG_CACHE_HOME=/workspace/.cache
export CLANG_MODULE_CACHE_PATH=/workspace/.cache/clang/ModuleCache
```

## リポジトリの最新性確認

新規タスクの作業開始前に、必ずリモートリポジトリの最新情報を取得してください。

`git remote -v` で `origin` が `tarokimuraorg/ginger-compiler` を指していることを確認したうえで、以下を実行してください。

```bash
set -euo pipefail

git fetch origin

git branch --show-current
git status --short
git rev-parse HEAD
git rev-parse origin/main
```

新規開発作業は、最新の `origin/main` を起点とします。

`HEAD` と `origin/main` が異なる場合は、両方のコミットIDおよび差異を報告し、
新規開発作業を開始せず、ユーザーの指示を待ってください。

既存の作業を継続する場合は、現在の作業ブランチと変更内容を維持してください。

`git fetch` が失敗した場合は作業を停止し、その原因を報告してください。

`git fetch` は作業開始時の必須操作として許可します。

ただし、ユーザーの明示的な許可なく、`git pull`、`git merge`、`git rebase`、`git reset`、
ブランチの切り替えを実行してはいけません。

## 作業開始前の確認

```bash
set -euo pipefail

test "$(uname -s)" = Linux
pwd
git remote -v
git status --short
git rev-parse HEAD

swift --version
swift --version | grep -Eq 'Swift version 6\.4\.2([[:space:]]|$)'

clang --version
swift build -j 4
swift test -j 4
```

対象リポジトリが
tarokimuraorg/ginger-compiler
であることを確認してください。

実行環境、リポジトリ、Swiftのバージョン、
ビルド結果、テスト結果に問題がある場合は、
実装を開始せず報告してください。

## テスト

実装完了後は以下を実行してください。

```bash
swift test -j 4
```

全テストの成功を必須とします。

テストが失敗した場合は原因を調査し、
報告してください。

失敗が解消されるまで作業完了とはみなしません。

テストの失敗を例外として許容したり、
代替検証によって成功とみなしたりすることは禁止します。

## 開発上の注意事項

- 作業開始前に既存機能の動作を確認する。
- 実装指示書に記載された範囲のみ変更する。
- テストの削除や期待値の変更によって不具合を隠蔽しない。
- 権限エラーを回避するための無断の権限変更は禁止する。
- mainへの直接pushおよびPRのマージは禁止する。
- 作業完了時にビルド結果、テスト結果、変更内容、未完了事項を報告する。
