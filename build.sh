#!/bin/sh
# Build GNU Midnight Commander 4.8.14 natively on SCO OpenServer 5.0.7.
#
# Run on the SCO machine, in a writable directory (use /u1, not /).
# Output: ./install/, the contents of $PREFIX.
#
# Needs:
#   - GCC 3.4.6 or newer. The stock 2.95.3 will not do; mc is built -std=gnu99.
#   - glib 2.14 or newer. 4.8.14 is the last release that accepts one this
#     old, and the newest that can be built here. See README.md.
#   - bzip2 and gtar to unpack the upstream tarballs.
#
# S-Lang 2.3.3 is built here as a private static dependency. mc dropped its
# bundled S-Lang after 4.6 and OpenServer ships only S-Lang 1.4.9, which mc
# rejects. Linking it statically keeps the installed binaries free of any
# runtime library path.
#
#   ./build.sh
#   PREFIX=/opt/K/Tachytelic/MC/4.8.14 ./build.sh    # for the VOLs package

set -e

SCRIPT_DIR=`cd \`dirname "$0"\` && pwd`
VERSION=4.8.14
SLANG_VERSION=2.3.3

TARBALL=mc-${VERSION}.tar.bz2
SRCDIR=mc-${VERSION}
URL=https://ftp.osuosl.org/pub/midnightcommander/${TARBALL}

SLANG_TARBALL=slang-${SLANG_VERSION}.tar.bz2
SLANG_SRCDIR=slang-${SLANG_VERSION}
SLANG_URL=https://www.jedsoft.org/releases/slang/${SLANG_TARBALL}

PREFIX=${PREFIX:-/usr/local/mc-${VERSION}}
SLANG_ROOT=$SCRIPT_DIR/slang-root

CC="${CC:-/usr/local/bin/gcc-3.4.6}"
export CC
PATH=/usr/local/bin:/usr/gnu/bin:/usr/ccs/bin:/usr/bin:/bin
export PATH

# glib 2.18.3 lives in /usr/local; the gwxlibs glib in /usr/lib is 2.8.4 and
# too old. Put /usr/local first so pkg-config finds the right one.
PKG_CONFIG_PATH=/usr/local/lib/pkgconfig:/usr/lib/pkgconfig
export PKG_CONFIG_PATH

# ------------------------------------------------------------ preflight ----

$CC --version >/dev/null 2>&1 || {
    echo "ERROR: $CC not found. Set CC to a GCC 3.4.6 or newer." >&2
    exit 1
}

pkg-config --atleast-version=2.14 glib-2.0 || {
    echo "ERROR: glib 2.14 or newer not found by pkg-config." >&2
    echo "       Found: `pkg-config --modversion glib-2.0 2>/dev/null`" >&2
    exit 1
}
echo "Using glib `pkg-config --modversion glib-2.0`"

GLIB_LIBS=`pkg-config --libs glib-2.0`

# sftpfs needs libssh2. If it is present, its pkg-config file names zlib as a
# private requirement, and on a box where a zlib package has been removed the
# stale /usr/local/lib/pkgconfig/zlib.pc symlink makes pkg-config fail even
# though gwxlibs still provides libz and zlib.h. Supply a local .pc for zlib
# in that case rather than editing anything under /usr/local.
SFTP_OPT=--disable-vfs-sftp
SFTP_LIBS=""
if [ -f /usr/local/lib/libssh2.a ] || [ -f /usr/local/lib/libssh2.so ]; then
    # "if ! cmd" is not valid in the original Bourne shell, which is /bin/sh
    # here, so the test is written the long way round.
    if pkg-config --exists zlib 2>/dev/null; then
        ZVER=""
    else
        ZVER=`grep '#define ZLIB_VERSION' /usr/include/zlib.h 2>/dev/null |
              sed 's/.*"\(.*\)".*/\1/'`
    fi
    if [ -n "$ZVER" ]; then
        mkdir -p "$SCRIPT_DIR/pkgconfig"
        cat > "$SCRIPT_DIR/pkgconfig/zlib.pc" <<EOF
prefix=/usr
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: zlib
Description: zlib compression library
Version: $ZVER
Libs: -L\${libdir} -lz
Cflags: -I\${includedir}
EOF
        PKG_CONFIG_PATH="$SCRIPT_DIR/pkgconfig:$PKG_CONFIG_PATH"
        export PKG_CONFIG_PATH
    fi
    if pkg-config --atleast-version=1.2.5 libssh2 2>/dev/null; then
        SFTP_OPT=--enable-vfs-sftp
        # --static, because libssh2 here is a static archive and its own
        # dependencies have to be named on the final link too.
        SFTP_LIBS=`pkg-config --static --libs libssh2`
        echo "Using libssh2 `pkg-config --modversion libssh2`; sftp VFS enabled"
    fi
fi
if [ "$SFTP_OPT" = --disable-vfs-sftp ]; then
    echo "libssh2 not usable; sftp VFS disabled"
fi

fetch () {
    if [ -f "$2" ]; then return 0; fi
    if which curl >/dev/null 2>&1; then
        curl -kLO "$1" || true
    elif which wget >/dev/null 2>&1; then
        wget --no-check-certificate "$1" || true
    fi
    if [ ! -s "$2" ]; then
        rm -f "$2"
        echo "ERROR: could not download $2. Copy it across by other means:" >&2
        echo "       $1" >&2
        exit 1
    fi
}

# ---------------------------------------------------------------- S-Lang ---

if [ ! -f "$SLANG_ROOT/lib/libslang.a" ]; then
    fetch "$SLANG_URL" "$SLANG_TARBALL"
    rm -rf "$SLANG_SRCDIR"
    bzip2 -dc "$SLANG_TARBALL" | gtar xf -

    echo "Configuring S-Lang ${SLANG_VERSION}..."
    cd "$SLANG_SRCDIR"
    ./configure --prefix="$SLANG_ROOT" >/dev/null

    # Only the library is wanted. The interpreter modules do not build here:
    # socket-module.c uses in_addr_t, which OpenServer does not define. mc
    # does not use them.
    echo "Compiling S-Lang ${SLANG_VERSION}..."
    cd src
    gmake static

    mkdir -p "$SLANG_ROOT/include" "$SLANG_ROOT/lib"
    cp objs/libslang.a "$SLANG_ROOT/lib/"
    cp slang.h slcurses.h "$SLANG_ROOT/include/"
    cd "$SCRIPT_DIR"
fi

# -------------------------------------------------------------------- mc ---

fetch "$URL" "$TARBALL"

rm -rf "$SRCDIR"
bzip2 -dc "$TARBALL" | gtar xf -

cd "$SRCDIR"

echo "Applying SCO patch..."
patch -p1 < "$SCRIPT_DIR/patches/mc-${VERSION}-sco.patch"

echo "Configuring mc ${VERSION} for $PREFIX..."
# ACCEPT_INFERIOR_RM_PROGRAM: SCO's rm exits non-zero on "rm -f" with no
#   operands, which automake 1.14 treats as fatal.
# LIBS: libtool drops the static libglib-2.0.a from the dependency chain of
#   the convenience libraries, so glib has to be named on the final link.
#   -lsocket and -lm are needed by glib and S-Lang respectively, and libssh2
#   is in the same position as glib when the sftp VFS is enabled.
# --disable-vfs-smb:  the bundled Samba helpers do not build here.
ACCEPT_INFERIOR_RM_PROGRAM=yes ./configure \
    --prefix="$PREFIX" \
    --with-screen=slang \
    --with-slang-includes="$SLANG_ROOT/include" \
    --with-slang-libs="$SLANG_ROOT/lib" \
    --without-x \
    --disable-nls \
    $SFTP_OPT \
    --disable-vfs-smb \
    CC="$CC" \
    CFLAGS="-O2" \
    LIBS="$GLIB_LIBS $SFTP_LIBS -lm -lsocket"

echo "Compiling..."
gmake

echo "Staging into $SCRIPT_DIR/install/..."
# MKDIR_P: automake's install-sh -d emulation of "mkdir -p" fails on SCO,
#   whose ls reports a missing directory as an error it does not expect.
rm -rf "$SCRIPT_DIR/stage" "$SCRIPT_DIR/install"
gmake install DESTDIR="$SCRIPT_DIR/stage" MKDIR_P="mkdir -p" mkdir_p="mkdir -p"

mkdir -p "$SCRIPT_DIR/install"
( cd "$SCRIPT_DIR/stage$PREFIX" && find . -print | cpio -pdum "$SCRIPT_DIR/install" ) >/dev/null 2>&1
rm -rf "$SCRIPT_DIR/stage"

echo "Stripping..."
for b in mc mcedit mcview mcdiff; do
    [ -f "$SCRIPT_DIR/install/bin/$b" ] && strip "$SCRIPT_DIR/install/bin/$b" 2>/dev/null || true
done

echo
ls -l "$SCRIPT_DIR/install/bin/"
echo
echo "Built for PREFIX=$PREFIX."
echo "The binaries have that path compiled in, so they must be installed there."
echo
echo "Test it:"
echo "  $SCRIPT_DIR/install/bin/mc -V"
echo
echo "To package:"
echo "  gtar czf mc-${VERSION}-sco.tar.gz install"
