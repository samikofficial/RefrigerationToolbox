#!/usr/bin/env bash
# Reproducible macOS build script for CoolProp v8.1.0 static XCFramework (iOS arm64 + Simulator arm64/x86_64).
# Requires: macOS, Xcode 15+, CMake 3.24+, Python 3, git.
# Output:   build/CoolProp.xcframework (with module.modulemap exposing CoolPropC)

set -euo pipefail

COOLPROP_TAG="${COOLPROP_TAG:-v8.1.0}"
MIN_IOS_VERSION="${MIN_IOS_VERSION:-17.0}"
WORK_DIR="$(pwd)/.build-coolprop-xcframework"
SRC_DIR="${WORK_DIR}/CoolProp"
OUT_DIR="$(pwd)/build/CoolProp.xcframework"

echo "==> Preparing CoolProp ${COOLPROP_TAG} in ${WORK_DIR}"
mkdir -p "${WORK_DIR}" "$(dirname "${OUT_DIR}")"

if [[ ! -d "${SRC_DIR}" ]]; then
  git clone --branch "${COOLPROP_TAG}" --depth 1 --recursive https://github.com/CoolProp/CoolProp.git "${SRC_DIR}"
fi

build_slice() {
  local name="$1"
  local sysroot="$2"
  local archs="$3"
  local bdir="${WORK_DIR}/build-${name}"

  echo "==> Building slice: ${name} (${sysroot}, archs=${archs})"
  rm -rf "${bdir}"
  cmake -S "${SRC_DIR}" -B "${bdir}" -G Xcode \
    -DCOOLPROP_STATIC_LIBRARY=ON \
    -DCOOLPROP_SHARED_LIBRARY=OFF \
    -DCOOLPROP_NO_TESTS=ON \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_SYSROOT="${sysroot}" \
    -DCMAKE_OSX_ARCHITECTURES="${archs}" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="${MIN_IOS_VERSION}" \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY

  cmake --build "${bdir}" --config Release --target CoolProp -- -quiet
}

build_slice "iphoneos" "iphoneos" "arm64"
build_slice "iphonesimulator" "iphonesimulator" "arm64;x86_64"

echo "==> Merging simulator fat library"
SIM_LIB="${WORK_DIR}/libCoolProp-sim.a"
lipo -create \
  "${WORK_DIR}/build-iphonesimulator/Release-iphonesimulator/libCoolProp.a" \
  -output "${SIM_LIB}"

IOS_LIB="${WORK_DIR}/build-iphoneos/Release-iphoneos/libCoolProp.a"

echo "==> Preparing C module headers & module.modulemap"
HEADERS_DIR="${WORK_DIR}/headers"
rm -rf "${HEADERS_DIR}"
mkdir -p "${HEADERS_DIR}"
cp "${SRC_DIR}/include/CoolPropLib.h" "${HEADERS_DIR}/CoolPropLib.h"
cat > "${HEADERS_DIR}/module.modulemap" <<'EOF'
module CoolPropC {
    header "CoolPropLib.h"
    export *
}
EOF

echo "==> Packaging ${OUT_DIR}"
rm -rf "${OUT_DIR}"
xcodebuild -create-xcframework \
  -library "${IOS_LIB}" -headers "${HEADERS_DIR}" \
  -library "${SIM_LIB}" -headers "${HEADERS_DIR}" \
  -output "${OUT_DIR}"

echo "==> Done: ${OUT_DIR}"
echo "Link CoolProp.xcframework into your Xcode target (or binaryTarget in Package.swift) to activate #if canImport(CoolPropC)."
