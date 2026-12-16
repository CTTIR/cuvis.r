#include "rcuvis.h"
#include <inttypes.h>

#ifndef CUVIS_STUB
/* R doubles cannot exactly represent every uint64_t identifier. */
static SEXP frame_id(uint64_t value) {
    char text[32];
    snprintf(text, sizeof(text), "%" PRIu64, value);
    return Rf_mkString(text);
}
#endif

void mesu_finalizer(SEXP xp) {
#ifndef CUVIS_STUB
    void *ptr = R_ExternalPtrAddr(xp);
    if (ptr && rcuvis_sdk_alive) {
        CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)ptr;
        cuvis_measurement_clear_cube(handle);
        cuvis_measurement_free(&handle);
    }
    R_ClearExternalPtr(xp);
#else
    R_ClearExternalPtr(xp);
#endif
}

SEXP rcuvis_mesu_get_metadata(SEXP mesu_xp) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");

    CUVIS_MESU_METADATA *md = cuvis_mesu_metadata_allocate();
    if (!md) {
        Rf_error("Failed to allocate measurement metadata");
    }

    int status = cuvis_measurement_get_metadata(handle, md);
    if (status != status_ok) {
        cuvis_mesu_metadata_free(md);
        rcuvis_check_status(status, "cuvis_measurement_get_metadata");
    }

    /* Build an R list with metadata fields */
    SEXP result = PROTECT(Rf_allocVector(VECSXP, 18));
    SEXP names = PROTECT(Rf_allocVector(STRSXP, 18));

    SET_STRING_ELT(names, 0, Rf_mkChar("name"));
    SET_VECTOR_ELT(result, 0, Rf_ScalarString(Rf_mkChar(md->name)));

    SET_STRING_ELT(names, 1, Rf_mkChar("path"));
    SET_VECTOR_ELT(result, 1, Rf_ScalarString(Rf_mkChar(md->path)));

    SET_STRING_ELT(names, 2, Rf_mkChar("comment"));
    SET_VECTOR_ELT(result, 2, Rf_ScalarString(Rf_mkChar(md->comment)));

    SET_STRING_ELT(names, 3, Rf_mkChar("integration_time"));
    SET_VECTOR_ELT(result, 3, Rf_ScalarReal(md->integration_time));

    SET_STRING_ELT(names, 4, Rf_mkChar("averages"));
    SET_VECTOR_ELT(result, 4, Rf_ScalarInteger(md->averages));

    SET_STRING_ELT(names, 5, Rf_mkChar("distance"));
    SET_VECTOR_ELT(result, 5, Rf_ScalarReal(md->distance));

    SET_STRING_ELT(names, 6, Rf_mkChar("serial_number"));
    SET_VECTOR_ELT(result, 6, Rf_ScalarString(Rf_mkChar(md->serial_number)));

    SET_STRING_ELT(names, 7, Rf_mkChar("product_name"));
    SET_VECTOR_ELT(result, 7, Rf_ScalarString(Rf_mkChar(md->product_name)));

    SET_STRING_ELT(names, 8, Rf_mkChar("assembly"));
    SET_VECTOR_ELT(result, 8, Rf_ScalarString(Rf_mkChar(md->assembly)));

    SET_STRING_ELT(names, 9, Rf_mkChar("processing_mode"));
    SET_VECTOR_ELT(result, 9, Rf_ScalarInteger((int)md->processing_mode));

    SET_STRING_ELT(names, 10, Rf_mkChar("capture_time"));
    SET_VECTOR_ELT(result, 10, Rf_ScalarReal((double)md->capture_time));

    SET_STRING_ELT(names, 11, Rf_mkChar("measurement_flags"));
    /* CUVIS_FLAGS is uint32_t. The top bit must not become R's NA_INTEGER. */
    SET_VECTOR_ELT(result, 11, md->measurement_flags <= INT_MAX
        ? Rf_ScalarInteger((int)md->measurement_flags)
        : Rf_ScalarReal((double)md->measurement_flags));

    SET_STRING_ELT(names, 12, Rf_mkChar("factory_calibration"));
    SET_VECTOR_ELT(result, 12, Rf_ScalarReal(md->factory_calibration));
    SET_STRING_ELT(names, 13, Rf_mkChar("session_info_name"));
    SET_VECTOR_ELT(result, 13, Rf_mkString(md->session_info_name));
    SET_STRING_ELT(names, 14, Rf_mkChar("session_info_session_no"));
    SET_VECTOR_ELT(result, 14, Rf_ScalarInteger(md->session_info_session_no));
    SET_STRING_ELT(names, 15, Rf_mkChar("session_info_sequence_no"));
    SET_VECTOR_ELT(result, 15, Rf_ScalarInteger(md->session_info_sequence_no));
    SET_STRING_ELT(names, 16, Rf_mkChar("processing_mode_at_capture"));
    SET_VECTOR_ELT(result, 16, Rf_ScalarInteger(md->processing_mode_at_capture));
    SET_STRING_ELT(names, 17, Rf_mkChar("measurement_frame_id"));
    SET_VECTOR_ELT(result, 17, frame_id(md->measurement_frame_id));

    Rf_setAttrib(result, R_NamesSymbol, names);
    cuvis_mesu_metadata_free(md);

    UNPROTECT(2);
    return result;
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_mesu_get_data_count(SEXP mesu_xp) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");
    CUVIS_INT count = 0;
    int status = cuvis_measurement_get_data_count(handle, &count);
    rcuvis_check_status(status, "cuvis_measurement_get_data_count");
    return Rf_ScalarInteger(count);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

#ifndef CUVIS_STUB
static int axis_length(SEXP selection, int limit, const char *axis) {
    if (selection == R_NilValue) return limit;
    if (TYPEOF(selection) != INTSXP || XLENGTH(selection) < 1 ||
        XLENGTH(selection) > INT_MAX)
        Rf_error("%s must be nonempty integer indices", axis);
    for (int i = 0; i < LENGTH(selection); ++i) {
        int value = INTEGER(selection)[i];
        if (value < 1 || value > limit) Rf_error("%s outside [1, %d]", axis, limit);
    }
    return LENGTH(selection);
}
#endif

SEXP rcuvis_mesu_get_cube(SEXP mesu_xp) {
    SEXP key = PROTECT(Rf_mkString("cube"));
    SEXP only = PROTECT(Rf_ScalarLogical(0));
    SEXP ans = rcuvis_mesu_image(mesu_xp, key, R_NilValue, R_NilValue, R_NilValue, only);
    UNPROTECT(2);
    return ans;
}

static SEXP read_image(SEXP mesu_xp, SEXP key, SEXP rows, SEXP cols, SEXP bands,
                       SEXP wavelengths_only, int column_major) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");
    int only = rcuvis_logical(wavelengths_only, "wavelengths_only");
    const char *name = rcuvis_string(key, "key");
    CUVIS_IMBUFFER buf = {0};
    int status = cuvis_measurement_get_data_image(handle, name, &buf);
    if (status == status_not_available)
        Rf_error("Image '%s' unavailable. Inspect cuvis_channels() or process the measurement first.", name);
    rcuvis_check_status(status, "cuvis_measurement_get_data_image");

    if (!buf.height || !buf.width || !buf.channels ||
        buf.height > INT_MAX || buf.width > INT_MAX) {
        Rf_error("Invalid cube dimensions");
    }
    if (column_major && (buf.channels != 1 ||
        (strcmp(name, "cube_info_layer") && strcmp(name, "pan_info_layer"))))
        Rf_error("Column-major alignment requires a single quality plane");
    size_t element_size;
    switch (buf.format) {
        case imbuffer_format_float: element_size = sizeof(float); break;
        case imbuffer_format_uint16: element_size = sizeof(uint16_t); break;
        case imbuffer_format_uint32: element_size = sizeof(uint32_t); break;
        case imbuffer_format_uint8: element_size = sizeof(uint8_t); break;
        default: Rf_error("Unsupported image buffer format: %d", buf.format);
    }
    /* Check the SDK's byte count before allocating or reading. The plane
       product fits uint64_t after validating each dimension against INT_MAX;
       divide the bounded byte count before multiplying by channel count. */
    uint64_t pixels = (uint64_t)buf.height * buf.width;
    if (!buf.raw || buf.bytes != element_size ||
        pixels > (uint64_t)buf.length / element_size / buf.channels) {
        Rf_error("Cube buffer is missing or shorter than its declared dimensions/format");
    }
    int nr = axis_length(rows, (int)buf.height, "rows");
    int nc = axis_length(cols, (int)buf.width, "cols");
    int nb = axis_length(bands, (int)buf.channels, "bands");
    if (nr > R_XLEN_T_MAX / nc / nb) Rf_error("Selected image is too large");
    const int *ri = rows == R_NilValue ? NULL : INTEGER(rows);
    const int *ci = cols == R_NilValue ? NULL : INTEGER(cols);
    const int *bi = bands == R_NilValue ? NULL : INTEGER(bands);
    SEXP wl = PROTECT(buf.wavelength ? Rf_allocVector(REALSXP, nb) : R_NilValue);
    if (buf.wavelength) {
        for (int b = 0; b < nb; b++)
            REAL(wl)[b] = buf.wavelength[bi ? bi[b] - 1 : b];
    }
    if (only) {
        UNPROTECT(1);
        return wl;
    }
    SEXP arr = PROTECT(Rf_alloc3DArray(REALSXP, nr, nc, nb));
    double *dest = REAL(arr);
    const R_xlen_t plane = (R_xlen_t)nr * nc;

    /* Visit interleaved spectra in small row blocks. Each band writes a
       contiguous run in R. A selection never allocates the full R cube. */
    for (int start = 0; start < nr;) {
        R_CheckUserInterrupt();
        int end = nr - start > 32 ? start + 32 : nr;
        for (int c = 0; c < nc; ++c) {
            int x = ci ? ci[c] - 1 : c;
            for (int r = start; r < end; ++r) {
                int y = ri ? ri[r] - 1 : r;
                size_t spatial = (size_t)y * buf.width + x;
                /* An opt-in quality layout maps the requested output position
                   back to a source cell on the complete, uncropped grid. */
                if (column_major)
                    spatial = (spatial % buf.height) * buf.width + spatial / buf.height;
                size_t src = spatial * buf.channels;
                R_xlen_t pos = (R_xlen_t)c * nr + r;
                for (int b = 0; b < nb; ++b) {
                    size_t k = src + (bi ? bi[b] - 1 : b);
                    double value;
                    switch (buf.format) {
                        case imbuffer_format_float: value = ((const float *)buf.raw)[k]; break;
                        case imbuffer_format_uint32: value = ((const uint32_t *)buf.raw)[k]; break;
                        case imbuffer_format_uint16: value = ((const uint16_t *)buf.raw)[k]; break;
                        default: value = ((const uint8_t *)buf.raw)[k];
                    }
                    dest[pos + plane * b] = value;
                }
            }
        }
        start = end;
    }
    if (wl != R_NilValue) Rf_setAttrib(arr, Rf_install("wavelengths"), wl);
    UNPROTECT(2);
    return arr;
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_mesu_image(SEXP mesu_xp, SEXP key, SEXP rows, SEXP cols, SEXP bands,
                       SEXP wavelengths_only) {
    return read_image(mesu_xp, key, rows, cols, bands, wavelengths_only, 0);
}

SEXP rcuvis_aligned_quality(SEXP mesu_xp, SEXP key, SEXP rows, SEXP cols) {
    SEXP only = PROTECT(Rf_ScalarLogical(0));
    SEXP result = read_image(mesu_xp, key, rows, cols, R_NilValue, only, 1);
    UNPROTECT(1);
    return result;
}

SEXP rcuvis_mesu_deep_copy(SEXP mesu_xp) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");
    CUVIS_MESU copy_handle = 0;
    int status = cuvis_measurement_deep_copy(handle, &copy_handle);
    rcuvis_check_status(status, "cuvis_measurement_deep_copy");
    return rcuvis_make_handle((void *)(intptr_t)copy_handle, cuvis_mesu_tag,
                              mesu_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_mesu_channels(SEXP mesu) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu, cuvis_mesu_tag, "measurement");
    CUVIS_INT n = 0;
    rcuvis_check_status(cuvis_measurement_get_data_count(handle, &n),
                        "cuvis_measurement_get_data_count");
    if (n < 0) Rf_error("Invalid channel count");
    SEXP result = PROTECT(Rf_allocVector(INTSXP, n));
    SEXP names = PROTECT(Rf_allocVector(STRSXP, n));
    for (int i = 0; i < n; ++i) {
        char key[CUVIS_MAXBUF] = {0};
        CUVIS_DATA_TYPE type = data_type_unsupported;
        rcuvis_check_status(cuvis_measurement_get_data_info(handle, key, &type, i),
                            "cuvis_measurement_get_data_info");
        if (!memchr(key, 0, sizeof(key))) Rf_error("Unterminated channel key");
        SET_STRING_ELT(names, i, Rf_mkCharCE(key, CE_UTF8));
        INTEGER(result)[i] = type;
    }
    Rf_setAttrib(result, R_NamesSymbol, names);
    UNPROTECT(2);
    return result;
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

SEXP rcuvis_mesu_aux(SEXP mesu, SEXP key, SEXP type) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu, cuvis_mesu_tag, "measurement");
    const char *name = rcuvis_string(key, "key");
    int kind = rcuvis_integer(type, "type");
    if (kind == data_type_string) {
        CUVIS_SIZE n = 0;
        rcuvis_check_status(cuvis_measurement_get_data_string_length(handle, name, &n),
                            "cuvis_measurement_get_data_string_length");
        if (n >= INT_MAX) Rf_error("Channel text exceeds R string limit");
        char *text = R_alloc((size_t)n + 1, 1);
        text[n] = 0;
        rcuvis_check_status(cuvis_measurement_get_data_string(handle, name, n + 1, text),
                            "cuvis_measurement_get_data_string");
        return Rf_ScalarString(Rf_mkCharCE(text, CE_UTF8));
    }
    if (kind == data_type_sensor_info) {
        CUVIS_SENSOR_INFO info = {0};
        rcuvis_check_status(cuvis_measurement_get_data_sensor_info(handle, name, &info),
                            "cuvis_measurement_get_data_sensor_info");
        const char *fields[] = {"averages", "temperature", "gain", "readout_time",
            "width", "height", "raw_frame_id", "pixel_format", "integration_time", ""};
        SEXP result = PROTECT(Rf_mkNamed(VECSXP, fields));
        SET_VECTOR_ELT(result, 0, Rf_ScalarReal(info.averages));
        SET_VECTOR_ELT(result, 1, Rf_ScalarReal(info.temperature));
        SET_VECTOR_ELT(result, 2, Rf_ScalarReal(info.gain));
        SET_VECTOR_ELT(result, 3, Rf_ScalarReal((double)info.readout_time));
        SET_VECTOR_ELT(result, 4, Rf_ScalarReal(info.width));
        SET_VECTOR_ELT(result, 5, Rf_ScalarReal(info.height));
        SET_VECTOR_ELT(result, 6, frame_id(info.raw_frame_id));
        SET_VECTOR_ELT(result, 7, Rf_mkString(info.pixel_format));
        SET_VECTOR_ELT(result, 8, Rf_ScalarReal(info.integration_time));
        UNPROTECT(1);
        return result;
    }
    if (kind == data_type_gps) {
        CUVIS_GPS gps = {0};
        rcuvis_check_status(cuvis_measurement_get_data_gps(handle, name, &gps),
                            "cuvis_measurement_get_data_gps");
        const char *fields[] = {"longitude", "latitude", "altitude", "time", ""};
        SEXP result = PROTECT(Rf_mkNamed(VECSXP, fields));
        SET_VECTOR_ELT(result, 0, Rf_ScalarReal(gps.longitude));
        SET_VECTOR_ELT(result, 1, Rf_ScalarReal(gps.latitude));
        SET_VECTOR_ELT(result, 2, Rf_ScalarReal(gps.altitude));
        SET_VECTOR_ELT(result, 3, Rf_ScalarReal((double)gps.time));
        UNPROTECT(1);
        return result;
    }
    Rf_error("Unsupported auxiliary data type");
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

/* Read the image descriptor without copying the SDK image plane into R. */
SEXP rcuvis_mesu_image_shape(SEXP mesu, SEXP key) {
#ifndef CUVIS_STUB
    CUVIS_MESU handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu, cuvis_mesu_tag, "measurement");
    CUVIS_IMBUFFER buf = {0};
    int status = cuvis_measurement_get_data_image(handle, rcuvis_string(key, "key"), &buf);
    if (status == status_not_available) return R_NilValue;
    rcuvis_check_status(status, "cuvis_measurement_get_data_image");
    if (!buf.height || !buf.width || !buf.channels ||
        buf.height > INT_MAX || buf.width > INT_MAX)
        Rf_error("Invalid image dimensions");
    SEXP shape = PROTECT(Rf_allocVector(INTSXP, 4));
    INTEGER(shape)[0] = (int)buf.height;
    INTEGER(shape)[1] = (int)buf.width;
    INTEGER(shape)[2] = (int)buf.channels;
    INTEGER(shape)[3] = (int)buf.format;
    UNPROTECT(1);
    return shape;
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}
