# dev process kit

[English](README.md) | 日本語

**AI と仕様を合意してから、1 Issue につき 1 つの PR で実装する。**

dev-process-kit は Claude Code・Codex・GitHub Copilot CLI・Antigravity 向けのプラグインです。レビューの機会を2回に分け、設計 PR で「どう動くべきか」を決め、実装 PR で「実際にそのとおり動くか」を確かめます。

## クイックスタート

1. [GitHub CLI](https://cli.github.com/) で認証済みの環境で既存の GitHub プロジェクトを開き、[利用するエージェントの導入コマンド](docs/getting-started.ja.md#1-導入する)を実行します。
2. エージェントで読み取り専用の `dev-process-kit:audit` を呼び出します。Codex では `$dev-process-kit:audit`、Claude Code と GitHub Copilot CLI では `/dev-process-kit:audit` と入力します。Antigravity ではプラグインの `audit` スキルを名前で選びます。
3. 点検結果と次の作業案を確認します。注文管理アプリのサンプルでは、`doc/api-spec.md` にある送料のルールを `docs/specification.md` に整理する提案が返りました。ファイルや GitHub Issue は変更されません。

次は[最初の要求を Issue に起票](docs/getting-started.ja.md#2-要求を-issue-に起票する)します。各スキルは名前を指定して呼び出したときだけ動きます。

## 開発の流れ

```mermaid
flowchart TD
    A["audit · 導入時・更新時・定期点検に利用（任意）"] -.->|作業案| B["issue · 要求を起票"]
    B --> C["design · 設計 PR を作成"]
    C --> D["人がレビューしてマージし、仕様を確定"]
    D --> E["implement · 1 Issue につき 1 つの実装 PR"]
    E --> F{"人が行う受入テストに合格？"}
    F -->|合格| G["人がレビューしてマージ"]
    F -->|実装の不具合| E
    E -.->|仕様に問題| H["実装を止め、別の設計 PR を作成"]
    H --> D
```

## なぜ PR を2つに分けるのか

仕様駆動開発（SDD）と同じく、実装に先立って仕様を文書化します。dev-process-kit では、要求を Issue に記録するところから、仕様を確定するタイミング、業務で使えるかを誰が判断するかまで決めています。

たとえば **「期限切れのタスクを一覧で目立たせたい」** という要求を考えます。設計 PR では「今日が期限のタスクも対象か」「完了済みでも表示するか」を話し合います。「期限が昨日以前で未完了のものだけに印を付ける」と合意してマージすれば、実装とテストの判断基準がそろいます。

実装 PR では、**利用者自身が受入テストを設計し、実施します**。昨日が期限の未完了タスク、今日が期限のタスク、昨日が期限の完了済みタスクを並べ、最初の1件だけに印が付くかを確認します。実装の誤りは同じ PR で直します。仕様に抜けがあれば実装を止め、利用者が `dev-process-kit:design` を呼び出して別の設計 PR を作り、マージ後に実装を再開します。


## スキル

| スキル | 役割 |
| :--- | :--- |
| `audit` | リポジトリの既存文書・設計文書・テスト/CI 設定・実装と dev-process-kit 最新規約の差異を読み取り専用で洗い出し、次のアクションを提案する |
| `issue` | 要求を GitHub Issue に起票する。リポジトリの Issue テンプレートがあれば従う |
| `design` | Issue を `requirements.md`・`specification.md`・`architecture.md`・`tests.md` の4文書および分離した業務シナリオ（`docs/scenarios/`）・ADR（`docs/adr/`）に設計し、設計 PR を作る |
| `implement` | マージ済みの設計文書をもとに、Issue 1つにつき1つの実装 PR で実装する |

各テストの役割と、品質ゲートで確認する8種類の検証と順序はプラグインが定めます。単体テストは実装より先に書きます。PR の書式、テストツール、検証コマンド、合格基準はリポジトリの規約と利用者の指示に従います。詳しくは [dev-process-kit の思想](docs/philosophy.ja.md)を参照してください。

## 導入方法

[エージェント別の導入・更新手順](docs/getting-started.ja.md#1-導入する)では、スキル名に `dev-process-kit:` が付くプラグイン形式を推奨しています。その他の環境では、名前空間なしでスキルを直接導入できます。

```sh
npx skills add neko3cs/dev-process-kit
```

## ドキュメント

| ドキュメント | 内容 |
| :--- | :--- |
| [Getting Started](docs/getting-started.ja.md) | 導入から、1つの要求を Issue → 設計 PR → 実装 PR まで通す流れ |
| [dev-process-kit の思想](docs/philosophy.ja.md) | なぜウォーターフォールの工程で進めるのか、このプラグインが決めること・決めないこと |
| [スキルリファレンス](docs/skills.ja.md) | `audit`・`issue`・`design`・`implement` が何を読み、何を作り、何をしないか |

## ライセンス

[MIT](LICENSE)。ただし、単体テストの根拠として置いている[講演の要約](plugins/dev-process-kit/skills/implement/references/tdd-bootcamp-2020-wada.md)は対象外です。第三者の講演を要約したもので、内容の権利は登壇者と主催者にあります。
