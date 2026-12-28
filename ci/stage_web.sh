#!/usr/bin/env bash
# Stage the files referenced by the custom Godot Web shell.
set -eu
site="${1:?expected Web export directory}"
mkdir -p "$site/vendor"
cp ui/fonts/*-LICENSE.txt ui/fonts/{DisplaySerif,InterfaceSans}.ttf "$site/"
cp web/{company.webp,party.css,party.js,coop.js} "$site/"
cp web/vendor/{peerjs.min.js,peerjs-LICENSE.txt} "$site/vendor/"
