#!/usr/bin/env bash
# Turnip (Mesa Vulkan) for Adreno 8xx (830 = Snapdragon 8 Elite), KGSL, private HAL.
# Same Meson options as build-turnip.sh, but source = whitebelyash/mesa-unified, branch turnip/gen8
# (the community A8xx stack; experimental). Override with MESA_REF / MESA_REPO.
# UNTESTED on a device: verify with `vulkaninfo` / the m2v probe before trusting it.
set -euo pipefail
out=$(cd "$(dirname "$0")/../.." && pwd)/build/080-turnip
ndk=${ANDROID_NDK_HOME:?set ANDROID_NDK_HOME}
toolchain=$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
repo=${MESA_REPO:-https://github.com/whitebelyash/mesa-unified}
ref=${MESA_REF:-turnip/gen8}
mkdir -p "$out"
scratch=$(mktemp -d "$out/mesa-a8xx.XXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
cd "$scratch"
git clone --depth 1 --branch "$ref" "$repo" mesa
git -C mesa rev-parse HEAD | tee "$out/turnip-a8xx.commit"
cat > android.ini <<INI
[constants]
toolchain = '$toolchain'
[binaries]
c = toolchain / 'aarch64-linux-android29-clang'
cpp = toolchain / 'aarch64-linux-android29-clang++'
ar = toolchain / 'llvm-ar'
strip = toolchain / 'llvm-strip'
pkg-config = 'pkgconf'
[built-in options]
cpp_args = ['-fno-exceptions', '-fno-rtti']
cpp_link_args = ['-static-libstdc++']
[host_machine]
system = 'android'
cpu_family = 'aarch64'
cpu = 'armv8'
endian = 'little'
[properties]
needs_exe_wrapper = true
pkg_config_libdir = '/nonexistent'
INI
meson setup out mesa --cross-file android.ini --wrap-mode=nofallback --buildtype=release \
    -Doptimization=3 -Dplatforms=android -Dplatform-sdk-version=29 -Dandroid-stub=true \
    -Dandroid-libbacktrace=disabled -Degl=disabled -Dgallium-drivers= -Dvulkan-drivers=freedreno \
    -Dfreedreno-kmds=kgsl -Dllvm=disabled -Dxmlconfig=disabled -Dexpat=disabled -Dzstd=disabled
ninja -C out -j "${JOBS:-$(nproc)}" src/freedreno/vulkan/{libvulkan_freedreno.so,freedreno_icd.armv8.json}
meson install -C out --no-rebuild --tags runtime --strip --destdir "$scratch/stage"
mv "$scratch/stage/usr/local/lib/libvulkan_freedreno.so" "$out/turnip-a8xx.so"
sha256sum "$out/turnip-a8xx.so"
