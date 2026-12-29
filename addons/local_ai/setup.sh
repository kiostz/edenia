#!/bin/bash
# Installs the add-on that runs the AI model. Nothing is downloaded twice, and a file with a
# wrong fingerprint stops the script.
#   setup.sh          the ready-made add-on for this PC, and the model of the game
#   setup.sh build    compiles the add-on for this PC
#   setup.sh android  compiles the add-on for Android phones
#   setup.sh models   both models, for the trial
#   setup.sh pack     makes the zip that the first line downloads
# Needs Git Bash on Windows. Compiling needs the Android SDK with CMake 3.22.1; for Android
# also its NDK.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
project=$(cd "$here/../.." && pwd)
cache=${LOCAL_AI_CACHE:-$HOME/.cache/local_ai}
builds=build-$(echo "$here" | cksum | cut -d" " -f1) # two copies of the project never share a build
case "$(uname -s)" in
	MINGW* | MSYS*) ;;
	*) echo "setup: only Windows is set up so far; see README.md"; exit 1 ;;
esac
sdk=${ANDROID_HOME:-$LOCALAPPDATA/Android/Sdk}
models=$(cygpath "$APPDATA")/Godot/app_userdata/edenia/ai_models

# The ready-made add-on. After `pack`: the next number, its fingerprint, and a release.
ADDON=1
ADDON_SUM=0eefe619ea4e3586fd7c3273bdd25094b16dc83d8d63830622cd52cdbaca101c
page=https://github.com/kiostz/edenia/releases/tag/local-ai-$ADDON
zip=local_ai-$ADDON-windows.zip

LLAMA=b13801
NDK=28.2.13676358
CMAKE_VERSION=3.22.1
llama_files=https://github.com/ggml-org/llama.cpp/releases/download/$LLAMA
llama_source=https://raw.githubusercontent.com/ggml-org/llama.cpp/$LLAMA

# check <file> <sha256>
check() {
	echo "$2 *$1" | sha256sum --status -c - || { echo "setup: wrong fingerprint, delete it and try again: $1"; exit 1; }
}

# fetch <address> <file> <sha256>
fetch() {
	if [ ! -f "$2" ]; then
		echo "setup: downloading $(basename "$2")"
		mkdir -p "$(dirname "$2")"
		curl -fL --retry 3 -C - --progress-bar -o "$2.part" "$1"
		check "$2.part" "$3"
		mv "$2.part" "$2"
	else
		check "$2" "$3"
	fi
}

# unpack <file> <folder>: a half unpacked folder is never taken for a whole one.
unpack() {
	[ -d "$2" ] && return
	rm -rf "${2:?}.part"
	mkdir -p "$2.part"
	case "$1" in
		*.zip) unzip -q "$1" -d "$2.part" ;;
		*) tar xzf "$1" -C "$2.part" ;;
	esac
	mv "$2.part" "$2"
}

# GitHub shows a private repo's files only to a signed-in browser, so this one may fail.
fetch_ready_made() {
	if [ ! -f "$cache/$zip" ]; then
		echo "setup: downloading $zip"
		mkdir -p "$cache"
		# Some versions of curl report success after a 404, so the file itself is the proof.
		rm -f "$cache/$zip.part"
		curl -fL --retry 3 --progress-bar -o "$cache/$zip.part" "${page/tag/download}/$zip" || rm -f "$cache/$zip.part"
		if [ ! -s "$cache/$zip.part" ]; then
			echo "setup: GitHub didn't give the file. Download $zip in the browser from"
			echo "  $page"
			echo "put it in the folder"
			echo "  $(cygpath -w "$cache")"
			echo "and run setup.sh again."
			exit 1
		fi
		mv "$cache/$zip.part" "$cache/$zip"
	fi
	check "$cache/$zip" "$ADDON_SUM"
	mkdir -p "$here/windows"
	unzip -qo "$cache/$zip" -d "$here/windows"
}

pack() {
	local folder=$cache/pack-$ADDON
	[ -f "$here/windows/local_ai.dll" ] || { echo "setup: nothing to pack, run setup.sh build first"; exit 1; }
	rm -rf "${folder:?}" "$cache/$zip"
	mkdir -p "$folder/licences"
	cp "$here"/windows/*.dll "$folder/"
	cp "$cache/llama-$LLAMA-android/llama-$LLAMA/LICENSE" "$folder/licences/llama.cpp.txt"
	cp "$cache/llama-$LLAMA-windows/LICENSE-LLVM-OpenMP" "$folder/licences/llvm-openmp.txt"
	cp "$cache/godot-cpp-10.0.1/godot-cpp-10.0.1-stable/LICENSE.md" "$folder/licences/godot-cpp.txt"
	cp "$cache/llvm-mingw-20261215/llvm-mingw-20261215-ucrt-x86_64/LICENSE.TXT" "$folder/licences/llvm-mingw.txt"
	# Windows' own tar; Git Bash has no zip.
	(cd "$folder" && /c/Windows/System32/tar.exe -a -cf "$(cygpath -w "$cache/$zip")" *)
	echo "setup: made $(cygpath -w "$cache/$zip")"
	echo "setup: its fingerprint, for ADDON_SUM: $(sha256sum < "$cache/$zip" | cut -d" " -f1)"
	echo "setup: attach it to a release with the tag local-ai-$ADDON"
}

fetch_tools() {
	fetch https://codeload.github.com/godotengine/godot-cpp/zip/refs/tags/10.0.1-stable "$cache/godot-cpp-10.0.1.zip" 4f35a8e29276de2235c877f1963bf22286b33f920acc847d405d7d1f7a781ab4
	fetch https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-x86_64.zip "$cache/llvm-mingw-20261215.zip" 3a8a99a53ba23f48e8f9c41214e3170a97aeb1b0b7d9dd2eb4e2c514669a2797
	unpack "$cache/godot-cpp-10.0.1.zip" "$cache/godot-cpp-10.0.1"
	unpack "$cache/llvm-mingw-20261215.zip" "$cache/llvm-mingw-20261215"
	compiler=$(cygpath -m "$cache/llvm-mingw-20261215/llvm-mingw-20261215-ucrt-x86_64")
	headers=$cache/llama-$LLAMA-headers
	while read -r path sum; do
		fetch "$llama_source/$path" "$headers/$(basename "$path")" "$sum"
	done < "$here/src/llama_headers.txt"
}

# build <name> <engine folder> <CMake options...>
build() {
	local name=$1 engine=$2 cmake
	shift 2
	cmake=$(cygpath -m "$sdk/cmake/$CMAKE_VERSION/bin")
	[ -f "$cmake/cmake.exe" ] || { echo "setup: CMake $CMAKE_VERSION is missing; install it in Android Studio's SDK Manager"; exit 1; }
	echo "setup: building for $name"
	"$cmake/cmake.exe" -S "$(cygpath -m "$here/src")" -B "$(cygpath -m "$cache/$builds-$name")" -G Ninja \
		-DCMAKE_MAKE_PROGRAM="$cmake/ninja.exe" -DCMAKE_BUILD_TYPE=Release \
		-DPython3_EXECUTABLE="$compiler/python/bin/python.exe" \
		-DGODOTCPP_TARGET=template_release -DGODOTCPP_API_VERSION=4.8 \
		-DGODOT_CPP="$(cygpath -m "$cache/godot-cpp-10.0.1/godot-cpp-10.0.1-stable")" \
		-DLLAMA_DIR="$(cygpath -m "$engine")" -DLLAMA_HEADERS="$(cygpath -m "$headers")" "$@" > "$cache/$builds-$name.log" 2>&1 \
		&& "$cmake/ninja.exe" -C "$(cygpath -m "$cache/$builds-$name")" >> "$cache/$builds-$name.log" 2>&1 \
		|| { tail -20 "$cache/$builds-$name.log"; echo "setup: the build for $name failed, see $cache/$builds-$name.log"; exit 1; }
}

build_pc() {
	local engine=$cache/llama-$LLAMA-windows
	fetch "$llama_files/llama-$LLAMA-bin-win-vulkan-x64.zip" "$engine.zip" 302b14a070213d5d51ffa39feb1ca55e1036f3a86ca02278d364af42b5b481a1
	unpack "$engine.zip" "$engine"
	build windows "$engine" -DCMAKE_CXX_COMPILER="$compiler/bin/x86_64-w64-mingw32-clang++.exe" -DCMAKE_C_COMPILER="$compiler/bin/x86_64-w64-mingw32-clang.exe"
	mkdir -p "$here/windows"
	cp "$engine"/{llama,ggml,ggml-base,libomp}.dll "$engine"/ggml-cpu-*.dll "$cache/$builds-windows/local_ai.dll" "$here/windows/"
}

build_android() {
	local engine=$cache/llama-$LLAMA-android ndk file
	ndk=$(cygpath -m "$sdk/ndk/$NDK")
	[ -d "$ndk" ] || { echo "setup: NDK $NDK is missing; install it in Android Studio's SDK Manager"; exit 1; }
	fetch "$llama_files/llama-$LLAMA-bin-android-arm64.tar.gz" "$engine.tar.gz" 83a746ac4a56c8aa0cf1648883b37a0263179c35ca189e5fc7b91ab05e295ab2
	unpack "$engine.tar.gz" "$engine"
	engine=$(dirname "$(find "$engine" -name libllama.so)")
	build android "$engine" -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-28
	mkdir -p "$here/android"
	cp "$cache/$builds-android/local_ai.so" "$here/android/"
	for file in "$engine"/lib{llama,ggml,ggml-base}.so "$engine"/libggml-cpu-*.so; do
		"$compiler/bin/llvm-strip.exe" --strip-unneeded -o "$(cygpath -m "$here/android/$(basename "$file")")" "$(cygpath -m "$file")"
	done
}

# engine_files <windows|android>: the engine's libraries, as lines for the .gdextension file.
engine_files() {
	[ -d "$here/$1" ] || return 0
	find "$here/$1" -type f \( -name '*.dll' -o -name '*.so' \) ! -name 'local_ai.*' | sort | while read -r file; do
		printf '\t"res://addons/local_ai/%s/%s": "",\n' "$1" "$(basename "$file")"
	done
}

# Names the engine's libraries for the export, and tells Godot about the add-on.
install() {
	local list=$project/.godot/extension_list.cfg entry=res://addons/local_ai/local_ai.gdextension line
	while IFS= read -r line; do
		case "$line" in
			@WINDOWS@) engine_files windows ;;
			@ANDROID@) engine_files android ;;
			*) printf '%s\n' "$line" ;;
		esac
	done < "$here/local_ai.gdextension.in" > "$here/local_ai.gdextension"
	# Godot 4.8 crashes when a first --import finds an add-on that isn't in this list yet.
	mkdir -p "$project/.godot"
	grep -qxF "$entry" "$list" 2>/dev/null || echo "$entry" >> "$list"
}

fetch_small_model() {
	fetch https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF/resolve/6ab461498e2023f6e3c1baea90a8f0fe38ab64d0/Qwen3.5-0.8B-Q4_K_M.gguf "$models/Qwen3.5-0.8B-Q4_K_M.gguf" bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517
}

fetch_large_model() {
	fetch https://huggingface.co/unsloth/Qwen3.5-2B-GGUF/resolve/f6d5376be1edb4d416d56da11e5397a961aca8ae/Qwen3.5-2B-Q4_K_M.gguf "$models/Qwen3.5-2B-Q4_K_M.gguf" aaf42c8b7c3cab2bf3d69c355048d4a0ee9973d48f16c731c0520ee914699223
}

case "${1:-all}" in
	all) fetch_ready_made; install; fetch_small_model ;;
	build) fetch_tools; build_pc; install ;;
	android) fetch_tools; build_android; install ;;
	models) fetch_small_model; fetch_large_model ;;
	pack) pack ;;
	*) sed -n '2,10p' "$0"; exit 1 ;;
esac
echo "setup: done"
