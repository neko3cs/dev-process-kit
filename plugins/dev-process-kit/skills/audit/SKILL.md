---
name: audit
description: 'Run a read-only audit of a repository against dev-process-kit conventions, design documents (requirements.md with docs/scenarios/, specification.md, architecture.md with docs/adr/, tests.md), test/CI configuration, and implementation. Supports both initial adoption (inventorying existing docs and mapping them to the four design documents) and ongoing/post-upgrade checks (detecting gaps against the latest conventions, cross-document inconsistencies, missing 8-kind quality gates, and doc-vs-code mismatches). Never edits files, creates branches or commits, files/edits Issues or PRs, or invokes other skills; reports findings and recommends next commands (/dev-process-kit:issue, /dev-process-kit:design, /dev-process-kit:implement). Run only when the user explicitly invokes this skill by name ("/dev-process-kit:audit", "$dev-process-kit:audit"); do not select it for general requests such as "audit this repo" or "ドキュメントを確認して".'
disable-model-invocation: true
---

# audit Skill

リポジトリの現状（既存文書資産・`docs/` の設計文書・`AGENTS.md`・テスト/CI 設定・実装）を `dev-process-kit` の最新規約・仕様と照合し、差異と次にとるべきアクションを報告します。

日常の開発ループ（`issue` → `design` → `implement`）とは別に、**新規導入時・プラグイン更新時・定期点検時の入口**（`audit` → `issue` → `design` → `implement`）として使います。

## 実行前に用語集を確認する

現在のコンテキストに [共通用語集](../../references/glossary.md) の本文が無ければ、この `SKILL.md` のディレクトリを起点にリンク先を開いて読んでください。本文がすでに参照できる場合は、その定義を使います。用語集の内容を把握してから、以降の手順に進みます。

## 責務と原則

- **完全読み取り専用**: ファイルの作成・編集・削除、ブランチ作成・切り替え、コミット、push、および `gh issue create/edit/comment`・`gh pr create/edit/comment` などの書き込み操作は一切行わない（リポジトリ内に一時ファイルも残さない）。
- **他スキルを呼ばない・代わりに実行しない**: 差異や不足を見つけても、設計文書を書いたり Issue を起票したりコードを直したりせず、レポート末尾で人が判断して次に実行するコマンド案（`/dev-process-kit:issue`、`/dev-process-kit:design`、`/dev-process-kit:implement`）を示すだけにする。
- **プラグイン内の正本を基準にする**: 最新の規約・テンプレート・品質ゲート定義を二重管理しないため、同じプラグイン内の次のファイルを正本として読み、その基準に照らして診断する。
  - [design/SKILL.md](../design/SKILL.md) — 設計文書の責務・配置・言語・ルーティング
  - [design/references/policy.md](../design/references/policy.md) — 4文書の役割分担、共通見出し、業務シナリオ（`docs/scenarios/`）・ADR（`docs/adr/`）の分離と記録方針、品質ゲート8種、分割方針
  - [design/assets/templates/](../design/assets/templates/) — 各文書テンプレート
  - [implement/SKILL.md](../implement/SKILL.md) / [implement/references/quality-gate.md](../implement/references/quality-gate.md) — テスト体系（5分類・カバレッジ対象）と品質ゲート8種の定義
- **事実と未確認を分ける**: 実際に読んで確認したファイルパス・見出し・設定値だけを根拠に報告する。未確認の範囲や探索対象外にした範囲はレポート末尾に明記する。リポジトリ外部の文書（GitHub Wiki 等）は対象外とする。

## モード判定と対象範囲

1. 冒頭の「実行前に用語集を確認する」を済ませます。リポジトリ直下の `docs/` にある4つの設計文書（`requirements.md`・`specification.md`・`architecture.md`・`tests.md`）の有無でモードを決める（ユーザーが明示的にモードや対象範囲を指定した場合はそれに従う）。
   - **0件 → 新規導入モード**（既存文書資産の棚卸しと導入準備）
   - **1件以上 → 運用中・更新点検モード**（最新規約・文書間整合性・テスト/CI・実装との差異洗い出し）
2. monorepo でルート `docs/architecture.md` にサービス索引がある場合は、指定されたサービス（未指定ならルートと全サービスセット）を対象とする。規模が大きい場合は対象を絞った範囲をレポートに明記する。

## 新規導入モード（`docs/` に4文書が無い）

独自方針で文書を残してきたリポジトリや、これから `dev-process-kit` を導入するリポジトリの現状を棚卸しします。

1. **既存文書資産と設定の探索**:
   - リポジトリ内の既存ドキュメント（`README*`、`docs/**`、`doc/**`、`adr/**`、`ARCHITECTURE*`、`CONTRIBUTING*`、`AGENTS.md`、`CLAUDE.md` 等）と、CI・テスト・Lint・フォーマット設定（`.github/workflows/*`、パッケージ定義、テスト設定等）を調べる。
2. **4文書＋分離ファイルへのマッピング**:
   - 見つかった文書・節ごとに、正本（[policy.md](../design/references/policy.md)）の役割分担に沿って引き継ぎ先を分類する。
     - `requirements.md`（＋ `docs/scenarios/`）
     - `specification.md`
     - `architecture.md`（＋ `docs/adr/`）
     - `tests.md`
     - **保守対象外**: 進捗メモ・実装タスク一覧（`tasks.md` 等）・プライベート関数一覧や細かな実装手順の写し・テストケース手順（テストコードが正本）など
3. **不足情報の洗い出し**:
   - 4文書を起こすうえで既存資料に足りていない要素を挙げる（例: 業務シナリオと受け入れ基準、業務ルールの入出力表、品質ゲート8種の採否、monorepo のサービス分割・索引要否、`AGENTS.md` からの `docs/architecture.md` 参照など）。
4. **移行論点と次アクションの整理**:
   - 既存文書の扱い（統合して削除／アーカイブ／役割分担）や、既存コードから読み取る仕様の追認方針など、人が判断すべき論点をまとめる。
   - 導入を進めるための Issue 起票案（`/dev-process-kit:issue`）や、そのまま設計に入る場合の `/dev-process-kit:design` への引き継ぎ事項を提示する。

## 運用中・更新点検モード（`docs/` に4文書が1件以上ある）

`dev-process-kit` をすでに使っているリポジトリで、プラグイン更新後の規約ギャップや文書・設定・実装のズレを点検します。

1. **配置・構成・最新規約との差異**:
   - **配置と揃い具合**: 設計文書が `docs/`（サービスセットは `<service>/docs/`）に置かれているか。他所に同名の設計文書が残っていないか。4文書のうち不足しているものがあるか。
   - **業務シナリオ・ADR の分離と整合性**:
     - `requirements.md` に業務シナリオ本文が直書きされたままになっていないか（`docs/scenarios/SC-XXX-<slug>.md` への分離と一覧表リンク・番号重複・ステータス整合性）。
     - `architecture.md` に ADR 本文が直書きされたままになっていないか（`docs/adr/ADR-XXX-<slug>.md` への分離と一覧表リンク・番号重複・ステータス整合性）。
   - **4文書の役割分担と共通見出し**:
     - `architecture.md` に DB テーブル定義やコンポーネント詳細など `specification.md` に置くべき情報が残っていないか。
     - テストケース手順・実装タスク一覧・未実装メモなど保守対象外の情報が入っていないか。
   - **完成品としての体裁**:
     - 未決の印（`TBD`・`仮定`・`未承認`・`Assumption`・`Tentative` 等）、テンプレートの HTML コメント（`<!-- -->`）、空見出し、空 Mermaid ブロックが残っていないか。
   - **`tests.md` の品質ゲート8種とテスト体系**:
     - 8種類（1. フォーマット → 2. Lint → 3. 単体テスト → 4. モジュール間結合テスト → 5. ソフトウェア間結合テスト → 6. システムテスト → 7. ミューテーションテスト → 8. セキュリティ検証）が順番どおりに記載され、各種類に採用（ツール・基準・正本の場所）または対象外（理由）が明記されているか（外部依存が無い場合は「5. ソフトウェア間結合テスト」が対象外と明記されているか）。
     - カバレッジ対象（単体・モジュール間結合・ソフトウェア間結合）と対象外（システムテスト）の扱い、受入テストが範囲外である点に齟齬がないか。
   - **索引と参照**:
     - `AGENTS.md` に `docs/architecture.md` への参照があるか。
     - monorepo のサービス索引（ルート `docs/architecture.md`）や分割ディレクトリ（`specification/` 等）の索引リンクに切れや未登録が無いか。
2. **文書間の整合性**:
   - `specification.md` の機能が `requirements.md` に無い（要件漏れ）。
   - `requirements.md` の業務シナリオ・受け入れ基準と `specification.md` の振る舞い・業務ルールが食い違っている。
   - `specification.md` と `architecture.md` の方針・制約が両立しない。
3. **テスト・CI 設定および実装との差異**:
   - `tests.md` の品質ゲート・使用ツール・コマンド・カバレッジ対象と、リポジトリの CI 設定・設定ファイル・テスト構成のズレを点検する。
   - 実装コードとの突き合わせ: ユーザーが範囲を指定した場合、または小規模リポジトリで全体を無理なく確認できる場合は、設計文書と実装の食い違いも点検する。大規模リポジトリでは範囲を広げすぎず、点検した範囲と未点検の範囲を明記する。食い違いを見つけた場合は、文書とコードの箇所を並べ、どちらに合わせるかの判断材料として報告する（コードの不具合候補か仕様変更かを断定せず人に委ねる）。

## 出力形式

出力は会話の言語（利用者の指示があればその言語）で書き、次の構成で簡潔にまとめます。該当しない項目は省略せず「なし」と明記します。

1. **診断サマリー**: モード（新規導入 / 運用中・更新点検）、対象範囲、参照した正本、全体の所見。
2. **検出した差異**（新規導入モードでは **既存文書資産のマッピング** と **不足情報**）: 重要度または分類ごとに、該当ファイルパス・節名・具体的内容を一覧にする。
3. **確認・判断が必要な論点**: 既存文書の扱い、文書とコードの食い違いをどちらに合わせるか、採否の判断が必要な品質ゲートなど、人が決める事項。
4. **次に推奨するアクション**: `audit` → `issue` → `design` → `implement` の流れに沿って、対応するまとまりごとに次に実行するコマンド案（例: `/dev-process-kit:issue ...` の起票案、`/dev-process-kit:design ...` 等）を提示する（1つの Issue に1つの要件の原則に沿って分ける）。
5. **未確認・対象外の範囲**: 今回の点検で読んでいないコード・サービスや、リポジトリ外部の情報など。
