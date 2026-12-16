#include "rcuvis.h"

/* Only referenced by SDK builds; omitted from stub builds to avoid an
   unused-function warning. */
#ifndef CUVIS_STUB
static void proc_finalizer(SEXP xp) {
    void *ptr = R_ExternalPtrAddr(xp);
    if (ptr && rcuvis_sdk_alive) {
        CUVIS_PROC_CONT handle = (CUVIS_PROC_CONT)(intptr_t)ptr;
        cuvis_proc_cont_free(&handle);
    }
    R_ClearExternalPtr(xp);
}
#endif

SEXP rcuvis_proc_create_from_session(SEXP session_xp, SEXP load_refs) {
#ifndef CUVIS_STUB
    CUVIS_SESSION_FILE session_handle = (CUVIS_SESSION_FILE)(intptr_t)rcuvis_get_handle(
        session_xp, cuvis_session_tag, "session");
    int lrefs = rcuvis_logical(load_refs, "load_references");
    CUVIS_PROC_CONT ctx_handle = 0;
    int status = cuvis_proc_cont_create_from_session_file(
        session_handle, lrefs ? 1 : 0, &ctx_handle);
    rcuvis_check_status(status, "cuvis_proc_cont_create_from_session_file");
    return rcuvis_make_handle((void *)(intptr_t)ctx_handle, cuvis_proc_tag,
                              proc_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_proc_create_from_mesu(SEXP mesu_xp, SEXP load_refs) {
#ifndef CUVIS_STUB
    CUVIS_MESU mesu_handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");
    int lrefs = rcuvis_logical(load_refs, "load_references");
    CUVIS_PROC_CONT ctx_handle = 0;
    int status = cuvis_proc_cont_create_from_mesu(
        mesu_handle, lrefs ? 1 : 0, &ctx_handle);
    rcuvis_check_status(status, "cuvis_proc_cont_create_from_mesu");
    return rcuvis_make_handle((void *)(intptr_t)ctx_handle, cuvis_proc_tag,
                              proc_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_proc_set_reference(SEXP ctx_xp, SEXP mesu_xp, SEXP type_int) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT ctx_handle = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx_xp, cuvis_proc_tag, "processing_context");
    CUVIS_MESU mesu_handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");
    CUVIS_REFERENCE_TYPE ref_type = (CUVIS_REFERENCE_TYPE)rcuvis_integer(type_int, "type");
    int status = cuvis_proc_cont_set_reference(ctx_handle, mesu_handle, ref_type);
    rcuvis_check_status(status, "cuvis_proc_cont_set_reference");
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
    return R_NilValue;
}

SEXP rcuvis_proc_clear_reference(SEXP ctx_xp, SEXP type_int) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT ctx_handle = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx_xp, cuvis_proc_tag, "processing_context");
    CUVIS_REFERENCE_TYPE ref_type = (CUVIS_REFERENCE_TYPE)rcuvis_integer(type_int, "type");
    int status = cuvis_proc_cont_clear_reference(ctx_handle, ref_type);
    rcuvis_check_status(status, "cuvis_proc_cont_clear_reference");
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
    return R_NilValue;
}

SEXP rcuvis_proc_has_reference(SEXP ctx_xp, SEXP type_int) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT ctx_handle = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx_xp, cuvis_proc_tag, "processing_context");
    CUVIS_REFERENCE_TYPE ref_type = (CUVIS_REFERENCE_TYPE)rcuvis_integer(type_int, "type");
    CUVIS_INT has_ref = 0;
    int status = cuvis_proc_cont_has_reference(ctx_handle, ref_type, &has_ref);
    rcuvis_check_status(status, "cuvis_proc_cont_has_reference");
    return Rf_ScalarLogical(has_ref != 0);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
    return R_NilValue;
#endif
}

SEXP rcuvis_proc_set_args(SEXP ctx_xp, SEXP mode_int, SEXP allow_recalib) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT ctx_handle = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx_xp, cuvis_proc_tag, "processing_context");
    struct cuvis_proc_args_t args;
    memset(&args, 0, sizeof(args));
    args.processing_mode = (CUVIS_PROCESSING_MODE)rcuvis_integer(mode_int, "mode");
    args.allow_recalib = rcuvis_logical(allow_recalib, "allow_recalib");
    int status = cuvis_proc_cont_set_args(ctx_handle, args);
    rcuvis_check_status(status, "cuvis_proc_cont_set_args");
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
    return R_NilValue;
}

SEXP rcuvis_proc_apply(SEXP ctx_xp, SEXP mesu_xp) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT ctx_handle = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx_xp, cuvis_proc_tag, "processing_context");
    CUVIS_MESU mesu_handle = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        mesu_xp, cuvis_mesu_tag, "measurement");
    int status = cuvis_proc_cont_apply(ctx_handle, mesu_handle);
    rcuvis_check_status(status, "cuvis_proc_cont_apply");
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
    return R_NilValue;
}

/* These probes only inspect handles. They never install a reference, set
   context options, apply processing or write a measurement. */
SEXP rcuvis_proc_capable(SEXP ctx, SEXP measurement, SEXP mode, SEXP recalib) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT pc = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx, cuvis_proc_tag, "processing_context");
    CUVIS_MESU m = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        measurement, cuvis_mesu_tag, "measurement");
    int requested = rcuvis_integer(mode, "mode");
    if (requested < Cube_Raw || (requested > Cube_SpectralRadiance && requested != Preview))
        Rf_error("Invalid processing mode");
    CUVIS_PROC_ARGS args;
    memset(&args, 0, sizeof(args));
    args.processing_mode = (CUVIS_PROCESSING_MODE)requested;
    args.allow_recalib = rcuvis_logical(recalib, "allow_recalib");
    CUVIS_INT capable = 0;
    int status = cuvis_proc_cont_is_capable(pc, m, args, &capable);
    rcuvis_check_status(status, "cuvis_proc_cont_is_capable");
    return Rf_ScalarLogical(capable != 0);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

SEXP rcuvis_proc_reference(SEXP ctx, SEXP type) {
#ifndef CUVIS_STUB
    CUVIS_PROC_CONT pc = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
        ctx, cuvis_proc_tag, "processing_context");
    int ref = rcuvis_integer(type, "type");
    if (ref < Reference_Dark || ref > Reference_Distance) Rf_error("Invalid reference type");
    CUVIS_MESU m = 0;
    int status = cuvis_proc_cont_get_reference(pc, &m, (CUVIS_REFERENCE_TYPE)ref);
    if (status == status_no_measurement || status == status_not_available) return R_NilValue;
    rcuvis_check_status(status, "cuvis_proc_cont_get_reference");
    extern void mesu_finalizer(SEXP xp);
    return rcuvis_make_handle((void *)(intptr_t)m, cuvis_mesu_tag, mesu_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

SEXP rcuvis_calibration_id(SEXP handle, SEXP context) {
#ifndef CUVIS_STUB
    CUVIS_CHAR id[CUVIS_MAXBUF] = {0};
    int status, is_ctx = rcuvis_logical(context, "context");
    if (is_ctx) {
        CUVIS_PROC_CONT pc = (CUVIS_PROC_CONT)(intptr_t)rcuvis_get_handle(
            handle, cuvis_proc_tag, "processing_context");
        status = cuvis_proc_cont_get_calib_id(pc, id);
    } else {
        CUVIS_MESU m = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
            handle, cuvis_mesu_tag, "measurement");
        status = cuvis_measurement_get_calib_id(m, id);
    }
    if (status == status_not_available) return Rf_ScalarString(NA_STRING);
    rcuvis_check_status(status, is_ctx ? "cuvis_proc_cont_get_calib_id" :
                                        "cuvis_measurement_get_calib_id");
    if (!memchr(id, 0, sizeof(id))) Rf_error("Unterminated calibration identifier");
    return *id ? Rf_mkString(id) : Rf_ScalarString(NA_STRING);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

SEXP rcuvis_capture_capabilities(SEXP measurement) {
#ifndef CUVIS_STUB
    CUVIS_MESU m = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        measurement, cuvis_mesu_tag, "measurement");
    CUVIS_INT bits = 0;
    int status = cuvis_measurement_get_capabilities(m, &bits);
    if (status == status_not_available) return Rf_ScalarInteger(NA_INTEGER);
    rcuvis_check_status(status, "cuvis_measurement_get_capabilities");
    return Rf_ScalarReal((double)(uint32_t)bits);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

SEXP rcuvis_snapshot_load(SEXP path) {
#ifndef CUVIS_STUB
    rcuvis_require_alive();
    const char *filename = rcuvis_string(path, "path");
    CUVIS_MESU m = 0;
    int status = cuvis_measurement_load(filename, &m);
    rcuvis_check_status(status, "cuvis_measurement_load");
    extern void mesu_finalizer(SEXP xp);
    return rcuvis_make_handle((void *)(intptr_t)m, cuvis_mesu_tag, mesu_finalizer);
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}

/* A factory and its context are scoped to this one private measurement.
   Never install role replacements or permit recalibration. */
SEXP rcuvis_factory_reflectance(SEXP measurement, SEXP directory) {
#ifndef CUVIS_STUB
    CUVIS_MESU m = (CUVIS_MESU)(intptr_t)rcuvis_get_handle(
        measurement, cuvis_mesu_tag, "measurement");
    const char *path = rcuvis_string(directory, "factory directory");
    CUVIS_CHAR src[CUVIS_MAXBUF] = {0}, factory[CUVIS_MAXBUF] = {0},
                context[CUVIS_MAXBUF] = {0};
    CUVIS_CALIB cal = 0;
    CUVIS_PROC_CONT ctx = 0;
    CUVIS_INT capable = 0;
    CUVIS_PROC_ARGS args;
    memset(&args, 0, sizeof(args));
    args.processing_mode = Cube_Reflectance;
    int mask[2] = {0, 0}, status = status_ok;
    const char *failed = NULL;
#define TRY_FACTORY(call) do { status = (call); if (status != status_ok) { \
    failed = #call; goto done; } } while (0)
    TRY_FACTORY(cuvis_measurement_get_calib_id(m, src));
    TRY_FACTORY(cuvis_calib_create_from_path(path, &cal));
    TRY_FACTORY(cuvis_calib_get_id(cal, factory));
    if (!src[0] || !memchr(src, 0, sizeof(src)) || strncmp(src, factory, sizeof(src))) {
        failed = "Missing or mismatched factory calibration ID";
        goto done;
    }
    TRY_FACTORY(cuvis_proc_cont_create_from_calib(cal, &ctx));
    TRY_FACTORY(cuvis_proc_cont_get_calib_id(ctx, context));
    if (strncmp(src, context, sizeof(src))) {
        failed = "Mismatched processing context calibration ID";
        goto done;
    }
    for (int pass = 0; pass <= 1; pass++) {
        for (int k = Reference_Dark; k <= Reference_Distance; k++) {
            CUVIS_INT present = 0;
            TRY_FACTORY(cuvis_proc_cont_has_reference(ctx, (CUVIS_REFERENCE_TYPE)k, &present));
            if (present) mask[pass] |= 1 << k;
        }
        if (pass) break;
        if (mask[0]) {
            failed = "Factory has explicit references outside the pinned snapshot";
            goto done;
        }
        TRY_FACTORY(cuvis_proc_cont_is_capable(ctx, m, args, &capable));
        if (!capable) {
            failed = "SDK cannot process reflectance with this factory";
            goto done;
        }
        TRY_FACTORY(cuvis_proc_cont_set_args(ctx, args));
        TRY_FACTORY(cuvis_proc_cont_apply(ctx, m));
    }
done:
#undef TRY_FACTORY
    if (ctx) {
        int rc = cuvis_proc_cont_free(&ctx);
        if (!failed && rc != status_ok) failed = "Failed to release processing context";
    }
    if (cal) {
        int rc = cuvis_calib_free(&cal);
        if (!failed && rc != status_ok) failed = "Failed to release factory calibration";
    }
    if (failed) Rf_error("Factory processing failed: %s (status %d)", failed, status);
    SEXP result = PROTECT(Rf_allocVector(INTSXP, 2));
    INTEGER(result)[0] = mask[0];
    INTEGER(result)[1] = mask[1];
    UNPROTECT(1);
    return result;
#else
    Rf_error("cuvis.r was installed without the CUVIS SDK.");
#endif
}
