#!/bin/sh
# 本番の「配置・更新・初期化・診断」スクリプト（SSH もファイルマネージャーも不要）。コアサーバー V2 と XREA の両方で動く。
#   コアサーバー: CRON のコマンド欄に docs/chrome-coreserver-update.md の 1 行を書いて 1 回だけ動かす
#   XREA:        laravel-weight/deploy/update.sh を CRONジョブに登録（update.sh がこれを取って install する）
# 公開リポジトリ shift-dist に置かれる（shift 本体は非公開。release.yml が自動で出す）
# 結果は https://shift.the-agent.co/_status.txt に書き出す（合言葉・キー・パスワードは書かない）。
# /bin/sh で実行される。POSIX sh だけで書く（bash 専用の書き方をしない）。
# 引数:  install … 最新の配布 zip を取得して置き換え → 初期化 → 診断
#        weekly  … 週次サマリーを作る（ログは storage/logs/cron.log）
#        doctor  … 診断だけ
set -u
HOME="${HOME:-/virtual/theagent}"
START=$(date +%s)
DOMAIN=shift.the-agent.co
# 置き場所: コアサーバー V2 は ~/domains/<ドメイン>/public_html と ~/domains/laravel-weight、XREA は ~/public_html/<ドメイン> と ~/laravel-weight
if [ -d "$HOME/domains/$DOMAIN/public_html" ]; then
  HOST=coreserver; APP="$HOME/domains/laravel-weight"; DOC="$HOME/domains/$DOMAIN/public_html"
else
  HOST=xrea; APP="$HOME/laravel-weight"; DOC="$HOME/public_html/$DOMAIN"
fi
OUT="$DOC/_status.txt"
ZIP_URL="${ZIP_URL:-https://github.com/yasuotomita-cpu/shift-dist/releases/latest/download/shift-deploy.zip}"
MODE="${1:-install}"

mkdir -p "$DOC"
if [ "$MODE" = "weekly" ]; then OUT="$APP/storage/logs/cron.log"; exec >>"$OUT" 2>&1; else exec >"$OUT" 2>&1; fi
echo "== shift $MODE $(date '+%Y-%m-%d %H:%M:%S') $HOST HOME=$HOME"

# PHP 8.2 以上の CLI を探す（サーバーごとに場所が違う。コアサーバーは /usr/local/php84/bin/php）
PHP=""
for c in /usr/local/php84/bin/php /opt/alt/php84/usr/bin/php /usr/local/php83/bin/php /opt/alt/php83/usr/bin/php /usr/local/php82/bin/php82 php8.4 php84 php8.3 php83 php8.2 php82 /usr/bin/php84 /usr/bin/php83 /usr/bin/php82 /usr/local/bin/php84 /usr/local/bin/php83 /usr/local/bin/php82 /usr/local/php/8.3/bin/php /usr/local/php/8.4/bin/php php; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -r 'exit(PHP_VERSION_ID >= 80200 ? 0 : 1);' 2>/dev/null; then PHP=$(command -v "$c"); break; fi
done
if [ -z "$PHP" ]; then echo "NG PHP 8.2 以上の CLI が見つからない。サーバーのマニュアル『CRON』『各種パス』に書かれた PHP のパスを Tommy に確認"; exit 1; fi
echo "OK PHP CLI: $PHP ($("$PHP" -r 'echo PHP_VERSION;'))"

if [ "$MODE" = "install" ] && [ -d "$APP" ] && [ ! -f "$APP/.env" ]; then
  echo "NG $APP はあるが .env が無い。置き場所が想定と違うので何も上書きせずに止めた。Tommy に確認"; exit 1
fi
if [ "$MODE" = "install" ] && [ ! -d "$APP" ] && [ -f "$DOC/index.php" ]; then
  echo "NG $DOC に index.php があるのに $APP が無い。置き場所が想定と違うので何も上書きせずに止めた。ls:"; ls -la "$HOME" | head -30; exit 1
fi
if [ "$MODE" = "install" ]; then
  TMP="$HOME/shift-tmp"; rm -rf "$TMP"; mkdir -p "$TMP"
  if ! curl -fsSL -o "$TMP/shift.zip" "$ZIP_URL"; then echo "NG 配布 zip を取得できない: $ZIP_URL"; exit 1; fi
  ( cd "$TMP" && unzip -q shift.zip ) || { echo "NG zip を展開できない（unzip が無い？）"; exit 1; }
  if [ -d "$APP" ]; then
    # 設定（.env）と保存データ（storage: 体写真・ログ・セッション）は引き継ぐ
    [ -f "$APP/.env" ] && cp "$APP/.env" "$TMP/laravel-weight/.env"
    rm -rf "$TMP/laravel-weight/storage" && cp -a "$APP/storage" "$TMP/laravel-weight/storage"
    rm -rf "$APP-old" && mv "$APP" "$APP-old"
  fi
  mv "$TMP/laravel-weight" "$APP"
  # サーバー側で .htaccess に足した PHP の版指定（AddHandler 等）は残す
  if [ -f "$DOC/.htaccess" ]; then
    grep -iE '^[[:space:]]*(AddHandler|SetHandler|Action|AddType)[[:space:]].*php' "$DOC/.htaccess" > "$TMP/handlers" || true
    if [ -s "$TMP/handlers" ]; then cat "$TMP/handlers" "$TMP/docroot/.htaccess" > "$TMP/ht" && mv "$TMP/ht" "$TMP/docroot/.htaccess"; echo "OK .htaccess の PHP 指定を引き継いだ"; fi
  fi
  cp -a "$TMP/docroot/." "$DOC/"
  rm -rf "$TMP"
  echo "OK アプリを置いた（前の版は laravel-weight-old に退避）"
fi

cd "$APP" || { echo "NG $APP が無い。install を先に"; exit 1; }
if [ "$MODE" = "weekly" ]; then
  "$PHP" artisan weekly:summary
  echo "== 終わり（$(( $(date +%s) - START )) 秒）"; exit 0
fi
mkdir -p storage/framework/sessions storage/framework/views storage/framework/cache storage/logs storage/app/private bootstrap/cache
chmod -R 775 storage bootstrap/cache
if [ ! -f .env ]; then cp .env.example .env; echo "OK .env を .env.example から作った（DB と合言葉と Gemini キーを入れる必要あり）"; fi
grep -q '^APP_KEY=base64:' .env || "$PHP" artisan key:generate --force
"$PHP" artisan config:clear >/dev/null; "$PHP" artisan route:clear >/dev/null; "$PHP" artisan view:clear >/dev/null
echo "OK 設定キャッシュを消した（.env を直接読む）"
if [ "$MODE" = "install" ]; then "$PHP" artisan migrate --force 2>&1 | tail -5; fi
echo "== 診断"
"$PHP" artisan shift:doctor
echo "== 終わり（所要 $(( $(date +%s) - START )) 秒）。更新用の CRONジョブは無効にする（または削除）"
