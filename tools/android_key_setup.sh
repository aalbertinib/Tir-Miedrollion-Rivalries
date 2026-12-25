#!/usr/bin/env bash
# Creates the Android release key on THIS machine and stores it in the GitHub secrets of the code repo.
# Usage: tools/android_key_setup.sh <folder for the key, outside the repo> [owner/repo]
# Needs keytool (any JDK, e.g. Android Studio's jbr/bin) and gh logged in with secrets write access.
# Nothing is printed or committed. KEEP THE FOLDER AND BACK IT UP: lose the key, lose updates over installed copies.
set -euo pipefail
out="${1:?folder for the key (outside the repo)}"
repo="${2:-$(env -u GITHUB_TOKEN -u GH_TOKEN gh repo view --json nameWithOwner --jq .nameWithOwner)}"
ks="$out/tir-miedrollion-release.keystore"
alias_name="tirmiedrollion"
[ -e "$ks" ] && { echo "$ks exists, not overwritten"; exit 1; }
mkdir -p "$out"
pw="$(openssl rand -base64 24 | tr -d '/+=\r\n')"
keytool -genkeypair -keystore "$ks" -alias "$alias_name" -keyalg RSA -keysize 2048 -validity 10000 \
	-storepass "$pw" -keypass "$pw" -dname "CN=Tir-Miedrollion" >/dev/null
keytool -list -keystore "$ks" -storepass "$pw" -alias "$alias_name" >/dev/null || { echo "the new key does not open with its password, nothing sent"; exit 1; }
umask 077
printf 'alias=%s\npassword=%s\n' "$alias_name" "$pw" > "$out/tir-miedrollion-release.txt"
gh() { env -u GITHUB_TOKEN -u GH_TOKEN gh "$@"; }
base64 -w0 "$ks" | gh secret set ANDROID_KEYSTORE_BASE64 --repo "$repo"
printf '%s' "$pw" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo "$repo"
printf '%s' "$alias_name" | gh secret set ANDROID_KEY_ALIAS --repo "$repo"
echo "Key and password saved in $out (back them up). Secrets set on $repo."
