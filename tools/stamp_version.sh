#!/usr/bin/env bash
# Stamps the release tag (env TAG, v1.2.3 -> 1.2.3) into project.godot and export_presets.cfg, plus the
# update repo (DEST), the relay (TIR_MIEDROLLION_RELAY, host:port, may be empty) and the Android version code.
# Outside a publish (PUBLISH != true) a non-version tag becomes 0.0.0-dev.
set -euo pipefail
cd "$(dirname "$0")/.."
v="${TAG#v}"
if ! [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]]; then
	if [ "${PUBLISH:-}" = "true" ]; then
		echo "::error::Release tag '$TAG' is not a version (expected v1.2.3 or 1.2.3)"; exit 1
	fi
	v="0.0.0-dev+${GITHUB_SHA:-local}"; v="${v:0:14}"
fi
sed -i "s|^config/version=.*|config/version=\"$v\"|" project.godot
sed -i "s|^update/repo=.*|update/repo=\"${DEST}\"|" project.godot
relay="${TIR_MIEDROLLION_RELAY:-}"
if [[ -n "$relay" && ! "$relay" =~ ^[A-Za-z0-9.:\[\]-]+$ ]]; then
	echo "::error::TIR_MIEDROLLION_RELAY '$relay' is not host:port"; exit 1
fi
sed -i "s|^net/relay=.*|net/relay=\"${relay}\"|" project.godot
short="${v%%[-+]*}"
IFS=. read -r ma mi pa <<< "$short"
sed -i "s|^application/short_version=.*|application/short_version=\"$short\"|; s|^application/version=.*|application/version=\"$short\"|; s|^version/name=.*|version/name=\"$short\"|; s|^version/code=.*|version/code=$((ma * 10000 + mi * 100 + pa))|" export_presets.cfg
grep -E '^(config/version|update/repo|net/relay)=' project.godot
grep -E '^version/(code|name)=' export_presets.cfg
