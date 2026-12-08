PKG_CODE="SSTxft"
VERSION="2.3.8"
URL="https://www.x.org/releases/individual/lib/libXft-${VERSION}.tar.xz"
SHA256="5e8c3c4bc2d4c0a40aef6b4b38ed2fb74301640da29f6528154b5009b1c6dd49"

build_libxft() {
    banner "Building: libXft ${VERSION}"
    local staging_destination="${STAGING}/libxft"
    local source_directory="${WORK}/libXft-${VERSION}"
    rm -rf "$staging_destination" "${source_directory}"

    ensure_deps libxft

    download "${URL}" "${SOURCES}/libXft-${VERSION}.tar.xz"
    verify_sha256 "${SOURCES}/libXft-${VERSION}.tar.xz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/libXft-${VERSION}.tar.xz"

    export PKG_CONFIG_LIBDIR="${SYSROOT}${PREFIX}/lib/pkgconfig:${SYSROOT}/usr/lib/pkgconfig"
    export PKG_CONFIG_SYSROOT_DIR="${SYSROOT}"

    local x11_include="${SYSROOT}/usr/openwin/include"
    local x11_lib="${SYSROOT}/usr/openwin/lib"

    local build_dir="${WORK}/libxft-build"
    rm -rf "${build_dir}" && mkdir -p "${build_dir}"
    cd "${build_dir}"

    cat > config.cache <<'CACHE'
ac_cv_file__usr_share_man_man3_printf_3=no
ac_cv_file__usr_share_man_man5_attributes_5=no
ac_cv_file__usr_share_man_man7_attributes_7=no
ac_cv_file__usr_share_man_man3_isalpha_3=no
ac_cv_file__usr_share_man_man3_strcpy_3=no
ac_cv_file__usr_share_man_manl_attributes_l=no
CACHE

    log "  Configuring libxft..."
    "${source_directory}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --cache-file=config.cache \
        --enable-shared \
        --disable-static \
        --enable-malloc0returnsnull=yes \
        --x-includes="${x11_include}" \
        --x-libraries="${x11_lib}" \
        CC="${CC}" \
        AR="${AR}" \
        RANLIB="${RANLIB}" \
        CPPFLAGS="${COMMON_CPPFLAGS} -I${x11_include}" \
        CFLAGS="${COMMON_CFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS} -L${x11_lib}" \
        LIBS="${COMMON_LIBS}" \
        > "${LOGS}/libxft-configure.log" 2>&1 \
    || { log "  libxft configure FAILED:"; tail -40 "${LOGS}/libxft-configure.log"; return 1; }

    log "  Building libxft..."
    logged_make "${LOGS}/libxft-make.log" -j"${NPROC}" || { log "  libxft make FAILED"; return 1; }

    log "  Installing libxft..."
    logged_make "${LOGS}/libxft-install.log" install DESTDIR="${staging_destination}" || return 1

    # Strip the build-host openwin path from RPATH (libtool's -L
    # propagation; same issue as libxrender).
    for so in "${staging_destination}${PREFIX}/lib"/libXft.so*; do
        [ -L "${so}" ] && continue
        [ -f "${so}" ] || continue
        patchelf --set-rpath '/opt/sst/lib' "${so}" 2>/dev/null && \
            log "  patchelf set rpath=/opt/sst/lib on $(basename "${so}")"
    done

    cp -a "${staging_destination}${PREFIX}/lib"/libXft*.{a,so}* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -a "${staging_destination}${PREFIX}/lib/pkgconfig"/xft.pc "${SYSROOT}${PREFIX}/lib/pkgconfig/" 2>/dev/null || true
    cp -a "${staging_destination}${PREFIX}/include"/X11 "${SYSROOT}/usr/openwin/include/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${staging_destination}" "${PACKAGES_DIR}/libxft"
}
