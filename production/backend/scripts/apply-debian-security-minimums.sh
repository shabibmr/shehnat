#!/bin/sh
# Targeted runtime remediation from Debian tracker snapshot 4f909842...
# Signed configured APT repositories only. Fail if fixed source versions unavailable.
set -eu
export DEBIAN_FRONTEND=noninteractive
packages='libc-bin libc6 libzstd1 libpam-modules-bin libpam-modules libpam-runtime libpam0g bsdutils libblkid1 libmount1 libsmartcols1 libuuid1 mount util-linux util-linux-extra zlib1g'
apt-get update
apt-get install -y --no-install-recommends --only-upgrade $packages
# Each actual installed binary must map to the expected source and fixed floor.
for package in $packages; do
    record=$(dpkg-query -W -f='${db:Status-Status} ${source:Package} ${source:Version}\n' "$package")
    set -- $record
    [ "$#" -eq 3 ] && [ "$1" = installed ] || exit 1
    case "$package:$2" in
        libc-bin:glibc|libc6:glibc) floor='2.36-9+deb12u15' ;;
        libzstd1:libzstd) floor='1.5.4+dfsg2-5+deb12u1' ;;
        libpam-modules-bin:pam|libpam-modules:pam|libpam-runtime:pam|libpam0g:pam) floor='1.5.2-6+deb12u3' ;;
        bsdutils:util-linux|libblkid1:util-linux|libmount1:util-linux|libsmartcols1:util-linux|libuuid1:util-linux|mount:util-linux|util-linux:util-linux|util-linux-extra:util-linux) floor='2.38.1-5+deb12u4' ;;
        zlib1g:zlib) floor='1:1.2.13.dfsg-1+deb12u1' ;;
        *) echo "Unexpected source package identity for $package" >&2; exit 1 ;;
    esac
    if ! dpkg --compare-versions "$3" ge "$floor"; then
        echo "Security floor unavailable: $package source $2 installed $3 requires $floor" >&2
        exit 1
    fi
    printf '%s %s %s >= %s\n' "$package" "$2" "$3" "$floor"
done
