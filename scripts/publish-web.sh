#!/usr/bin/env bash
# Publishes the EcoFun web app (the iPhone version) to GitHub Pages:
#   https://humuraelvin.github.io/EcoFun/
# iPhone users open that link in Safari → Share → "Add to Home Screen". Everyone gets the new
# version the next time they open the app, so there is no update prompt to manage.
# Usage: bash scripts/publish-web.sh
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▸ Building the web app"
flutter build web --release --base-href /EcoFun/ --no-wasm-dry-run >/dev/null
# GitHub Pages runs Jekyll by default, which hides files starting with "." or "_".
touch build/web/.nojekyll

echo "▸ Publishing to the gh-pages branch"
WORK=$(mktemp -d)
cp -r build/web/. "$WORK/"
ORIGIN=$(git remote get-url origin)
( cd "$WORK" && git init -q -b gh-pages && git add -A \
  && git -c user.name="$(git -C "$OLDPWD" config user.name)" -c user.email="$(git -C "$OLDPWD" config user.email)" \
       commit -q -m "EcoFun web app $(grep -E '^version:' "$OLDPWD/pubspec.yaml" | awk '{print $2}')" \
  && git push -q -f "$ORIGIN" gh-pages )
rm -rf "$WORK"
echo "✓ https://humuraelvin.github.io/EcoFun/ (GitHub Pages updates within a minute or two)"
