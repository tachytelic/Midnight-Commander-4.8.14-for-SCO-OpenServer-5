# GNU Midnight Commander 4.8.14 for SCO OpenServer 5

A working build of [GNU Midnight Commander 4.8.14](https://midnight-commander.org/)
(May 2015) for **SCO OpenServer 5.0.7**: two pane file manager, built-in
editor, viewer, diff viewer, and virtual filesystems for archives, FTP and
ssh.

```
$ mc -V
GNU Midnight Commander 4.8.14
Built with GLib 2.18.3
Using the S-Lang library with terminfo database
With builtin Editor
With subshell support as default
With support for background operations
With mouse support on xterm
With multiple codepages support
Virtual File Systems: cpiofs, tarfs, sfs, extfs, ftpfs, sftpfs, fish
```

## Why 4.8.14 and not 4.8.33

Skunkware's mc is **4.5.41**, from November 1999. Upstream's current release
is 4.8.33. What can actually be built on OpenServer is decided by glib, and
the cutoff is sharp:

| mc | glib required | On OpenServer 5.0.7 |
|---|---|---|
| 4.6.2 | 1.2.6 or any 2.x | builds |
| 4.7.x | >= 2.8 | builds |
| 4.8.1 to 4.8.6 | >= 2.8 | builds |
| 4.8.7 to 4.8.13 | >= 2.12 | builds |
| **4.8.14** | **>= 2.14** | **builds, and is the newest that does** |
| 4.8.15 to 4.8.26 | >= 2.26 | no |
| 4.8.27 to 4.8.32 | >= 2.30 | no |
| 4.8.33 | >= 2.32 | no |

The newest glib available for OpenServer is 2.18.3. glib 2.26 and later need
working POSIX threads and the atomic builtins GCC grew in 4.1. OpenServer
5.0.7 has neither: there is no native pthreads, only GNU Pth's cooperative
emulation, and the newest compiler that runs here is GCC 3.4.6. Porting a
newer glib is a larger job than porting mc, so 4.8.14 is the ceiling until
that changes.

## What this gets you over Skunkware's 4.5.41

**Security.** 4.5.41 predates every mc advisory. It carries the stack overflow
in `vfs_s_resolve_symlink` ([CVE-2003-1023](https://nvd.nist.gov/vuln/detail/CVE-2003-1023),
remote code execution while converting a symlink), the `extfs.c` buffer
underflow, several format string bugs and the insecure temporary file
handling, all fixed in 4.6.0 or later. It also still ships `mcfs`, the old mc
network file server, which upstream removed as a liability.

**Function.**

- **mcdiff**, a built-in diff and merge viewer. 4.5.41 has nothing like it.
- A rewritten viewer, and an editor with undo, bookmarks, macros and syntax
  highlighting for languages that did not exist in 1999.
- UTF-8 and multiple codepages, skins, 256 colour, italic text.
- A reworked VFS layer: **sftp** through libssh2, `fish` over ssh with
  resumable transfers, and extfs handlers for 7z, rar, zip and iso.
- Configurable keybindings, panel filters, faster directory size
  calculation, and two decades of crash fixes.

**Weight lost.** 4.5.41 still carries the GNOME frontend (`gmc`), `gtkedit`,
a Tk frontend and the OS/2, NT and DOS ports. All gone by 4.6.

## What is not included

- **smbfs.** The bundled Samba helpers do not build here.
- **IPv6.** OpenServer's stack is IPv4 only. ftpfs assumes RFC 2553
  unconditionally; the patch supplies the missing types so it builds, and FTP
  then works over IPv4. See below.
- **Translations.** Built `--disable-nls`, so the interface is English.
- **Files over 2 GB.** `off_t` is 32 bit on this platform.
- **Spell checking in mcedit.** No aspell on the box.

## Install

> **Fresh SCO box?** Install [curl with TLS](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5)
> and [tar](https://github.com/tachytelic/Tar-1.34-for-SCO-OpenServer-5) first.

```sh
# On the SCO box, as root:
curl -LO https://github.com/tachytelic/Midnight-Commander-4.8.14-for-SCO-OpenServer-5/releases/download/v1.0.0/mc-4.8.14-sco.tar.gz
gtar xzf mc-4.8.14-sco.tar.gz
mv install /usr/local/mc-4.8.14
```

OpenServer's own curl 7.15.0 comes first on the stock `PATH`, and its OpenSSL
0.9.7g predates TLS 1.2, so GitHub answers it with `tlsv1 alert protocol
version` whether or not you pass `-k`. Call the ported curl by its full path
instead:

```sh
/usr/local/bin/curl -LO https://github.com/tachytelic/Midnight-Commander-4.8.14-for-SCO-OpenServer-5/releases/download/v1.0.0/mc-4.8.14-sco.tar.gz
```

The binaries have `/usr/local/mc-4.8.14` compiled into them, because that is
where they look for skins, syntax files, help and the extfs scripts. Install
somewhere else and mc starts with "Unable to load 'default' skin".

Put it on your `PATH`, or link the four commands onto the default one:

```sh
for b in mc mcedit mcview mcdiff; do
    ln -sf /usr/local/mc-4.8.14/bin/$b /usr/local/bin/$b
done
```

Nothing here displaces a stock tool: OpenServer ships no mc.

Man pages are at `/usr/local/mc-4.8.14/share/man/man1/`. SCO's `man` takes its
search path from `MANPATH`:

```sh
MANPATH=/usr/local/mc-4.8.14/share/man:/usr/man man mc
```

### Terminal

mc uses terminfo. `TERM=xterm` and `TERM=ansi` both work as shipped. For
`xterm-256color`, OpenServer's terminfo database has no entry; see the
[termcap and terminfo note](https://github.com/tachytelic/Top-3.8beta1-for-SCO-OpenServer-5#if-top-says-no-termcap-entry)
in the top port, which covers the same ground.

The subshell (`Ctrl-O`) uses `$SHELL`. SCO's `/bin/sh` is the original Bourne
shell and gives a usable but plain prompt line; bash gives the full
directory-tracking behaviour.

## VOLs package

`custom`-installable media is in `vols/`, for installing through Software
Manager rather than by unpacking a tarball.

```sh
# On the SCO box, as root:
mkdir -p /tmp/vols/TAPE
cd /tmp/vols/TAPE
BASE=https://github.com/tachytelic/Midnight-Commander-4.8.14-for-SCO-OpenServer-5/releases/download/v1.0.0
for v in 000 001 002; do curl -LO $BASE/VOL.000.$v; done

/etc/custom -i -z /tmp/vols/TAPE -p Tachytelic:MC
```

The same three files are in `vols/` in this repository, if you would rather
clone than download.

Check it, and remove it, with:

```sh
/etc/custom -p Tachytelic:MC -v strict
/etc/custom -p Tachytelic:MC -r
```

Files land under `/opt/K/Tachytelic/MC/4.8.14/`, with `/usr/local/bin/mc`,
`mcedit`, `mcview`, `mcdiff` and the man pages exported to `/usr/local`. The
VOLs build has `/opt/K/Tachytelic/MC/4.8.14` compiled in as its prefix, so its
data files are found where `custom` puts them and no separate copy is needed
under `/usr/local`.

To rebuild the media:

```sh
PREFIX=/opt/K/Tachytelic/MC/4.8.14 ./build.sh
cp -r install /u1/stage/mc
cd /u1/stage/mc/bin && for b in mcedit mcview mcdiff; do rm -f $b; cp mc $b; done
sh /u1/mkvol.sh -c MC -V 4.8.14 -t /u1/stage/mc -d "GNU Midnight Commander 4.8.14"
```

`mcedit`, `mcview` and `mcdiff` are symlinks to `mc` in the tarball, and are
replaced by copies for the VOLs package. CDMT records a symlink faithfully, as
a `SYML` with its own `EXPORT`, and `custom -i` installs it correctly, but
`custom -r` then removes the component while leaving those three export
symlinks behind, dangling. Four real binaries cost about 3.5 MB of media and
remove cleanly.

## Building from source

```sh
# on /u1, not /
./build.sh
```

It fetches the two upstream tarballs if they are absent, applies
`patches/mc-4.8.14-sco.patch`, and stages the result into `./install/`.

To build the tree the VOLs package is made from:

```sh
PREFIX=/opt/K/Tachytelic/MC/4.8.14 ./build.sh
```

### What it needs

- **GCC 3.4.6 or newer.** The stock 2.95.3 will not do; mc is built
  `-std=gnu99`.
- **glib 2.14 or newer**, found by `pkg-config`. This is the one prerequisite
  that is not stock. The glib used here is 2.18.3, which is **skglib**, the
  Pth-based glib in SCO's own VMware Tools source drop of 2010, installed at
  `/usr/local`. The glib that comes with OpenServer in `SCO:gwxlibs` is 2.8.4
  and too old.
- **bzip2 and gtar** to unpack the upstream tarballs.

- **libssh2 1.2.5 or newer**, for the sftp VFS. Optional: `build.sh` enables
  sftp when it finds one and says so, and builds without it otherwise. The
  binary shipped here was built against libssh2 1.8.0 with OpenSSL 1.0.2q, so
  it has sftp. If libssh2's pkg-config file cannot be resolved because a zlib
  package has been removed from under it, the script writes a local `zlib.pc`
  rather than touching anything under `/usr/local`.

### S-Lang

mc dropped its bundled S-Lang after 4.6, and OpenServer ships only S-Lang
1.4.9, which mc rejects. `build.sh` therefore builds **S-Lang 2.3.3** first,
into a private `slang-root/` beside the script, and links it statically. Only
the library is built: the interpreter modules do not compile here, because
`socket-module.c` uses `in_addr_t`, which OpenServer does not define, and mc
does not use them.

Nothing has to be installed system wide, and the finished binary needs no
`LD_LIBRARY_PATH`. glib, S-Lang, libssh2 and OpenSSL are all linked
statically, leaving it needing only `libgnuintl.so.4`, `libz.so.1`,
`libm.so.1`, `libsocket.so.2`, `libnsl.so` and `libc.so.1`, all stock.

## What the patch does

One new file, `lib/sco-compat.h`, included from `lib/global.h`, guarded by
`_SCO_DS` so it is inert anywhere else. It supplies four things OpenServer
5.0.7 does not have:

- **`strcasecmp()` and `strncasecmp()`.** Both are in libc, but declared in
  `<strings.h>`, which mc does not include. Without a declaration `ext.c`
  fails to compile.
- **`suseconds_t`.** Not defined by any system header. `find.c` uses it.
- **`struct sockaddr_storage`, `struct sockaddr_in6` and `AF_INET6`.** mc
  4.8's ftpfs assumes RFC 2553 unconditionally and OpenServer's stack is IPv4
  only. `getaddrinfo()`, `getnameinfo()`, `struct addrinfo`, `NI_MAXHOST` and
  `NI_NUMERICHOST` are all present, so declaring the three missing types is
  enough to build. `AF_INET6` is defined as 24, above the system's `AF_MAX` of
  20, so it can never match a family the stack returns and the IPv6 arms of
  ftpfs's switches are simply unreachable. `struct sockaddr_in` leads with a
  `short sin_family`, so `ss_family` aliases it correctly.

Three build-time settings are passed by `build.sh` rather than patched in:

- `ACCEPT_INFERIOR_RM_PROGRAM=yes`, because SCO's `rm -f` with no operands
  exits non-zero and automake 1.14 treats that as fatal.
- glib named explicitly in `LIBS`, because libtool drops the static
  `libglib-2.0.a` from the dependency chain of mc's convenience libraries and
  the final link then has several hundred undefined `g_*` symbols.
- `MKDIR_P="mkdir -p"` at install time, because automake's `install-sh -d`
  emulation of `mkdir -p` misreads SCO's `ls` and aborts.

## Tested on

Built with GCC 3.4.6 against glib 2.18.3 on OpenServer 5.0.7 (the ESXi build
server, `scosysv`). The panels, menus, line drawing, editor, viewer and diff
viewer were checked over an xterm. ftpfs was checked against the live
`ftp2.sco.com` archive over IPv4.

The tarball and the VOLs package were both installed and run on a second
machine, a Proxmox virtio-scsi guest running 5.0.7. The full VOLs lifecycle
was exercised there: `custom -i -z` installed and created the export symlinks,
`custom -v strict` reported 0 discrepancies, all four commands ran through
`/usr/local/bin`, and `custom -r` removed every file and symlink, leaving no
`/opt/K/Tachytelic/MC`.

## See also

- [curl 7.88.1 for SCO](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5),
  the prerequisite for the downloads above, and
  [tar 1.34 for SCO](https://github.com/tachytelic/Tar-1.34-for-SCO-OpenServer-5)
  to unpack them.
- [OpenSSH 10.5p1 for SCO](https://github.com/tachytelic/OpenSSH-10.5p1-for-SCO-OpenServer-5),
  which is what mc's `fish` and `sftp` filesystems talk to.
- [More SCO OpenServer 5 binaries](https://tachytelic.net/2017/07/sco-openserver-5-binaries/),
  the hub for all of these.
