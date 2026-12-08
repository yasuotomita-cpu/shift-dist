# Chrome の Claude への指示書: shift を最新版に更新する（コアサーバー V2）

**種別**: 正本
**これは何**: 最新版をコアサーバー V2 の本番（https://shift.the-agent.co）に入れる手順。コアサーバーの「Cron ジョブ」のコマンド欄に 1 行書き、1 回だけ動かす
**いつ読む**: 新しい機能・修正を本番に入れる時

---

## あなた（Chrome の Claude）へ

守ること:
- 触るのは Cron ジョブの設定だけ。ファイルは手で書き換えない（更新スクリプトが入れ替える）。同じアカウントの他のアプリ・他の Cron ジョブには触らない
- 結果に `NG` があれば、その行をそのまま Tommy に報告して止まる（推測で直さない）
- 合言葉・API キー・パスワードはチャットに書かない

置き場所（参考。スクリプトが自動で見つける）:
- サイト: `~/domains/shift.the-agent.co/public_html`
- アプリ本体: `~/domains/laravel-weight`（設定ファイル `.env` と保存データ `storage/` は更新しても引き継がれる）

## 毎回: 更新する

1. コアサーバーの新コントロールパネル → Cron ジョブ →「CRONジョブを作成」
2. 実行日時を **今から 3〜4 分後の 1 回分**にする（分・時・日・月を今日の今の時刻に合わせる。曜日は `*`。`*` だらけにして毎分にしない）
3. 「コマンド」欄（初期値の文字は消してよい）に、次の 1 行をそのまま書いて保存:
   ```
   cd "$HOME" && curl -fsSL -o shift-xrea.sh https://raw.githubusercontent.com/yasuotomita-cpu/shift-dist/main/xrea.sh && sh shift-xrea.sh install
   ```
4. 時刻を過ぎて 1〜2 分待ち、https://shift.the-agent.co/_status.txt を開く（古い時刻なら、もう 1〜2 分待って再読み込み）
5. Tommy に報告する。成功の目印:
   - 1 行目が `== shift install 今日の今さっきの時刻 coreserver ...`
   - `OK アプリを置いた`
   - 診断の最後が `ALL OK`
6. この Cron ジョブを**削除する**（残すと毎年その日時にまた更新が走る）
7. https://shift.the-agent.co/ を開いて、いつもどおり使えるか見る。スマホのホーム画面アプリは一度閉じて開き直す

## 初回だけ: 週次サマリーの Cron ジョブ

既に shift の週次（`weekly:summary` を含むもの）があれば何もしない。無ければ「CRONジョブを作成」で:
- 分 `0`・時 `8`・日 `*`・月 `*`・曜日 `1`（毎週月曜 8:00）
- コマンド:
  ```
  /usr/local/php84/bin/php "$HOME/domains/laravel-weight/artisan" weekly:summary >> "$HOME/domains/laravel-weight/storage/logs/cron.log" 2>&1
  ```

## うまくいかない時

| _status.txt の表示 | 意味 | どうする |
|---|---|---|
| 1 行目の時刻が古いまま 10 分 | Cron ジョブが動いていない | 日時・コマンドを見直す。直らなければ Tommy に報告 |
| 1 行目に `coreserver` ではなく `xrea` と出る | サイトの置き場所を見つけられていない | 何も変わっていない。表示をそのまま Tommy に報告 |
| `NG PHP 8.2 以上の CLI が見つからない` | PHP の場所が分からない | そのまま Tommy に報告 |
| `NG 配布 zip を取得できない` | 公開の置き場（shift-dist）から取れない | Tommy に報告（shift の Actions「Release zip」が緑か見てもらう） |
| `NG ... 置き場所が想定と違う` | アプリが想定と別の場所にある | 何も変わっていない。表示をそのまま Tommy に報告 |
| 診断に `NG` の行がある | 設定の不足 | その行をそのまま Tommy に報告 |

うまくいかなかった時も、前の版は `~/domains/laravel-weight-old` として残っている（戻すのは Tommy と相談してから）。
