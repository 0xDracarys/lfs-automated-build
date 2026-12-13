#!/usr/bin/env bash
# ============================================================================
# lfs-vulnbox.sh — "Practice Targets" layer (FULL HOUSE version)
# Opt-in only: the build calls this when ENABLE_VULNBOX=true and
# VULNBOX_PACKAGES lists targets, e.g. VULNBOX_PACKAGES=juice-shop,dvwa,webgoat
#
#   juice-shop : OWASP Juice Shop (prebuilt node bundle) — port 3000
#   dvwa       : Damn Vulnerable Web App  — lighttpd + PHP + MySQL, port 80/9000
#   webgoat    : OWASP WebGoat 8 (Java)   — port 8080 (+ WebWolf 9090)
#
# Graceful by design: a target that fails only logs a warning — never kills
# the build. Launcher: /usr/bin/vulnbox-start (+ vulnbox-stop).
# ============================================================================
set -u

LFS="${LFS:-/mnt/lfs}"
LFS_TGT="${LFS_TGT:-x86_64-lfs-linux-gnu}"
SRC="$LFS/sources"
PKG_LIST="${VULNBOX_PACKAGES:-juice-shop}"
BUILDLOG="$LFS/build-logs/vulnbox-$(date +%Y%m%d-%H%M%S).log"
export CPPFLAGS="${CPPFLAGS:--I$LFS/usr/include}"
export LDFLAGS="${LDFLAGS:--L$LFS/usr/lib}"
export PKG_CONFIG_PATH="${PKG_CONFIG_PATH:-$LFS/usr/lib/pkgconfig}"

log(){ echo "[vulnbox] $*"; }
warn(){ log "⚠️  $*"; echo "WARN: $*" >> "$BUILDLOG" 2>&1; tail -n 8 "$BUILDLOG" 2>/dev/null | sed 's/^/[vulnbox-log] /'; }
fatal(){ log "❌ $*"; echo "FATAL: $*" >> "$BUILDLOG" 2>&1; tail -n 25 "$BUILDLOG" 2>/dev/null | sed 's/^/[vulnbox-log] /'; exit 1; }
download(){
    local f="$1"; shift
    [ -s "$SRC/$f" ] && { log "✓ Already downloaded: $f"; return 0; }
    local u
    for u in "$@"; do
        wget -q --timeout=90 --tries=3 -O "$SRC/$f" "$u" && [ -s "$SRC/$f" ] && \
            { log "✓ Downloaded: $f"; return 0; }
    done
    warn "download failed: $f"; return 1
}
run(){ echo "+ $*" >> "$BUILDLOG" 2>&1; "$@" >> "$BUILDLOG" 2>&1 || return 1; }

log "=== PRACTICE TARGETS LAYER: $PKG_LIST ==="

# Destination dirs exist BEFORE any download success/failure branch — v3 lesson:
# $LFS/opt was previously created only inside branches that had already
# succeeded, so every later copy silently failed when the first download died.
mkdir -p "$LFS/opt" "$LFS/opt/webgoat" "$LFS/usr/lib" 2>>"$BUILDLOG" || warn "opt dirs create failed"
has_js=false;  printf '%s' "$PKG_LIST" | grep -q 'juice-shop' && has_js=true
has_dvwa=false; printf '%s' "$PKG_LIST" | grep -q 'dvwa'        && has_dvwa=true
has_wg=false;  printf '%s' "$PKG_LIST" | grep -q 'webgoat'      && has_wg=true

# ============================================================ 1. Juice Shop
if [ "$has_js" = true ]; then
    # v20.x bundles ship for node22/node24/node26 — pin node22 to match them.
    # v3.2 lesson: Juice Shop 20.x bundles an ESM-only dependency (proxy-agent);
    # Node enabled require() of ES modules starting 22.12 — 22.11 died with
    # ERR_REQUIRE_ESM on boot. Pin a 22.x with require(ESM) enabled.
    NODEV="v22.14.0"
    log "--- Juice Shop ---"
    if [ -x "$LFS/usr/local/bin/node" ]; then
        log "✓ node already installed"
    else
        if download "node-$NODEV-linux-x64.tar.xz" "https://nodejs.org/dist/$NODEV/node-$NODEV-linux-x64.tar.xz"; then
            mkdir -p "$LFS/usr/local/bin"
            if tar -xf "$SRC/node-$NODEV-linux-x64.tar.xz" -C "$LFS/usr/local" 2>>"$BUILDLOG"; then
                ln -sfn "/usr/local/node-$NODEV-linux-x64/bin/node" "$LFS/usr/local/bin/node"
                ln -sfn "/usr/local/node-$NODEV-linux-x64/bin/npm"  "$LFS/usr/local/bin/npm"
                ln -sfn "/usr/local/node-$NODEV-linux-x64/bin/npx"  "$LFS/usr/local/bin/npx"
                log "✅ node $NODEV installed"
            else warn "node extract failed"; fi
        fi
    fi
    if [ -d "$LFS/opt/juice-shop" ]; then
        log "✓ Juice Shop already installed"
    else
        # NOTE: linux x64 bundles are .tgz (v20 era); the old v15 .zip URL 404'd.
        if download "juice-shop-20.3.0_node22.tgz" \
            "https://github.com/juice-shop/juice-shop/releases/download/v20.3.0/juice-shop-20.3.0_node22_linux_x64.tgz" \
            "https://github.com/juice-shop/juice-shop/releases/download/v20.2.0/juice-shop-20.2.0_node22_linux_x64.tgz"; then
            rm -rf "$LFS/opt/juice-shop-tmp"
            mkdir -p "$LFS/opt/juice-shop-tmp"
            if tar -xzf "$SRC/juice-shop-20.3.0_node22.tgz" -C "$LFS/opt/juice-shop-tmp" 2>>"$BUILDLOG"; then
                top="$(find "$LFS/opt/juice-shop-tmp" -mindepth 1 -maxdepth 1 -type d | head -1)"
                if [ -n "$top" ] && [ "$(find "$LFS/opt/juice-shop-tmp" -mindepth 1 -maxdepth 1 | wc -l)" = "1" ]; then
                    mv "$top" "$LFS/opt/juice-shop"
                else
                    mv "$LFS/opt/juice-shop-tmp" "$LFS/opt/juice-shop"
                fi
                rm -rf "$LFS/opt/juice-shop-tmp"
                log "✅ Juice Shop installed at /opt/juice-shop"
            else warn "juice-shop extract failed"; fi
        fi
    fi
fi

# ============================================================ 2. DVWA stack
if [ "$has_dvwa" = true ]; then
    log "--- DVWA: MariaDB 11.4 server (prebuilt bintar, MySQL-compatible) ---"
    if [ -x "$LFS/opt/mysql/bin/mysqld" ]; then
        log "✓ MariaDB already installed"
    else
        # MySQL's CDN purged the 8.0.x prebuilt tarballs (all 404 now);
        # MariaDB's archive keeps stable bintars — DVWA speaks to it fine.
        if download "mariadb-11.4.5-linux-systemd-x86_64.tar.gz" \
            "https://archive.mariadb.org/mariadb-11.4.5/bintar-linux-systemd-x86_64/mariadb-11.4.5-linux-systemd-x86_64.tar.gz"; then
            mkdir -p "$LFS/opt" "$LFS/usr/local/bin"
            if tar -xzf "$SRC/mariadb-11.4.5-linux-systemd-x86_64.tar.gz" -C "$LFS/opt" 2>>"$BUILDLOG"; then
                ln -sfn /opt/mariadb-11.4.5-linux-systemd-x86_64 "$LFS/opt/mysql"
                # v3.1 WSL-import lesson: the container's libncursesw replaced
                # $LFS/usr/lib/libncursesw.so.6.4 (the LFS-built version is
                # self-contained; Debian's dlopens a separate libtinfo.so.6 the
                # minimal root doesn't have) — every binary in the guest then
                # died with "libtinfo.so.6: cannot open". Only ADD missing
                # libs, never overwrite anything the root already has.
                ship_missing_lib(){ # copy container lib ONLY if the target lacks it
                    local src="$1" name
                    name="$(basename "$src")"
                    [ -e "$LFS/usr/lib/$name" ] && return 0
                    cp -aL "$src" "$LFS/usr/lib/$name" 2>>"$BUILDLOG"
                }
                for pat in libaio.so* libcrypt.so*; do
                    for lib in /lib/x86_64-linux-gnu/$pat /usr/lib/x86_64-linux-gnu/$pat; do
                        [ -e "$lib" ] && ship_missing_lib "$lib"
                    done
                done
                # libcrypt.so.1 may be a tiny ld-script stub in some distros —
                # make sure a REAL ELF (>=32KB) landed in the target.
                if [ -e "$LFS/usr/lib/libcrypt.so.1" ] && \
                   [ "$(stat -c%s "$LFS/usr/lib/libcrypt.so.1" 2>/dev/null)" -lt 32768 ]; then
                    for real in $(find /lib/x86_64-linux-gnu /usr/lib/x86_64-linux-gnu \
                                   -name 'libcrypt.so.*.*.*' 2>/dev/null); do
                        if [ "$(stat -c%s "$real")" -ge 32768 ]; then
                            cp -aL "$real" "$LFS/usr/lib/libcrypt.so.1"
                            break
                        fi
                    done
                fi
                # Self-healing dependency scan: MariaDB's binaries list their own
                # NEEDED libs — copy any the minimal root lacks straight from the
                # container, so libsystemd.so.0 and friends arrive automatically
                # instead of needing one-off hand-shipping per visit.
                if [ -e "$LFS/opt/mysql/bin/mysqld" ]; then
                    while read -r soname; do
                        case "$soname" in
                            libc.so*|libm.so*|libdl*|libpthread*|librt*|ld-linux*) continue ;;
                        esac
                        [ -e "$LFS/usr/lib/$soname" ] && continue
                        found=""
                        for d in /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu /usr/lib /lib; do
                            if [ -e "$d/$soname" ]; then found="$d/$soname"; break; fi
                        done
                        if [ -n "$found" ]; then
                            cp -aL "$found" "$LFS/usr/lib/$soname" 2>>"$BUILDLOG"
                        else
                            log "warn: mysqld needs $soname but container lacks it"
                        fi
                    done < <(objdump -p "$LFS/opt/mysql/bin/mysqld" 2>/dev/null | awk '/NEEDED/{print $2}')
                fi
                log "✅ MariaDB 11.4.5 (server + client) at /opt/mysql (compat path)"
                # v3.4 labs evidence: the container may LACK libs the MariaDB
                # bintar needs (libgcrypt.so.20 / libsystemd.so.0 / liblz4.so.1 /
                # libcap.so.2 / libzstd.so.1) — the NEEDED-shipper can only copy
                # what the container itself has. Fetch missing ones from distro
                # pools (jammy glibc 2.35 ≤ target 2.38) and extract via ar+tar
                # (dpkg not guaranteed). Graceful: a dead URL is a warning, the
                # build continues.
                fetch_lib_from_deb() { # $1=pool-url $2=debprefix $3=soname
                    [ -e "$LFS/usr/lib/$3" ] && return 0
                    local listing name url tmp work libfile
                    listing=$(curl -fsSL "$1" 2>>"$BUILDLOG") || return 1
                    name=$(printf '%s\n' "$listing" | grep -o "$2_[^\"]*_amd64\.deb" | sort | tail -1) || true
                    [ -n "$name" ] || return 1
                    url="$1$name"
                    tmp="$SRC/deb-$name"
                    curl -fsSL -o "$tmp" "$url" 2>>"$BUILDLOG" || { rm -f "$tmp"; return 1; }
                    work="$SRC/.debx$$"; rm -rf "$work"; mkdir -p "$work"
                    ( cd "$work" && ar x "$tmp" ) 2>>"$BUILDLOG" || { rm -f "$tmp"; rm -rf "$work"; return 1; }
                    if [ -f "$work/data.tar.xz" ]; then tar -xJf "$work/data.tar.xz" -C "$work" 2>>"$BUILDLOG"
                    elif [ -f "$work/data.tar.zst" ]; then ( cd "$work" && tar --zstd -xf data.tar.zst ) 2>>"$BUILDLOG"
                    elif [ -f "$work/data.tar.gz" ]; then tar -xzf "$work/data.tar.gz" -C "$work" 2>>"$BUILDLOG"
                    fi
                    libfile=$(find "$work" -name "$3*" 2>/dev/null | head -1)
                    if [ -n "$libfile" ]; then
                        cp -aL "$libfile" "$LFS/usr/lib/$3" 2>>"$BUILDLOG" \
                            && log "✅ shipped $3 from distro deb"
                    fi
                    rm -f "$tmp"; rm -rf "$work"
                    [ -e "$LFS/usr/lib/$3" ]
                }
                for soname in libsystemd.so.0 libgcrypt.so.20 liblz4.so.1 libcap.so.2 libzstd.so.1; do
                    [ -e "$LFS/usr/lib/$soname" ] && continue
                    case "$soname" in
                        libsystemd.so.0) pools="s/systemd" prefix="libsystemd0" ;;
                        libgcrypt.so.20) pools="libg/libgcrypt20" prefix="libgcrypt20" ;;
                        liblz4.so.1)     pools="l/lz4" prefix="liblz4-1" ;;
                        libcap.so.2)     pools="libc/libcap2" prefix="libcap2" ;;
                        libzstd.so.1)    pools="libz/libzstd" prefix="libzstd1" ;;
                    esac
                    # try jammy first, Debian bookworm as backup
                    if ! fetch_lib_from_deb "http://archive.ubuntu.com/ubuntu/pool/main/$pools/" "$prefix" "$soname"; then
                        fetch_lib_from_deb "https://deb.debian.org/debian/pool/main/$pools/" "$prefix" "$soname" \
                            || log "warn: could not fetch $soname from distro pools"
                    fi
                done
            else warn "mariadb extract failed"; fi
        fi
    fi

    log "--- DVWA: PHP 8.4 (compiling; mysqli via bundled mysqlnd) ---"
    if [ ! -x "$LFS/usr/bin/php-cgi" ]; then
        if download "php-8.4.15.tar.xz" \
            "https://www.php.net/distributions/php-8.4.15.tar.xz" \
            "https://github.com/php/php-src/archive/refs/tags/php-8.4.15.tar.gz"; then
            # Always start from a clean tree: a failed attempt leaves a
            # config.cache that poisons retries (same lesson as glibc).
            rm -rf "$SRC/php-8.4.15" "$SRC/php-src-php-8.4.15"
            run tar -xf "$SRC/php-8.4.15.tar.xz" -C "$SRC"
            # cd in the PARENT shell (a ( cd … ) test if would only move the
            # subshell — v3.1 lesson: ./configure then ran from the wrong cwd).
            prev_dir="$(pwd)"
            if [ -d "$SRC/php-8.4.15" ] && cd "$SRC/php-8.4.15"; then
                php_dir="$SRC/php-8.4.15"
            elif [ -d "$SRC/php-src-php-8.4.15" ] && cd "$SRC/php-src-php-8.4.15"; then
                php_dir="$SRC/php-src-php-8.4.15"
            else
                php_dir=""
            fi
            if [ -n "$php_dir" ]; then
                # v3.4 lesson: the CROSS build "succeeded" (configure/make/install
                # all status 0) but produced NO $LFS/usr/bin/php-cgi — and the
                # shipped minimal root's gcc can't even produce executables
                # (-lgcc missing), so no guest-side rebuild either. Fix: build
                # NATIVE in the container (its glibc ≤ target glibc), install
                # with DESTDIR="$LFS", and let the NEEDED-shipper carry
                # libgcc_s.so.1 and friends into the root.
                # --disable-all keeps it libc-only (no zlib/libxml on the host);
                # mysqli/session/filter are bundled; sqlite/phar/pear off.
                # PHP builds NATIVE with the host cc: the $LFS-pointing
                # CPPFLAGS/LDFLAGS exported at the top would make the host
                # linker read the LFS libc.so script ("C compiler cannot
                # create executables"). Clear them for this build only.
                _SAV_CPPFLAGS="${CPPFLAGS:-}"; _SAV_LDFLAGS="${LDFLAGS:-}"
                _SAV_PKGCFG="${PKG_CONFIG_PATH:-}"; _SAV_CFLAGS="${CFLAGS:-}"
                unset CPPFLAGS LDFLAGS PKG_CONFIG_PATH
                # dvwa-fix 2026-12-13: run #7 shipped NO php-cgi at all and the
                # failure was swallowed by warn(). Root causes fixed here:
                # (a) PHP 8.2.13 predates host GCC 15 — bumped to 8.4.15 and
                #     pin gnu17 + downgrade GCC15-hardened errors explicitly
                #     instead of inheriting whatever the workflow exports.
                # (b) --enable-mysqli is NOT a real flag (configure warned
                #     "unrecognized options" and built NO mysqli — DVWA would
                #     fatal even with php-cgi present). Correct: --with-mysqli.
                # (c) DVWA also wants gd (captcha) + mbstring; both need host
                #     dev libs (workflow apt: libpng-dev libjpeg-dev
                #     zlib1g-dev libonig-dev). If configure rejects them
                #     (deps missing), fall back to the minimal set so php-cgi
                #     + mysqli still ship.
                export CFLAGS="-std=gnu17 -O2 -Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types -Wno-error=implicit-int"
                php_configure() {
                    ./configure --prefix=/usr --disable-all \
                        --enable-cli --enable-cgi --enable-session --enable-filter \
                        --with-mysqli=mysqlnd --enable-pdo --with-pdo-mysql=mysqlnd \
                        --enable-mbstring --enable-gd --with-jpeg \
                        --without-pcre-jit --without-libxml --without-pear \
                        >> "$BUILDLOG" 2>&1
                }
                php_configure_minimal() {
                    ./configure --prefix=/usr --disable-all \
                        --enable-cli --enable-cgi --enable-session --enable-filter \
                        --with-mysqli=mysqlnd --enable-pdo --with-pdo-mysql=mysqlnd \
                        --without-pcre-jit --without-libxml --without-pear \
                        >> "$BUILDLOG" 2>&1
                }
                if ! php_configure; then
                    warn "php full configure failed (gd/mbstring deps?) - retrying minimal"
                    # distclean after a failed configure leaves a tree whose
                    # Makefile has "No rule to make target 'cli'" (verified
                    # locally 2026-12-13) — re-extract a clean tree instead.
                    cd "$SRC" && rm -rf "$php_dir" \
                        && tar -xf "$SRC/php-8.4.15.tar.xz" -C "$SRC" >> "$BUILDLOG" 2>&1 \
                        && cd "$php_dir" \
                        && php_configure_minimal || warn "php minimal configure failed"
                fi
                run make -j4 \
                    && run make DESTDIR="$LFS" INSTALL_ROOT="$LFS" install \
                    || warn "php build/install failed"
                # NOTE: PHP's build system ignores DESTDIR — it stages through
                # INSTALL_ROOT instead. Without it, `make install` writes to the
                # HOST's /usr/bin and the LFS tree gets nothing.
                CPPFLAGS="${_SAV_CPPFLAGS}"; LDFLAGS="${_SAV_LDFLAGS}"
                PKG_CONFIG_PATH="${_SAV_PKGCFG}"; CFLAGS="${_SAV_CFLAGS}"
                export CPPFLAGS LDFLAGS PKG_CONFIG_PATH CFLAGS
                # php.ini for sessions/uploads (DVWA needs one to behave).
                # Production variant: warnings/errors go to the log, not into
                # pages — displayed warnings break DVWA's header() redirects.
                # (The file lives in the source tree; `make install` with
                # --disable-all does not stage the templates anywhere.)
                [ -f "$php_dir/php.ini-production" ] \
                    && cp "$php_dir/php.ini-production" "$LFS/usr/lib/php.ini" 2>>"$BUILDLOG" \
                    || warn "php.ini-production missing from source tree"
                cd "$prev_dir"
            else
                warn "php source dir missing (extract failed?)"
            fi
        fi
        # ship host-only deps of the built binaries (same rules as mysqld).
        # dvwa-fix: recurse into shipped libs too — gd pulls libpng/libjpeg/
        # libz, mbstring pulls libonig; direct-NEEDED-only shipping leaves
        # transitive deps behind and php-cgi dies at exec in the guest.
        ship_needed_recursive() {
            local target="$1" soname found d
            while read -r soname; do
                case "$soname" in
                    libc.so*|libm.so*|libdl*|libpthread*|librt*|ld-linux*) continue ;;
                esac
                [ -e "$LFS/usr/lib/$soname" ] && continue
                found=""
                for d in /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu /usr/lib /lib; do
                    [ -e "$d/$soname" ] && { found="$d/$soname"; break; }
                done
                if [ -n "$found" ]; then
                    cp -aL "$found" "$LFS/usr/lib/$soname" 2>>"$BUILDLOG"
                    ship_needed_recursive "$LFS/usr/lib/$soname"
                else
                    log "warn: $target needs $soname but host lacks it"
                fi
            done < <(objdump -p "$target" 2>/dev/null | awk '/NEEDED/{print $2}')
        }
        for bin in "$LFS/usr/bin/php-cgi" "$LFS/usr/bin/php"; do
            [ -x "$bin" ] && ship_needed_recursive "$bin"
        done
        # dvwa-fix: never again ship silently without PHP. Verify binary AND
        # mysqli (native binary runs on the build host), dump the build log
        # tail to stdout so the Actions log shows the real error.
        if [ -x "$LFS/usr/bin/php-cgi" ] && "$LFS/usr/bin/php" -m 2>/dev/null | grep -qi '^mysqli$'; then
            log "✅ PHP 8.4 (cli + fastcgi + mysqli verified)"
        else
            warn "PHP BROKEN: php-cgi or mysqli missing - last 60 build-log lines:"
            tail -n 60 "$BUILDLOG" 2>/dev/null | sed 's/^/[php-build-log] /'
        fi
    else log "✓ PHP already installed"; fi

    log "--- DVWA: lighttpd 1.4.74 (compiling) ---"
    if [ ! -x "$LFS/usr/sbin/lighttpd" ]; then
        if download "lighttpd-1.4.74.tar.gz" \
            "https://download.lighttpd.net/lighttpd/releases-1.4.x/lighttpd-1.4.74.tar.gz"; then
            [ -d "$SRC/lighttpd-1.4.74" ] || run tar -xf "$SRC/lighttpd-1.4.74.tar.gz" -C "$SRC"
            cd "$SRC/lighttpd-1.4.74"
            ./configure --host="$LFS_TGT" --prefix=/usr --without-zlib --without-pcre2 --without-bzip2 >> "$BUILDLOG" 2>&1 \
                && run make -j4 && run make DESTDIR="$LFS" install \
                || warn "lighttpd build/install failed"
        fi
        [ -x "$LFS/usr/sbin/lighttpd" ] && log "✅ lighttpd" || warn "lighttpd missing"
    else log "✓ lighttpd already installed"; fi

    log "--- DVWA: the application + web config ---"
    if download "dvwa-master.tar.gz" \
        "https://github.com/digininja/DVWA/archive/refs/heads/master.tar.gz"; then
        if [ ! -d "$LFS/opt/dvwa" ]; then
            [ -d "$SRC/DVWA-master" ] || run tar -xf "$SRC/dvwa-master.tar.gz" -C "$SRC"
            rm -rf "$LFS/opt/dvwa"; cp -r "$SRC/DVWA-master" "$LFS/opt/dvwa" 2>>"$BUILDLOG" \
                && { rm -rf "$LFS/opt/dvwa/.git"; log "✅ DVWA app at /opt/dvwa"; } \
                || warn "dvwa copy failed"
        fi
    fi
    if [ -d "$LFS/opt/dvwa" ]; then
        mkdir -p "$LFS/opt/dvwa/config" "$LFS/etc/lighttpd"
        # DVWA config with local mysql creds (vulnbox boot creates the db)
        [ -f "$LFS/opt/dvwa/config/config.inc.php" ] || cp "$LFS/opt/dvwa/config/config.inc.php.dist" \
            "$LFS/opt/dvwa/config/config.inc.php" 2>>"$BUILDLOG" || true
        sed -i "s/^\$_DVWA\[ 'db_server' \].*/\$_DVWA[ 'db_server' ] = '127.0.0.1';/; s/^\$_DVWA\[ 'db_port'\s*\].*/\$_DVWA[ 'db_port' ] = '3307';/; s/^\$_DVWA\[ 'db_database' \].*/\$_DVWA[ 'db_database' ] = 'dvwa';/; s/^\$_DVWA\[ 'db_user' \].*/\$_DVWA[ 'db_user' ] = 'dvwa';/; s/^\$_DVWA\[ 'db_password' \].*/\$_DVWA[ 'db_password' ] = 'vulpass';/" \
            "$LFS/opt/dvwa/config/config.inc.php" 2>>"$BUILDLOG" || warn "dvwa config sed"
        # v3.4 lessons: lighttpd 1.4.x has NO mod_access (it is mod_accesslog),
        # and mod_fastcgi SPAWNS bin-path at startup — a missing php-cgi kills
        # the entire server. Emit the fastcgi block ONLY when php-cgi exists,
        # put mod_indexfile BEFORE mod_fastcgi (silences the order warning).
        if [ -x "$LFS/usr/bin/php-cgi" ]; then
        # No server.username/groupname on purpose: lighttpd refuses to
        # start when told to set uid 0, and this root runs as root.
        cat > "$LFS/etc/lighttpd/lighttpd.conf" << 'LT_EOF'
server.port          = 80
server.bind          = "0.0.0.0"
server.document-root = "/opt/dvwa"
server.errorlog      = "/root/.lighttpd-error.log"
server.modules = ( "mod_indexfile", "mod_fastcgi", "mod_accesslog" )
index-file.names = ( "index.php", "index.html" )
mimetype.assign = ( ".css" => "text/css", ".js" => "text/javascript",
                    ".png" => "image/png", ".jpg" => "image/jpeg", ".ico" => "image/x-icon" )
fastcgi.server = ( ".php" => (( "bin-path" => "/usr/bin/php-cgi",
                                "socket" => "/tmp/php.socket",
                                "max-procs" => 2,
                                "bin-environment" => ( "PHP_FCGI_CHILDREN" => "4" ) )) )
LT_EOF
        log "✅ lighttpd config (docroot /opt/dvwa, php fastcgi)"
        else
        # No server.username/groupname on purpose: lighttpd refuses to
        # start when told to set uid 0, and this root runs as root.
        cat > "$LFS/etc/lighttpd/lighttpd.conf" << 'LT_EOF'
server.port          = 80
server.bind          = "0.0.0.0"
server.document-root = "/opt/dvwa"
server.errorlog      = "/root/.lighttpd-error.log"
server.modules = ( "mod_indexfile", "mod_accesslog" )
index-file.names = ( "index.php", "index.html" )
mimetype.assign = ( ".css" => "text/css", ".js" => "text/javascript",
                    ".png" => "image/png", ".jpg" => "image/jpeg", ".ico" => "image/x-icon" )
LT_EOF
        log "⚠ lighttpd config (static-only docroot — php-cgi missing)"
        fi
    fi
fi

# ============================================================ 3. WebGoat (Java)
if [ "$has_wg" = true ]; then
    log "--- WebGoat: JDK 17 (prebuilt distribution) ---"
    if [ -x "$LFS/usr/local/jdk/bin/java" ]; then
        log "✓ JDK already installed"
    else
        if download "jdk17-linux-x64.tar.gz" \
            "https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jdk/hotspot/normal/eclipse"; then
            mkdir -p "$LFS/usr/local"
            if tar -xzf "$SRC/jdk17-linux-x64.tar.gz" -C "$LFS/usr/local" 2>>"$BUILDLOG"; then
                JDKDIR=$(find "$LFS/usr/local" -maxdepth 1 -type d -name 'jdk-17*' | head -1)
                # v3.1 lesson: find() returns the ABSOLUTE /mnt/lfs/... path, and
                # symlinks built from it dangle in any other environment (the
                # path only exists on the builder). Link RELATIVE to the dir.
                JDKBASE=$(basename "$JDKDIR")
                [ -n "$JDKDIR" ] && (cd "$LFS/usr/local" && ln -sfn "$JDKBASE" jdk) \
                    && ln -sfn /usr/local/jdk/bin/java "$LFS/usr/local/bin/java" \
                    && ln -sfn /usr/local/jdk/bin/javac "$LFS/usr/local/bin/javac" \
                    && log "✅ JDK 17 at /usr/local/jdk"
            else warn "jdk extract failed"; fi
        fi
    fi
    mkdir -p "$LFS/opt/webgoat"
    if download "webgoat-8.2.2.jar" \
        "https://github.com/WebGoat/WebGoat/releases/download/v8.2.2/webgoat-server-8.2.2.jar"; then
        cp "$SRC/webgoat-8.2.2.jar" "$LFS/opt/webgoat/" && log "✅ WebGoat 8.2.2 jar at /opt/webgoat"
    fi
    if download "webwolf-8.2.2.jar" \
        "https://github.com/WebGoat/WebGoat/releases/download/v8.2.2/webwolf-8.2.2.jar"; then
        cp "$SRC/webwolf-8.2.2.jar" "$LFS/opt/webgoat/" && log "✅ WebWolf 8.2.2 jar"
    fi
fi

# ---- C.UTF-8 locale data (the launcher exports LC_ALL=C.UTF-8 for the
# JVM — v3.4 lesson: without a UTF-8 locale the JVM warns and WebWolf
# misbehaves). The minimal root ships no /usr/lib/locale at all, so every
# setlocale call warned ("cannot change locale (C.UTF-8)"). Generate it at
# build time with the TREE's own localedef via the tree loader (host
# localedef output can mismatch the guest glibc), reading the C/UTF-8
# sources that ship with every glibc (stable across versions; the tree
# carries none of its own). Non-fatal: builders without i18n data keep
# the old warning instead of failing the layer.
if [ ! -d "$LFS/usr/lib/locale/C.UTF-8" ]; then
    mkdir -p "$LFS/usr/lib/locale"
    if [ -x "$LFS/usr/bin/localedef" ] && [ -f /usr/share/i18n/locales/C ]; then
        if "$LFS/lib64/ld-linux-x86-64.so.2" --library-path "$LFS/lib:$LFS/usr/lib" \
            "$LFS/usr/bin/localedef" --no-archive \
            --inputfile=C --charmap=UTF-8 "$LFS/usr/lib/locale/C.UTF-8" \
            >>"$BUILDLOG" 2>&1; then
            log "✅ C.UTF-8 locale data"
        else
            warn "localedef C.UTF-8 failed — launcher will warn about locale"
        fi
    else
        warn "no localedef input available — launcher will warn about locale"
    fi
fi

# ==================================================== 4. /usr/bin launchers
mkdir -p "$LFS/usr/bin"
# A public one-command demo tunnel (cloudflared static binary) — lets the user
# open the targets from the Windows browser (or any other machine) even when
# WSL localhost forwarding is unavailable (broken relay / restricted firewall).
if download "cloudflared-linux-amd64" \
    "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64"; then
    mkdir -p "$LFS/usr/local/bin"
    cp "$SRC/cloudflared-linux-amd64" "$LFS/usr/local/bin/cloudflared" \
        && chmod +x "$LFS/usr/local/bin/cloudflared" && log "✅ cloudflared (tunnel helper)"
fi

cat > "$LFS/usr/bin/vulnbox-tunnel" << 'VTEOF'
#!/bin/bash
# Exposes a running practice target through a throwaway public HTTPS URL.
# Usage:  vulnbox-tunnel [port]        (default 8080 = WebGoat; 3000 = Juice Shop, 80 = DVWA)
exec /usr/local/bin/cloudflared tunnel --no-autoupdate --url "http://127.0.0.1:${1:-8080}"
VTEOF
chmod +x "$LFS/usr/bin/vulnbox-tunnel"

cat > "$LFS/usr/bin/vulnbox-start" << 'VBEOF'
#!/bin/bash
# Starts every installed practice target, then reports what is ACTUALLY up.
#
# v3.6 lesson: this script printed a green target line for anything it merely
# *tried* to launch, so DVWA looked healthy while lighttpd was dead, and its
# warnings ("MariaDB did not come up", the init notice) were scattered between
# the target lines where they were easy to miss. Now each target is started,
# probed, and reported as up or down — and every problem is listed once, in a
# single Warnings block at the end.
R='\033[0m'; G='\033[1;32m'; Y='\033[1;33m'; DIM='\033[2m'
STARTED=0
WARNS=()
HINTS=()
EPORT=(); ELABEL=(); EURL=()

warn() { WARNS+=("$1"); HINTS+=("${2:-}"); }
want() { EPORT+=("$1"); ELABEL+=("$2"); EURL+=("$3"); }

# port_open <port> — true when something accepts a TCP connection on loopback.
# /dev/tcp needs no binaries; curl covers the case where bash lacks it.
port_open() {
    ( exec 3<>"/dev/tcp/127.0.0.1/$1" ) 2>/dev/null && return 0
    command -v curl >/dev/null 2>&1 || return 1
    curl -s -o /dev/null --max-time 3 "http://127.0.0.1:$1/" 2>/dev/null
}

# v3.4 live-fire lessons: lighttpd insists on /var/tmp (upload-dirs) which the
# minimal root lacks — an absent dir kills the web server outright. And without
# a UTF-8 locale the JVM warns (ANSI_X3.4-1968) and WebWolf misbehaves.
mkdir -p /var/tmp
export LANG=C.UTF-8 LC_ALL=C.UTF-8

echo -e "${DIM}starting practice targets…${R}"

# ── Juice Shop ───────────────────────────────────────────────────────────────
if [ -d /opt/juice-shop ]; then
    if [ -x /usr/local/bin/node ]; then
        # Start node DIRECTLY (never via npm): npm resets signal handling in
        # its child, so a nohup'd npm does NOT protect node from the hangup
        # WSL delivers when the starter session ends — node died within ~2
        # min every time. setsid detaches each daemon into its own session
        # so session teardown cannot touch it.
        ( cd /opt/juice-shop || exit 1
          if [ -f app.js ]; then setsid /usr/local/bin/node app.js </dev/null > /root/.juice-shop.log 2>&1 &
          elif [ -f app/index.js ]; then setsid /usr/local/bin/node app/index.js </dev/null > /root/.juice-shop.log 2>&1 &
          elif [ -f build/app.js ]; then setsid /usr/local/bin/node build/app </dev/null > /root/.juice-shop.log 2>&1 &
          else setsid /usr/local/bin/npm start --silent </dev/null > /root/.juice-shop.log 2>&1 &
          fi )
        want 3000 "Juice Shop" "http://localhost:3000"
        STARTED=1
    else
        warn "Juice Shop is installed but node is missing, so it cannot start." \
             "see /opt/juice-shop and /root/.juice-shop.log"
    fi
fi

# ── MariaDB + DVWA ───────────────────────────────────────────────────────────
if [ -x /opt/mysql/bin/mysqld ] && [ -d /opt/dvwa ]; then
    mkdir -p /opt/mysql-data
    # A datadir without the sentinel is either empty or half-built. v3.6 left
    # exactly that behind: init failed, but /opt/mysql-data/mysql existed, so
    # the old guard skipped re-init forever and DVWA stayed dead.
    if [ ! -f /opt/mysql-data/.lfs-initialized ]; then
        echo -e "${DIM}  first boot: creating the MariaDB data directory (~1 min)…${R}"
        rm -rf /opt/mysql-data/*
        # MariaDB init ≠ MySQL init. v3.6 lesson: the 11.4 bintar ships
        # mariadb-install-db at /opt/mysql/scripts/, not /opt/mysql/bin/, so a
        # bin-only check fell through to MySQL's --initialize-insecure, which
        # MariaDB rejects as an unknown option. Look in both places and never
        # fall back to MySQL syntax.
        MARIADB_INSTALL=""
        for cand in /opt/mysql/bin/mariadb-install-db \
                    /opt/mysql/scripts/mariadb-install-db \
                    /opt/mysql/scripts/mysql_install_db; do
            [ -x "$cand" ] && { MARIADB_INSTALL="$cand"; break; }
        done
        if [ -n "$MARIADB_INSTALL" ]; then
            # v3.4 lesson: this root runs as root — MariaDB refuses mysqld
            # unless an explicit --user is given.
            "$MARIADB_INSTALL" --user=root \
                --datadir=/opt/mysql-data --basedir=/opt/mysql \
                --auth-root-authentication-method=normal --skip-test-db \
                >> /root/.mysqld-init.log 2>&1
            if [ -d /opt/mysql-data/mysql ]; then
                touch /opt/mysql-data/.lfs-initialized
            else
                warn "MariaDB could not create its data directory, so DVWA has no database." \
                     "see /root/.mysqld-init.log"
            fi
        else
            warn "No mariadb-install-db found, so DVWA's database cannot be created." \
                 "expected /opt/mysql/scripts/mariadb-install-db"
        fi
    fi
    # v3.4 WSL lesson: Windows' own MySQL frequently OWNS 127.0.0.1:3306 via
    # the WSL2 localhost relay — even from inside the distro. 3307 has no clash.
    # Idempotent: a second mysqld on the same datadir lingers instead of
    # exiting, so never launch when the port already answers.
    port_open 3307 || TERM=dumb setsid /opt/mysql/bin/mysqld --user=root --datadir=/opt/mysql-data --basedir=/opt/mysql \
        --port=3307 --bind-address=127.0.0.1 \
        </dev/null > /root/.mysqld.log 2>&1 &
    want 3307 "MariaDB" "127.0.0.1:3307 (db dvwa)"
    # DVWA logs in as user dvwa (see config.inc.php): make sure it exists.
    # Idempotent: safe on every boot, first or fiftieth.
    # dvwa-fix 2026-12-13: this ran immediately after launching mysqld,
    # before it accepted connections — first boot always warned "could not
    # ensure the dvwa database user". Wait for the port first. Also create
    # dvwa@127.0.0.1 (DVWA connects via TCP, host matching may not map it
    # to localhost) and the dvwa database itself. Root: try socket, then TCP.
    if [ -x /opt/mysql/bin/mariadb ]; then
        _w=0; while [ $_w -lt 30 ]; do port_open 3307 && break; sleep 2; _w=$((_w+1)); done
        DVWA_SQL="CREATE DATABASE IF NOT EXISTS dvwa; CREATE USER IF NOT EXISTS 'dvwa'@'localhost' IDENTIFIED BY 'vulpass'; CREATE USER IF NOT EXISTS 'dvwa'@'127.0.0.1' IDENTIFIED BY 'vulpass'; GRANT ALL PRIVILEGES ON dvwa.* TO 'dvwa'@'localhost'; GRANT ALL PRIVILEGES ON dvwa.* TO 'dvwa'@'127.0.0.1'; FLUSH PRIVILEGES;"
        if ! /opt/mysql/bin/mariadb -u root -e "$DVWA_SQL" >/dev/null 2>&1; then
            /opt/mysql/bin/mariadb -h 127.0.0.1 -P 3307 -u root -e "$DVWA_SQL" \
                >/dev/null 2>&1 || warn "could not ensure the dvwa database user" \
                "see /root/.mysqld.log; try: /opt/mysql/bin/mariadb -u root"
        fi
    fi

    # DVWA is a PHP application: without php-cgi there is nothing to serve, and
    # starting lighttpd anyway would only expose the raw .php sources.
    if [ ! -x /usr/sbin/lighttpd ]; then
        warn "DVWA is installed but lighttpd is missing, so its web interface cannot start."
    elif [ ! -x /usr/bin/php-cgi ]; then
        warn "DVWA is installed but PHP is missing, so its pages cannot be rendered." \
             "the shipped image has no php-cgi; rebuild with ENABLE_VULNBOX=true"
    else
        setsid /usr/sbin/lighttpd -f /etc/lighttpd/lighttpd.conf </dev/null > /root/.lighttpd.log 2>&1 &
        want 80 "DVWA" "http://localhost/"
    fi
    STARTED=1
fi

# ── WebGoat + WebWolf ────────────────────────────────────────────────────────
if [ -f /opt/webgoat/webgoat-8.2.2.jar ]; then
    if [ -x /usr/local/jdk/bin/java ]; then
        (
            cd /opt/webgoat
            setsid /usr/local/jdk/bin/java -Dfile.encoding=UTF-8 -Djava.net.preferIPv4Stack=true -jar webgoat-8.2.2.jar --server.port=8080 </dev/null > /root/.webgoat.log 2>&1 &
        )
        want 8080 "WebGoat" "http://localhost:8080/WebGoat"
        # WebWolf needs WebGoat's database: starting both at once makes
        # WebWolf exit with "required database is not running". Wait for
        # WebGoat to answer first (up to 60 s), then start WebWolf.
        _w=0; while [ $_w -lt 30 ]; do port_open 8080 && break; sleep 2; _w=$((_w+1)); done
        if [ -f /opt/webgoat/webwolf-8.2.2.jar ]; then
            (
                cd /opt/webgoat
                setsid /usr/local/jdk/bin/java -Dfile.encoding=UTF-8 -Djava.net.preferIPv4Stack=true -jar webwolf-8.2.2.jar --server.port=9090 </dev/null > /root/.webwolf.log 2>&1 &
            )
            want 9090 "WebWolf" "http://localhost:9090/WebWolf"
        fi
        STARTED=1
    else
        warn "WebGoat is installed but Java is missing, so it cannot start." \
             "expected /usr/local/jdk/bin/java"
    fi
fi

if [ "$STARTED" = "0" ]; then
    echo "No practice targets installed on this system."
    echo "Rebuild with ENABLE_VULNBOX=true and VULNBOX_PACKAGES=juice-shop,dvwa,webgoat"
    exit 0
fi

# Wait for the slow ones (Java ~20-30 s, MariaDB ~5 s) before judging them.
if [ ${#EPORT[@]} -gt 0 ]; then
    echo -e "${DIM}  waiting up to 60s for services to answer…${R}"
    i=0
    while [ $i -lt 30 ]; do
        pending=0
        for p in "${EPORT[@]}"; do port_open "$p" || pending=$((pending+1)); done
        [ "$pending" -eq 0 ] && break
        sleep 2; i=$((i+1))
    done
fi

printf '\n  %-11s %-32s %s\n' 'TARGET' 'ADDRESS' 'STATUS'
for i in "${!EPORT[@]}"; do
    if port_open "${EPORT[$i]}"; then
        status="${G}up${R}"
    else
        status="${Y}no response${R}"
    fi
    printf '  %-11s %-32s %b\n' "${ELABEL[$i]}" "${EURL[$i]}" "$status"
done

if [ ${#WARNS[@]} -gt 0 ]; then
    printf '\n  %bWarnings (%d)%b\n' "$Y" "${#WARNS[@]}" "$R"
    for i in "${!WARNS[@]}"; do
        printf '  %d. %s\n' "$((i+1))" "${WARNS[$i]}"
        [ -n "${HINTS[$i]}" ] && printf '     %b%s%b\n' "$DIM" "${HINTS[$i]}" "$R"
    done
    printf '\n'
else
    printf '\n  %ball targets answered%b\n\n' "$G" "$R"
fi

printf '  %bDVWA login: admin / password — click "Create / Reset Database" on first visit.%b\n' "$DIM" "$R"
printf '  %bExpose one through a public URL:  vulnbox-tunnel 3000|80|8080%b\n\n' "$DIM" "$R"
VBEOF
chmod +x "$LFS/usr/bin/vulnbox-start"

cat > "$LFS/usr/bin/vulnbox-stop" << 'VBS_EOF'
#!/bin/bash
# Stops practice targets.  Run as:  vulnbox-stop
# Juice always runs as this exact node binary (started directly, never via
# npm — see the launcher). A pidfile would go stale because setsid forks.
pkill -f "/usr/local/bin/node " 2>/dev/null && echo "stopped Juice Shop"
pkill -f "lighttpd"          2>/dev/null && echo "stopped lighttpd (DVWA)"
pkill -f "mysqld"            2>/dev/null && echo "stopped MySQL"
pkill -f "webgoat-8.2.2.jar" 2>/dev/null && echo "stopped WebGoat"
pkill -f "webwolf-8.2.2.jar" 2>/dev/null && echo "stopped WebWolf"
exit 0
VBS_EOF
chmod +x "$LFS/usr/bin/vulnbox-stop"

# advertise on the welcome banner
if [ -f "$LFS/etc/lfs-welcome.sh" ] && ! grep -q "vulnbox-start" "$LFS/etc/lfs-welcome.sh"; then
    printf 'echo -e "  \\033[2mPractice targets? Type \\033[31mvulnbox-start\\033[0m\\033[2m to launch them, or \\033[33mvulnbox-stop\\033[0m\\033[2m to stop.\\033[0m"\n' \
        >> "$LFS/etc/lfs-welcome.sh"
fi

log "=== PRACTICE TARGETS LAYER DONE ($PKG_LIST) ==="
exit 0
