#!/usr/bin/env bash
# Stage the files referenced by the custom Godot Web shell.
set -eu
site="${1:?expected Web export directory}"
mkdir -p "$site/vendor" "$site/consumables"
cp actors/ember_guard/art/props/{*-potion,bomb,molotov,holy-water}.svg "$site/consumables/"
cp ui/fonts/*-LICENSE.txt web/{DisplaySerif,InterfaceSans}.woff2 "$site/"
cp web/{cliff.webp,cliff-join.webp,party.css,party.js,guest.js,coop.js,direct.js} "$site/"
cp web/vendor/{peerjs.min.js,peerjs-LICENSE.txt} "$site/vendor/"
# An invite can be opened in a browser with the previous handshake cached.
for asset in coop.js direct.js party.js guest.js party.css; do
    version=$(sha256sum "$site/$asset" | cut -c1-12)
    sed -E -i "s|\"$asset([?]v=[a-f0-9]+)?\"|\"$asset?v=$version\"|" "$site/index.html"
done
