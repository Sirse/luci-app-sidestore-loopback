#!/bin/sh
# Run from the repository root with apk-tools 3.
set -eu
umask 022
export LC_ALL=C
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
    SOURCE_DATE_EPOCH=$(git log -1 --format=%ct)
fi
export SOURCE_DATE_EPOCH

case $# in
    1) dist=$1; set -- ;;
    3) dist=$1; private_key=$2; public_key=$3; set -- --sign-key "$private_key" ;;
    *) echo "Usage: $0 DIST [PRIVATE_KEY PUBLIC_KEY]" >&2; exit 2 ;;
esac

name=$(sed -n 's/^PKG_NAME:=//p' Makefile)
version=${APK_VERSION:-$(sed -n 's/^PKG_VERSION:=//p' Makefile)-r$(sed -n 's/^PKG_RELEASE:=//p' Makefile)}
package="$dist/$name-$version.apk"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$dist" "$work/data/www" "$work/keys"
cp -R root/. "$work/data/"
cp -R htdocs/. "$work/data/www/"
find "$work/data" -type d -exec chmod 755 {} +
find "$work/data" -type f -exec chmod 644 {} +
chmod 755 "$work/data/etc/init.d/sidestore-loopback"

# OpenWrt's default_postinst and sysupgrade use these package records.
(
    cd "$work/data"
    find . -type f | sed 's/^\.//' | sort > "$work/files"
    mkdir -p lib/apk/packages
    metadata="lib/apk/packages/$name"
    mv "$work/files" "$metadata.list"
    config=/etc/config/sidestore_loopback
    echo "$config" > "$metadata.conffiles"
    checksum=$(sha256sum ".$config")
    printf '%s %s\n' "$config" "${checksum%% *}" > "$metadata.conffiles_static"
)

apk mkpkg "$@" \
    --info "name:$name" --info "version:$version" --info "arch:noarch" \
    --info "description:LuCI support for SideStore / LocalDevVPN Loopback" \
    --info "license:Apache-2.0" --info "depends:luci-base nftables" \
    --script post-install:scripts/post-install \
    --script post-upgrade:scripts/post-upgrade \
    --script pre-deinstall:scripts/pre-deinstall \
    --files "$work/data" --output "$package"

[ "$#" -gt 0 ] || exit 0
cp "$public_key" "$work/keys/"
spec="\${name}-\${version}.apk"
apk mkndx "$@" --keys-dir "$work/keys" --pkgname-spec "$spec" \
    --output "$dist/test.adb" "$package"
apk mkndx "$@" --keys-dir "$work/keys" --pkgname-spec "${RELEASE_URL:?}/$spec" \
    --output "$dist/packages.adb" "$package"
apk verify --keys-dir "$work/keys" "$package" "$dist/test.adb" "$dist/packages.adb"
