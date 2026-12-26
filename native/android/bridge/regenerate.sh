#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
# Linux x86_64. The pinned FRB executable, Rust 1.88.0 and Dart 3.5.4 must be on PATH.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$1")
work=$(realpath -m "$2")
mkdir "$work"
mkdir "$work"/{src,bin,generator} "$work/generator/lib"
git -C "$repo" archive 95cca3f661f635b3cc85c04935fe8d96d8f432ef | tar -xf - -C "$work/src"
git -C "$repo/libs/hbb_common" archive fae47e024dd83cef6aaecde0aa7d11731df11649 | tar -xf - -C "$work/src/libs/hbb_common"
cp "$here"/pubspec.{yaml,lock} "$work/generator/"
(cd "$work/generator" && dart pub get --enforce-lockfile)

# Version 1.x needs the true root ID, even when dependency resolution is skipped.
# Only package locations and the workspace root are used to generate bindings.
export REAL_CARGO=$(command -v cargo)
cat > "$work/bin/cargo" <<'WRAPPER'
#!/usr/bin/env bash
set -euo pipefail
if [[ $1 == metadata ]]; then
    "$REAL_CARGO" "$@" --no-deps | python3 -c '
import json,sys
data=json.load(sys.stdin)
root=next(p for p in data["packages"] if p["manifest_path"]==data["workspace_root"]+"/Cargo.toml")
data["resolve"]={"root":root["id"],"nodes":[]}
json.dump(data,sys.stdout)'
else
    exec "$REAL_CARGO" "$@"
fi
WRAPPER
chmod +x "$work/bin/cargo"
export PATH="$work/bin:$PATH" CARGO="$work/bin/cargo"
cd "$work/src"
flutter_rust_bridge_codegen --rust-input "$work/src/src/flutter_ffi.rs" \
  --dart-output "$work/generator/lib/generated_bridge.dart" \
  --dart-root "$work/generator" --c-output "$work/src/flutter/macos/Runner/bridge_generated.h" \
  --llvm-path /usr/lib/llvm-16
for name in generated_bridge.dart generated_bridge.freezed.dart; do
    cmp "$here/$name" "$work/generator/lib/$name"
done
printf '%s\n' "Both files match."
