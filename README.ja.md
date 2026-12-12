# dev process kit

[English](README.md) | 日本語

Software development process skills for AI coding agents; like a spec-driven-development.

AI コーディングエージェント向けの開発プロセス系スキルをまとめたプラグインです。Claude Code・Codex・GitHub Copilot CLI・Antigravity に対応しています。

仕様駆動開発（SDD）より広く、要求の起票から受入テストまでのソフトウェア開発プロセスを支援します。日本のウォーターフォール開発を下敷きに、要求を Issue で管理し、設計 PR のマージで要件と仕様を凍結してから実装に入ります。実装中に仕様の問題が見つかれば、上流の設計に戻って直します。

## スキル

日常の開発は、要求を Issue に記録し、設計文書で要件と仕様を合意してから Issue ごとに1つの PR で実装する3つのスキルで進めます。導入時・プラグイン更新時・定期点検時の入口として、読み取り専用の `audit` スキルも備えています。

| スキル | 役割 |
| :--- | :--- |
| `audit` | リポジトリの既存文書・設計文書・テスト/CI 設定・実装と dev-process-kit 最新規約の差異を読み取り専用で洗い出し、次のアクションを提案する |
| `issue` | 要求を GitHub Issue に起票する。リポジトリの Issue テンプレートがあれば従う |
| `design` | Issue を `requirements.md`・`specification.md`・`architecture.md`・`tests.md` の4文書および分離した業務シナリオ（`docs/scenarios/`）・ADR（`docs/adr/`）に設計し、設計 PR を作る |
| `implement` | マージ済みの設計文書をもとに、Issue 1つにつき1つの実装 PR で実装する |

どの設計文書をどのレベルの検証で確かめるかという対応と、単体テスト・モジュール間結合テスト・ソフトウェア間結合テスト（外部依存がある場合のみ）・システムテストそれぞれの定義（単体テストを実装より先に書くテスト駆動開発（TDD）を含む。受入テストは利用者が考えて実施するため範囲外）、品質ゲートで検討する8種類の検証と順番は、このプラグインが決めます。PR の書式、テストフレームワークやツール、品質ゲートのコマンドや閾値は決めません。リポジトリの規約と利用者の指示に従います。詳しくは [dev-process-kit の思想](docs/philosophy.ja.md) を参照してください。

## 開発の流れ

```mermaid
flowchart TD
    Z["導入・更新・点検"] -.->|"/dev-process-kit:audit"| A[要求]
    A -->|"/dev-process-kit:issue"| B[Issue]
    B -->|"/dev-process-kit:design"| C[設計PR]
    C -->|人がレビューしてマージ| D[設計文書<br>要件・仕様の合意と凍結]
    D -->|"/dev-process-kit:implement"| E[実装PR]
    E -->|人が受入テスト| G{GO / NO-GO}
    G -->|GO: 人がレビューしてマージ| F[Issue 完了]
    G -.->|NO-GO| E
    E -.->|設計の不足・誤りが見つかった| C
```

各工程の詳しい進め方は [Getting Started](docs/getting-started.ja.md) を、なぜこの流れなのかは [dev-process-kit の思想](docs/philosophy.ja.md) を参照してください。

## 導入方法

スキルに `dev-process-kit:` 名前空間を付けて使うため、Claude Code・Codex・GitHub Copilot CLI・Antigravity ではプラグインとしての導入を推奨します。ハーネスごとの導入・更新コマンドは [Getting Started](docs/getting-started.ja.md#1-導入する) を参照してください。

その他のハーネスでは、`dev-process-kit:` 名前空間なしのスキルとして直接導入することもできます。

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
