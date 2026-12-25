#!/usr/bin/env bash
# Creates the key that signs PC updates on THIS machine (Git Bash on Windows has openssl) and puts its
# private half in the secret UPDATE_SIGNING_KEY of the code repo; the private key is never printed or
# committed. The public half goes to build/update_key.pub.pem (ignored by git), to be copied into
# scripts/app/update_key.gd: tools/update_key_setup.sh --gd build/update_key.pub.pem
# Usage, from anywhere in the clone: bash tools/update_key_setup.sh <folder for the key, outside the repo> [owner/repo]
# KEEP THE FOLDER AND BACK IT UP: lose the key, and installed games can no longer update themselves.
set -euo pipefail
top="$(git rev-parse --show-toplevel)"
if [ "${1:-}" = "--gd" ]; then
	pub="$(openssl pkey -pubin -in "${2:?public key file}")"
	{
		echo 'class_name UpdateKey'
		echo '## Public key that signs the published archives (tools/update_key_setup.sh makes it; the private'
		echo "## key lives only in the code repo's secret UPDATE_SIGNING_KEY). \"\": no update can be installed."
		printf 'const PEM := """\n%s\n"""\n' "$pub"
	} > "$top/scripts/app/update_key.gd"
	exit 0
fi
out="${1:?folder for the key (outside the repo)}"
gh() { env -u GITHUB_TOKEN -u GH_TOKEN gh "$@"; }
repo="${2:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"
key="$out/tir-miedrollion-update.pem"
[ -e "$key" ] && { echo "$key exists, not overwritten"; exit 1; }
mkdir -p "$out" "$top/build"
(umask 077; openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$key" 2>/dev/null)
openssl pkey -in "$key" -pubout -out "$out/tir-miedrollion-update.pub.pem"
cp "$out/tir-miedrollion-update.pub.pem" "$top/build/update_key.pub.pem"
gh secret set UPDATE_SIGNING_KEY --repo "$repo" < "$key"
echo "Key saved in $out (back the folder up). Secret UPDATE_SIGNING_KEY set on $repo."
echo "Public key: $top/build/update_key.pub.pem"
