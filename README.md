# OIDC Demo (iOS)

## 概要
OpenID Connectの処理フローを学習するために作成したデモアプリです。GoogleをIdPとしており、ユーザーのGoogleアカウントの情報の一部を取得して名前とサインイン日時を表示します。
- iOS アプリ側の実装は、OIDCのフローの各処理を自前で書いたものと、AppAuth-iOS（ライブラリ）を使ったものの2つを用意しています。

- Google・iOSアプリ・自社バックエンドの3者構成を想定していますが、この構成のうちアプリ側の処理だけを今回の学習範囲としています。バックエンドは用意しておらず、アプリ側にモックを作成してバックエンドの代わりとしています。


> **クローンして利用される場合は、[クローンして利用する場合](#usage) を確認してください。**

## アプリのイメージ

| |
|-|
| <img src="https://github.com/user-attachments/assets/dc3ace23-f443-462e-9324-48a23be9ad70"  width="300px"> |

## 利用技術・サービス

| カテゴリ | 技術・サービス名 |
|:-----|:-----|
| ライブラリ | AppAuth-iOS 3.1.0 |
| ユーザーエージェント | ASWebAuthenticationSession |
|機密情報の保存| Keychain |
| IdP | Google |
| サービス | Google People API |

## 処理の流れ

アプリの処理の流れです。このうち2〜6までがOIDCのフローになります。

1. サインインボタンをタップする
2. Discoveryから、Google の各エンドポイントを取得する
3. Googleに認可リクエストを送る（code_challenge、code_challenge_method、state、nonce を付与）
4. ユーザーが Google でサインインして同意し、Google から認可コードを受け取り、stateを確認
5. 認可コードを、ID トークンとアクセストークンに交換する（code_verifierの付与）
6. ID トークンを確認する（`iss`、`aud`、`exp`、`nonce`の確認）
7. Google のアクセストークンで People API を呼び、名前を取得する
8. 使い終わった Google のアクセストークンを失効させる
9. ID トークンと名前をモックのバックエンドに送る
10. モックのバックエンドが自社のトークンを返し、アプリが Keychain に保存する
11. 自社のアクセストークンでモックの会員情報 API を呼び、名前とサインイン日時を表示する

### シーケンス図

| |
|-|
| <img src="https://github.com/user-attachments/assets/0814cbba-7897-4b19-a51f-43e574652bf8" width="800px"> |

<a id="usage"></a>

## クローンして利用する場合

### 準備すること

アプリを動かすには、次の3つを準備してください。

1. Google Cloud の準備（プロジェクト、OAuth 同意画面、OAuth クライアント、People API の有効化）
2. `Config.xcconfig` の作成（client_id などの設定値）
3. サインインボタンの画像の登録


#### 1. Google Cloud の準備

Google Cloud Console で、次の作業をします。

1. プロジェクトを作成する
2. OAuth 同意画面（Google Auth Platform）を設定する
    - 公開ステータスは「テスト中」のままにし、テストユーザーに自分の Google アカウントを登録する
    - スコープは `openid` と `.../auth/userinfo.profile` のみ
3. OAuth クライアントを作成する
    - 種類は必ず **iOS** を選ぶ（client_secret が発行されない種類です）
    - バンドル ID には、`Config.xcconfig` の `PRODUCT_BUNDLE_IDENTIFIER` と同じ値を登録する
4. People API を有効にする
    - 「API とサービス」→「ライブラリ」で「People API」を検索し、有効にする
    - 有効にしていないと、People API が 403 を返し、サインインが失敗します

詳細は [OAuth 2.0 for iOS & Desktop Apps](https://developers.google.com/identity/protocols/oauth2/native-app) を参照してください。

#### 2. `Config.xcconfig` の作成

```sh
cp Config.sample.xcconfig Config.xcconfig
```

4つの値を自分の値に書き換えます。`Config.xcconfig` は `.gitignore` で除外されているため、コミットされません。

| 設定名 | 書く値 |
| --- | --- |
| `GOOGLE_CLIENT_ID` | クライアント ID |
| `GOOGLE_REVERSED_CLIENT_ID` | iOS URL スキーム（クライアント ID を逆順にしたもの） |
| `PRODUCT_BUNDLE_IDENTIFIER` | Google Cloud の OAuth クライアントに登録したバンドル ID |
| `DEVELOPMENT_TEAM` | Apple の Team ID（Xcode の Build Settings → Development Team →「Other…」で確認） |

バンドル ID と Team は、Xcode の画面ではなく `Config.xcconfig` で変更してください（General や Signing & Capabilities の画面で変更すると、`project.pbxproj` に値が書き込まれます）。

#### 3. サインインボタンの画像の登録

1. [Sign in with Google Branding Guidelines](https://developers.google.com/identity/branding-guidelines) のページから、承認済みのボタンの素材（Download Pre-Approved Brand Icons）をダウンロードする
2. 素材の中から、iOS 用の「Sign in with Google」のボタンの画像を選ぶ
3. Xcode で `OIDCDemo/OIDCDemo/Assets.xcassets` に、`SignInWithGoogle` という名前の Image Set として登録する

<a id="switch"></a>

### 実装を切り替えるには

アプリ内では切り替えられません。`OIDCDemo/OIDCDemo/OIDCDemoApp.swift` の最初（`// MARK: - Auth実装の切り替え`）にある定数を書き換えて、ビルドし直してください。

```swift
private static let authImplementation: AuthImplementation = .selfMade
```

| 値 | 実装 |
| --- | --- |
| `.selfMade`（デフォルト） | `ASWebAuthenticationSession` と `URLSession` による自前実装 |
| `.appAuth` | AppAuth-iOS による実装 |

- 切り替える前に、サインアウトしてください
- どちらの実装で動いているかは、Xcode のコンソールの出力で確認できます

### アプリを使い終わったら

- Keychain に保存しているデータを「Keychainのデータを削除してサインアウト」ボタンで削除できます
- このアプリのために用意した Google Cloud の OAuth クライアントや `Config.xcconfig` なども、不要になったら削除してください

iOS では、アプリを削除しても Keychain に保存されているデータ（モックが発行したダミーのトークンと、モックが記録した名前・サインイン日時など）が端末に残ります。気になる場合は、アプリを削除する前に、サインインした状態で上のボタンを押してデータを削除してください。

また、Google アカウントに与えたこのアプリへのアクセス許可は、サインインのたびに失効させているため、通常は残りません。ただし、サインインが途中で失敗した場合は残ることがあります。気になる場合は、Google アカウントの「サードパーティ製のアプリとサービス」で確認し、残っていたら削除してください。

## 参考資料
 
- [OAuth 2.0 for iOS & Desktop Apps – Google for Developers](https://developers.google.com/identity/protocols/oauth2/native-app)
- [People API – Google for Developers](https://developers.google.com/people)
- [RFC 7009 – OAuth 2.0 Token Revocation](https://www.rfc-editor.org/rfc/rfc7009)
- [AppAuth-iOS（GitHub）](https://github.com/openid/AppAuth-iOS)
- [ネイティブアプリOAuthベストプラクティス iOS編 – Qiita](https://qiita.com/jmatsuzawa/items/b870ccb3e2d566c91422)（自前実装の参考にした記事）
