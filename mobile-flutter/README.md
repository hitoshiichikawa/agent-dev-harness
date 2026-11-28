# mobile-flutter — 典型的なモバイルアプリケーション（iOS / Android）

web パターンと同じ Go API を使うクライアント。オフライン対応はスコープ外（必要になったら drift を足す。Repository を interface にしてあるのでキャッシュ層を後から差し込める）。

## 決定事項

| 項目 | 決定 | 見送ったもの | 理由 |
|---|---|---|---|
| 対象 | **iOS + Android** | Flutter desktop / web | mac / Windows はネイティブの別パターン |
| 状態管理 / DI | **Riverpod**（`riverpod_generator`） | Bloc | 記述量が少なく学習量も多い。DI も兼ねるのでツールを増やさない |
| ルーティング | **go_router** | auto_route | Flutter 公式メンテ。ディープリンク対応 |
| API クライアント | **openapi-generator (dart-dio)** | Retrofit 手書き | web と同じ `openapi.yaml` から生成。手書きゼロ |
| データクラス | **freezed + json_serializable** | 手書き | 不変データクラスの事実上標準 |
| ローカル永続化 | **shared_preferences**（設定）+ **flutter_secure_storage**（トークン） | drift, Hive, Isar | オフライン非対応なので DB 不要。トークンは Keychain / Keystore |
| HTTP | **dio** | http | インターセプタで認証ヘッダと refresh を一元化 |
| テスト | **flutter_test** + golden test + integration_test | Patrol | golden はエージェントの「見た目の確認」手段 |
| Lint | **very_good_analysis** | flutter_lints | より厳格。エージェントの出力を縛る |
| CI / 配布 | **fastlane + GitHub Actions**、TestFlight / Play 内部テスト | Codemagic | 枯れている。mac パターンと fastlane を共通化 |

## 構成

```
template/
├── Makefile                 # make check / gen / test  ← エージェントのエントリポイント
├── analysis_options.yaml    # very_good_analysis + 追加ルール
├── pubspec.yaml             # アプリの依存定義（pubspec.lock と一緒に配置）
├── openapi-generator.yaml   # dart-dio 生成設定（入力は openapi/openapi.yaml）
├── build.yaml
├── lib/
│   ├── main.dart            # ProviderScope + ルーター起動だけ
│   ├── app/                 # router.dart / theme.dart
│   ├── core/                # api_client.dart / auth/ / storage/
│   ├── features/<domain>/   # <domain>_page.dart / <domain>_notifier.dart / <domain>_repository.dart
│   └── generated/           # openapi-generator 出力（触らない）
├── test/
│   ├── features/<domain>/   # notifier テスト、golden テスト
│   └── goldens/
└── fastlane/Fastfile
```

依存方向：**Page → Notifier → Repository → 生成 API クライアント**。Page は Notifier の state を `ref.watch` するだけ。Notifier はビジネスロジック、Repository は生成クライアントの薄いラッパ。

Clean Architecture のフル構成（UseCase 層、Entity/Model の二重化）は「典型的なアプリ」には過剰なので入れない。

## 初回セットアップ

Flutter **3.50.1**（Dart **3.14.0**）と **JDK 21** を PATH に置き、`flutter --version` と `java -version` を確認する。OpenAPI Generator CLI **7.27.0** は初回に Maven Central から取得し、SHA-256 を照合する。依存取得には pub.dev への接続も必要。

ハーネスのリポジトリ直下で実行する。引数は新しく作るディレクトリ。中にできる Flutter パッケージ名はサンプルの import と同じ `my_app`。

```sh
mobile-flutter/scaffold.sh ../my_app
cd ../my_app
git add -A
make check
```

スクリプトは iOS・Android の空アプリを `flutter create --no-pub` で作り、雛形と共通フック、web と共用するサンプル契約を配置して `make setup` を実行する。契約は生成先の `openapi/openapi.yaml` に入る。実サービスに接続するときはサーバー側で管理する契約を取り込む。サンプルのログイン・一覧取得にはその契約を実装した API が必要。テストは fake を使うのでサーバーの起動は不要。[サンプル契約](../web/template/openapi/openapi.yaml)

`make setup` と `make gen` は、契約からクライアントを生成 → クライアント内で依存取得とコード生成 → アプリで依存取得とコード生成の順に進む。最初の `git add -A` は生成結果を Git の比較対象にする。以後の `make check` は再生成して鮮度を検査する。

## 画面の基準画像

`test/goldens/example_page.png` は **macOS 27 / arm64、Flutter 3.50.1** で生成した。テストは 390 × 844、画素比1で、Flutter SDK の material_fonts から同梱した Roboto Regular と、SDK の Material Icons を読み込む。OS の世代によって文字の輪郭に差が出るので、CI も `xcode-27` ランナーで同じ条件を使う。[Roboto のライセンス](template/test/fonts/Roboto_LICENSE.txt)

UI を変更したら同じ環境で `make golden` を実行し、基準画像を目視してからコミットする。CI は毎回新しいディレクトリで上のセットアップを実行し、コミット済み画像とのピクセル完全一致を検査する。SDK・ランナーの更新時も既存画像で比較する。失敗時は Actions の `golden-differences` から基準・実際・差分の PNG を7日間取得できる。[雛形を検証するワークフロー](../.github/workflows/mobile-flutter.yml)

## 検証ループ

| タイミング | 何が走るか |
|---|---|
| 編集のたび（PostToolUse フック） | `dart format` → `dart analyze`（そのファイル） |
| `make check`（完了条件） | format 差分なし、`flutter analyze`、`flutter test`（golden 含む）、生成コードの鮮度 |
| 終了時（Stop フック） | ファイルを編集したのに `make check` が通っていなければ、終了を止めて `make check` を促す |
| `openapi.yaml` 変更時 | `make gen` → 生成コードの差分 → analyze で壊れを検出 |
| UI 変更時 | golden テストを更新（`make golden`）して差分を目視。シミュレータでのスクリーンショットは完了時のみ（ビルドが重い） |
| リリース | `flutter build` の `--release`、署名、ストア提出はフックでブロック。人間が fastlane を叩く |

## エージェントが間違えやすい点

- `StatefulWidget` + `setState` でサーバー状態を持つ → Notifier（`AsyncNotifier`）に置く
- Page から直接 Repository や dio を呼ぶ → 必ず Notifier 経由
- `.g.dart` / `.freezed.dart` / `lib/generated/` を手で直す → `make gen`
- `BuildContext` を async の後で使う → `if (!context.mounted) return;`
- 画面遷移を Page にハードコード → `context.go('/path')` は Page でよいが、ルート定義は `app/router.dart` のみ
- 例外を `catch (e) {}` で握る → `AsyncValue.guard` で state に乗せる
- 「乗車前 / 乗車後」のような区分を `'before'` / `'乗車前'` / `'降車後'` と 3 通りの文字列で持ち、画面ごとに三項演算子で変換する → enum 1 つと拡張メソッド
- サーバーの `YYYYMMDDHHmmss` を画面ごとに `substring` で読み、片方は JST 固定・片方は端末ローカルとして解釈する → `core/time_fmt.dart` に解析を 1 つ
- 本体の Web から写した文字数上限や点検項目を画面ファイルに直書きする → `core/rules.dart` に `// SYNC:` 付きで置き、テストを書く
- 位置・写真・健全性で「溜めて後で送る」を別々に実装する → キュー機構は 1 つ
- MethodChannel のメソッド名やイベントの `type` を Dart / Swift / Kotlin にそれぞれ文字列で書く → 1 箇所の表を正にして同じコミットで直す
