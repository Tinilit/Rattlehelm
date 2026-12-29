#!/usr/bin/env bash
# Stage the files referenced by the custom Godot Web shell.
set -eu
site="${1:?expected Web export directory}"
mkdir -p "$site/vendor"
cp ui/fonts/*-LICENSE.txt web/{DisplaySerif,InterfaceSans}.woff2 "$site/"
cp web/{company.webp,company-join.webp,party.css,party.js,guest.js,coop.js,direct.js,exchange.js,exchange.css} "$site/"
cp web/vendor/{peerjs.min.js,peerjs-LICENSE.txt} "$site/vendor/"
# An invite can be opened in a browser with the previous handshake cached.
for asset in coop.js direct.js party.js guest.js exchange.js party.css exchange.css; do
    version=$(sha256sum "$site/$asset" | cut -c1-12)
    sed -E -i "s|\"$asset([?]v=[a-f0-9]+)?\"|\"$asset?v=$version\"|" "$site/index.html"
done
"${GODOT_BIN:-godot}" --headless --path . --script ci/trade_icons.gd -- "$(realpath "$site")"
