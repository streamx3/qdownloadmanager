#!/usr/bin/env bash
# Build on the target Debian/Ubuntu release. Never installs into the host system.
set -Eeuo pipefail

usage() {
    cat <<'HELP'
Usage: scripts/build-deb.sh [options]

Prompts for a Qt 6.9+ Linux kit if --qt-prefix is omitted.
  --qt-prefix PATH      Qt kit prefix, e.g. ~/Qt/6.10.2/gcc_64
  --output-dir PATH     Destination for the verified .deb (default: repo/dist)
  --jobs N              Parallel build jobs (default: number of CPUs)
  --revision N          Debian package revision (default: 1)
  --maintainer TEXT     Maintainer field (default: QDownloadManager contributors)
  --qt-license-dir PATH Copy supplied Qt license notices into the package
  --skip-smoke-test     Skip the app/bridge integration run; still check dependencies
  -h, --help            Show this help

Run as a regular user on Linux. Requires CMake 3.21+, Ninja, a C++17 compiler,
Python 3, dpkg-dev, binutils, file, and patchelf. Each run uses a fresh build
folder under build/deb. The script does not install dependencies or register Chrome.
HELP
}
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
require_value() { [[ $# -ge 2 && -n $2 && $2 != --* ]] || fail "Missing value for $1"; }
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
qt_prefix=''
output_dir="$repo/dist"
jobs=''
revision=1
maintainer='QDownloadManager contributors'
qt_license_dir=''
smoke_test=1
while (($#)); do
    case "$1" in
        --qt-prefix) require_value "$@"; qt_prefix=$2; shift 2 ;;
        --output-dir) require_value "$@"; output_dir=$2; shift 2 ;;
        --jobs) require_value "$@"; jobs=$2; shift 2 ;;
        --revision) require_value "$@"; revision=$2; shift 2 ;;
        --maintainer) require_value "$@"; maintainer=$2; shift 2 ;;
        --qt-license-dir) require_value "$@"; qt_license_dir=$2; shift 2 ;;
        --skip-smoke-test) smoke_test=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) fail "Unknown option: $1 (use --help)" ;;
    esac
done
[[ $(uname -s) == Linux ]] || fail 'Build the .deb on Linux, using a Linux Qt kit; macOS/Windows cross-builds are not supported.'
[[ $EUID -ne 0 ]] || fail 'Run this script as your regular user, not with sudo.'
for tool in cmake cpack ninja c++ python3 dpkg dpkg-deb dpkg-shlibdeps readelf ldd file patchelf nproc; do
    command -v "$tool" >/dev/null || fail "Missing $tool. See docs/linux-packaging.md for prerequisites."
done
jobs=${jobs:-$(nproc)}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || fail '--jobs must be a positive integer.'
[[ $revision =~ ^[1-9][0-9]*$ ]] || fail '--revision must be a positive integer.'
[[ $maintainer != *$'\n'* && $maintainer != *$'\r'* ]] || fail 'The maintainer must be a single line.'
if [[ -z $qt_prefix ]]; then
    printf 'Qt Linux kit directory (for example %s/Qt/6.10.2/gcc_64): ' "$HOME" >&2
    IFS= read -r qt_prefix || fail 'No Qt path received. Use --qt-prefix PATH for noninteractive builds.'
fi
[[ $qt_prefix == \~/* ]] && qt_prefix="$HOME/${qt_prefix:2}"
[[ -n $qt_prefix && -d $qt_prefix ]] || fail 'Qt directory does not exist.'
qt_prefix=$(cd -- "$qt_prefix" && pwd -P)
[[ $qt_prefix != *';'* && $qt_prefix != *$'\n'* ]] || fail 'Qt paths containing semicolons or newlines are not supported.'
qt_config="$qt_prefix/lib/cmake/Qt6/Qt6Config.cmake"
[[ -f $qt_config ]] || fail "No lib/cmake/Qt6/Qt6Config.cmake in $qt_prefix. Select the kit (gcc_64 or linux_gcc_arm64), not its parent version folder."
qtpaths="$qt_prefix/bin/qtpaths"
[[ -x $qtpaths ]] || qtpaths="$qt_prefix/bin/qtpaths6"
[[ -x $qtpaths ]] || fail 'The selected kit has no executable bin/qtpaths or bin/qtpaths6.'
qt_version=$("$qtpaths" --qt-version) || fail 'Cannot run Qt tools. Check that the selected kit matches this Linux machine and its architecture.'
[[ $qt_version =~ ^6\.[0-9]+\.[0-9]+$ ]] || fail "Expected a released Qt 6 kit, got: $qt_version"
dpkg --compare-versions "$qt_version" ge 6.9.0 || fail "Qt 6.9+ is required; selected $qt_version."
if [[ -n $qt_license_dir ]]; then
    [[ -d $qt_license_dir ]] || fail '--qt-license-dir is not a directory.'
    qt_license_dir=$(cd -- "$qt_license_dir" && pwd -P)
fi
mkdir -p -- "$output_dir" "$repo/build/deb"
output_dir=$(cd -- "$output_dir" && pwd -P)
build_dir=$(mktemp -d "$repo/build/deb/package.XXXXXX")
trap 'printf "Build failed. Build files and logs are retained in %s\n" "$build_dir" >&2' ERR
printf 'Qt: %s (%s)\nArchitecture: %s\nBuild directory: %s\n' "$qt_version" "$qt_prefix" "$(dpkg --print-architecture)" "$build_dir"

# Explicit Qt6_DIR and a new cache prevent an earlier kit from being reused.
cmake -S "$repo" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF \
    -DCMAKE_PREFIX_PATH="$qt_prefix" -DQt6_DIR="$(dirname -- "$qt_config")" \
    -DCMAKE_INSTALL_PREFIX=/usr -DQDM_BUILD_DEB=ON \
    -DQT_DEPLOY_USE_PATCHELF=ON \
    -DQDM_DEB_REVISION="$revision" -DQDM_DEB_MAINTAINER="$maintainer" \
    -DQDM_QT_LICENSE_DIR="$qt_license_dir"
cmake --build "$build_dir" --parallel "$jobs"
mkdir -p "$build_dir/package"
# CPack failures (e.g. dpkg-shlibdeps errors) are long enough to scroll off; keep them.
cpack --config "$build_dir/CPackConfig.cmake" -G DEB -B "$build_dir/package" 2>&1 | tee "$build_dir/cpack.log"
shopt -s nullglob
packages=("$build_dir/package/"*.deb)
[[ ${#packages[@]} -eq 1 ]] || fail 'Expected exactly one .deb from CPack.'
package=${packages[0]}
extracted="$build_dir/extracted"
dpkg-deb --extract "$package" "$extracted"
# Do not let a Qt development environment conceal a broken deployment.
clean_env=(env -u LD_LIBRARY_PATH -u LD_PRELOAD -u QT_PLUGIN_PATH -u QT_QPA_PLATFORM_PLUGIN_PATH -u QML_IMPORT_PATH -u QML2_IMPORT_PATH -u QTDIR)
"${clean_env[@]}" python3 "$repo/scripts/verify-linux-package.py" "$extracted"
if ((smoke_test)); then
    "${clean_env[@]}" python3 "$repo/tests/integration.py" \
        --app "$extracted/usr/lib/qdownloadmanager/bin/qdownloadmanager" \
        --host "$extracted/usr/lib/qdownloadmanager/bin/qdm-native-host"
fi
# Do not silently replace an earlier test artifact; use --revision to distinguish it.
destination="$output_dir/$(basename -- "$package")"
[[ ! -e $destination ]] || fail "Already exists: $destination. Use a new --revision or --output-dir."
cp -- "$package" "$destination"
printf '\nPackage ready: %s\nInstall on the matching Linux release with:\n  sudo apt install %q\n' "$destination" "$destination"
