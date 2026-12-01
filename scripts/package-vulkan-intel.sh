#!/bin/bash
# Package an existing x86_64 Llama.app and a Vulkan-enabled llama.cpp build.
set -euo pipefail
if [ "$#" -ne 4 ]; then
  echo "用法: $0 <Llama.app> <llama.cpp构建目录> <Vulkan SDK macOS目录> <输出App路径>" >&2
  exit 2
fi
app=$1
build=$2
sdk=$3
out=$4
bin="$(cd "$build/bin" && pwd -P)"
for path in "$app/Contents/MacOS/Llama" "$bin/llama" "$bin/libggml-vulkan.dylib" "$sdk/lib/libvulkan.1.dylib" "$sdk/lib/libMoltenVK.dylib"; do
  [ -e "$path" ] || { echo "缺少文件: $path" >&2; exit 1; }
done
[ ! -e "$out" ] || { echo "输出路径已存在: $out" >&2; exit 1; }
file "$bin/llama" | grep -q 'x86_64' || { echo '引擎不包含 x86_64 架构' >&2; exit 1; }
file "$app/Contents/MacOS/Llama" | grep -q 'x86_64' || { echo 'App 不包含 x86_64 架构' >&2; exit 1; }
mkdir -p "$(dirname "$out")"
ditto "$app" "$out"
engine="$out/Contents/Resources/llama-engine"
rm -rf "$engine"
mkdir -p "$engine"
cp -R "$bin/." "$engine/"
mv "$engine/llama" "$engine/llama-bin"
cp -L "$sdk/lib/libvulkan.1.dylib" "$engine/libvulkan.1.dylib"
cp -L "$sdk/lib/libMoltenVK.dylib" "$engine/libMoltenVK.dylib"
# Copy Homebrew OpenSSL libraries if the build links to them; do not bundle other
# unrelated system files. The app is intended for the machine it was built on.
for lib in libssl.3.dylib libcrypto.3.dylib; do
  dep=$(otool -L "$engine/llama-bin" | awk -v lib="$lib" '$1 ~ ("/" lib "$") {print $1; exit}')
  if [ -n "$dep" ]; then cp -L "$dep" "$engine/$lib"; fi
done
cat > "$engine/MoltenVK_icd.json" <<'JSON'
{"file_format_version":"1.0.0","ICD":{"library_path":"./libMoltenVK.dylib","api_version":"1.3.0","is_portability_driver":true}}
JSON
cat > "$engine/llama" <<'WRAPPER'
#!/bin/bash
engine_dir="$(cd "$(dirname "$0")" && pwd)"
export VK_ICD_FILENAMES="$engine_dir/MoltenVK_icd.json"
export VK_DRIVER_FILES="$engine_dir/MoltenVK_icd.json"
exec "$engine_dir/llama-bin" "$@"
WRAPPER
chmod +x "$engine/llama"
for f in "$engine"/*; do
  [ -f "$f" ] && [ ! -L "$f" ] || continue
  file "$f" | grep -q 'Mach-O' || continue
  if otool -l "$f" | grep -Fq "path $bin "; then
    install_name_tool -delete_rpath "$bin" "$f"
  fi
  if ! otool -l "$f" | grep -q 'path @loader_path '; then
    install_name_tool -add_rpath '@loader_path' "$f"
  fi
  for lib in libssl.3.dylib libcrypto.3.dylib; do
    dep=$(otool -L "$f" | awk -v lib="$lib" '$1 ~ ("/" lib "$") && $1 !~ /^@/ {print $1; exit}')
    if [ -n "$dep" ]; then
      [ -f "$engine/$lib" ] || cp -L "$dep" "$engine/$lib"
      install_name_tool -change "$dep" "@loader_path/$lib" "$f"
    fi
  done
done
codesign --force --deep --sign - "$out"
codesign --verify --deep --strict "$out"
echo "已生成: $out"
