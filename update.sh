#!/bin/sh
# XREA の CRONジョブに登録するファイル（「シェルスクリプト名」欄に laravel-weight/deploy/update.sh）。コアサーバーでも動く。
# 公開リポジトリ shift-dist から最新の xrea.sh を取り、install を実行する。結果は https://shift.the-agent.co/_status.txt
# どこに置かれてもホーム（XREA: /virtual/theagent、コアサーバー: /home/<アカウント>）を見つける
DOMAIN=shift.the-agent.co
D=$(cd "$(dirname "$0")" && pwd)
for B in "$D/../.." "$D/../../.." "$D" "${HOME:-}" /virtual/theagent; do
  [ -n "$B" ] || continue
  if [ -d "$B/domains/$DOMAIN/public_html" ]; then BASE=$(cd "$B" && pwd); DOC="$BASE/domains/$DOMAIN/public_html"; break; fi
  if [ -d "$B/public_html" ]; then BASE=$(cd "$B" && pwd); DOC="$BASE/public_html/$DOMAIN"; break; fi
done
[ -n "${BASE:-}" ] || { echo "NG ホームディレクトリが見つからない"; exit 1; }
URL=https://raw.githubusercontent.com/yasuotomita-cpu/shift-dist/main/xrea.sh
if command -v curl >/dev/null 2>&1; then curl -fsSL -o "$BASE/shift-xrea.sh" "$URL"; else wget -q -O "$BASE/shift-xrea.sh" "$URL"; fi \
  || { echo "NG xrea.sh を取得できない: $URL" > "$DOC/_status.txt"; exit 1; }
HOME="$BASE" sh "$BASE/shift-xrea.sh" install
