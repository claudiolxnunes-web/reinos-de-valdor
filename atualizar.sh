#!/bin/bash
# Atualiza o jogo na VPS. Uso: bash atualizar.sh   (rodar como root)
set -e
DEST=/var/www/valdor
TMP=$(mktemp -d)
git clone -q --depth 1 https://github.com/claudiolxnunes-web/reinos-de-valdor "$TMP/jogo"
cd "$TMP/jogo"
rm -rf .git fonte arte extra empacotar.py
test -s index.html && test -s index.wasm && ls *.pck >/dev/null
gzip -k *.wasm *.pck index.js
chmod -R a+rX .
rm -rf "$DEST.anterior"
[ -d "$DEST" ] && mv "$DEST" "$DEST.anterior"
mv "$TMP/jogo" "$DEST"
chmod 755 "$DEST"
rm -rf "$TMP"
echo "JOGO ATUALIZADO. Para voltar: rm -rf $DEST && mv $DEST.anterior $DEST"
