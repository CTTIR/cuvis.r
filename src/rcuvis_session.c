#include "rcuvis.h"

/* Store handle as intptr_t in external pointer.
   CUVIS_HANDLE is int32_t, so we cast through intptr_t for pointer storage. */

/* Only referenced by SDK builds; omitted from stub builds to avoid an
   unused-function warning. */
#ifndef CUVIS_STUB
static void session_finalizer(SEXP xp) {
    void *ptr = R_ExternalPtrAddr(xp);
    if (ptr && rcuvis_sdk_alive) {
        CUVIS_SESSION_FILE handle = (CUVIS_SESSION_FILE)(intptr_t)ptr;
        cuvis_session_file_free(&handle);
    }
    R_ClearExternalPtr(xp);
}
#endif

SEXP rcuvis_session_load(SEXP path) {
#ifndef CUVIS_STUB
    rcuvis_require_alive();
    const char *filepath = rcuvis_string(path, "path");
    CUVIS_SESSION_FILE handle = 0;
    int status = cuvis_session_file_load(filepath, &handle);
    rcuvis_check_status(status, "cuvis_session_file_load");
    return rcuvis_make_handle((void *)(intptr_t)handle, cuvis_session_tag,
                              session_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_session_get_size(SEXP session_xp, SEXP item_type) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session_xp, cuvis_session_tag, "session");
    CUVIS_INT itype = rcuvis_integer(item_type, "item_type");
    CUVIS_INT size = 0;
    int status = cuvis_session_file_get_size(handle, itype, &size);
    rcuvis_check_status(status, "cuvis_session_file_get_size");
    return Rf_ScalarInteger(size);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_session_get_mesu(SEXP session_xp, SEXP index, SEXP item_type) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE session_handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session_xp, cuvis_session_tag, "session");
    CUVIS_INT idx = rcuvis_integer(index, "index");  /* Already 0-based from R side */
    CUVIS_INT itype = rcuvis_integer(item_type, "item_type");
    if (idx < 0) Rf_error("index must be nonnegative");
    CUVIS_MESU mesu_handle = 0;
    int status = cuvis_session_file_get_mesu(session_handle, idx, itype,
                                             &mesu_handle);
    if (status == status_no_measurement) {
        return R_NilValue;
    }
    rcuvis_check_status(status, "cuvis_session_file_get_mesu");

    extern void mesu_finalizer(SEXP xp);
    return rcuvis_make_handle((void *)(intptr_t)mesu_handle, cuvis_mesu_tag,
                              mesu_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_session_get_fps(SEXP session_xp) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session_xp, cuvis_session_tag, "session");
    double fps = 0.0;
    int status = cuvis_session_file_get_fps(handle, &fps);
    if (status == status_not_available) return Rf_ScalarReal(NA_REAL);
    rcuvis_check_status(status, "cuvis_session_file_get_fps");
    return Rf_ScalarReal(fps);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_session_get_hash(SEXP session_xp) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session_xp, cuvis_session_tag, "session");
    char hash[CUVIS_MAXBUF];
    memset(hash, 0, sizeof(hash));
    int status = cuvis_session_file_get_hash(handle, hash);
    if (status == status_not_available) return Rf_ScalarString(NA_STRING);
    rcuvis_check_status(status, "cuvis_session_file_get_hash");
    return Rf_ScalarString(Rf_mkChar(hash));
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_session_mode(SEXP session) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session, cuvis_session_tag, "session");
    CUVIS_OPERATION_MODE mode;
    int status = cuvis_session_file_get_operation_mode(handle, &mode);
    if (status == status_not_available) return Rf_ScalarInteger(NA_INTEGER);
    rcuvis_check_status(status, "cuvis_session_file_get_operation_mode");
    return Rf_ScalarInteger(mode);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

SEXP rcuvis_session_reference(SEXP session, SEXP type) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session, cuvis_session_tag, "session");
    CUVIS_MESU result = 0;
    int ref = rcuvis_integer(type, "type");
    if (ref < Reference_Dark || ref > Reference_Distance) Rf_error("Invalid reference type");
    int status = cuvis_session_file_get_reference_mesu(handle, 0, (CUVIS_REFERENCE_TYPE)ref, &result);
    if (status == status_no_measurement) return R_NilValue;
    rcuvis_check_status(status, "cuvis_session_file_get_reference_mesu");
    extern void mesu_finalizer(SEXP xp);
    return rcuvis_make_handle((void *)(intptr_t)result, cuvis_mesu_tag, mesu_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}
