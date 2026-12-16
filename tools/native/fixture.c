/* Synthetic SDK response data. This does not emulate calibration or file I/O. */
#include "cuvis.h"
#include <stdlib.h>
#include <string.h>
#include <math.h>
static int scenario = 1;
static int calibration_open = 0;
static int factory_context_open = 0;
static int overwrite_setting = -1;
static int export_phase = 0;
static uint8_t data8[24];
static uint16_t data16[24];
static uint32_t data32[24];
static float datafloat[24];
static uint32_t wavelengths[4] = {450, 550, 650, 750};

CUVIS_STATUS cuvis_init(const CUVIS_CHAR *path, CUVIS_INT level, const CUVIS_CHAR *log) {
    return status_ok;
}
CUVIS_STATUS cuvis_shutdown(void) { return status_ok; }
const CUVIS_CHAR *cuvis_get_last_error_msg(void) { return "synthetic failure"; }
CUVIS_STATUS cuvis_version(CUVIS_CHAR *out) { strcpy(out, "synthetic-sdk"); return status_ok; }
CUVIS_STATUS cuvis_session_file_load(const CUVIS_CHAR *path, CUVIS_SESSION_FILE *out) {
    scenario = atoi(path); *out = 1; return status_ok;
}
CUVIS_STATUS cuvis_session_file_get_mesu(CUVIS_SESSION_FILE session, CUVIS_INT index,
                                        CUVIS_SESSION_ITEM_TYPE type, CUVIS_MESU *out) {
    if (index == 99) return status_no_measurement;
    *out = 2; return status_ok;
}
CUVIS_STATUS cuvis_session_file_get_size(CUVIS_SESSION_FILE session,
                                        CUVIS_SESSION_ITEM_TYPE type, CUVIS_INT *out) {
    *out = 1; return status_ok;
}
CUVIS_STATUS cuvis_session_file_free(CUVIS_SESSION_FILE *handle) { *handle = 0; return status_ok; }
CUVIS_STATUS cuvis_measurement_free(CUVIS_MESU *handle) { *handle = 0; return status_ok; }
CUVIS_STATUS cuvis_measurement_clear_cube(CUVIS_MESU handle) { return status_ok; }
CUVIS_STATUS cuvis_exporter_free(CUVIS_EXPORTER *handle) {
    if (export_phase != 2 && export_phase != 0) abort();
    export_phase = 0; *handle = 0; return status_ok;
}
CUVIS_STATUS cuvis_exporter_flush(CUVIS_EXPORTER handle) {
    if (export_phase != 1) abort();
    export_phase = 2;
    return scenario == 22 ? status_error : status_ok;
}
CUVIS_STATUS cuvis_exporter_create_cube(CUVIS_EXPORTER *out,
    CUVIS_EXPORT_GENERAL_SETTINGS general, CUVIS_EXPORT_CUBE_SETTINGS args) {
    if (args.hard_limit < 1 || args.allow_drop || !args.full_export ||
        strcmp(general.pansharpening_settings.channel_selection, "all") ||
        general.pansharpening_settings.spectra_multiplier != 1.0f) abort();
    overwrite_setting = args.allow_overwrite; *out = 3; return status_ok;
}
CUVIS_STATUS cuvis_exporter_apply(CUVIS_EXPORTER exporter, CUVIS_MESU measurement) {
    if (scenario != 22 && overwrite_setting != scenario - 20) abort();
    export_phase = 1;
    return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_image(CUVIS_MESU measurement,
                                             const CUVIS_CHAR *key, CUVIS_IMBUFFER *out) {
    for (int i = 0; i < 24; i++) {
        data8[i] = i; data16[i] = 1000 + i; data32[i] = 3000000000U + i;
        datafloat[i] = i / 4.0f;
    }
    datafloat[0] = NAN;
    memset(out, 0, sizeof(*out));
    out->width = 3; out->height = 2; out->channels = 4;
    out->wavelength = wavelengths;
    switch (scenario) {
        case 1: out->format = imbuffer_format_uint8; out->raw = data8; out->bytes = 1; break;
        case 2: out->format = imbuffer_format_uint16; out->raw = (uint8_t*)data16; out->bytes = 2; break;
        case 3: out->format = imbuffer_format_uint32; out->raw = (uint8_t*)data32; out->bytes = 4; break;
        default: out->format = imbuffer_format_float; out->raw = (uint8_t*)datafloat; out->bytes = 4;
    }
    out->length = 24 * out->bytes;
    if (scenario == 33) {
        out->channels = 1; out->bytes = 1; out->length = 6;
        out->format = imbuffer_format_uint8; out->raw = data8;
        out->wavelength = NULL;
    }
    if (scenario == 5) out->raw = NULL;
    if (scenario == 6) out->length--;
    if (scenario == 7) out->bytes = 1;
    if (scenario == 8) out->width = UINT32_MAX;
    if (scenario == 9) out->height = 0;
    if (scenario == 10) out->channels = 0;
    if (scenario == 11) out->format = (CUVIS_IMBUFFER_FORMAT)99;
    if (scenario == 12) { out->width = 100000; out->height = 100000; }
    return status_ok;
}
CUVIS_MESU_METADATA *cuvis_mesu_metadata_allocate(void) {
    return calloc(1, sizeof(CUVIS_MESU_METADATA));
}
void cuvis_mesu_metadata_free(CUVIS_MESU_METADATA *metadata) { free(metadata); }
CUVIS_STATUS cuvis_measurement_get_metadata(CUVIS_MESU measurement, CUVIS_MESU_METADATA *out) {
    switch (scenario) {
        case 31: out->measurement_flags = 0x80000000u; break;
        case 32: out->measurement_flags = UINT32_MAX; break;
        default: out->measurement_flags = 80u;
    }
    return status_ok;
}

CUVIS_STATUS cuvis_session_file_get_fps(CUVIS_SESSION_FILE session, double *out) {
    if (scenario == 13) return status_not_available;
    if (scenario == 14) return status_error;
    *out = 12.5; return status_ok;
}
CUVIS_STATUS cuvis_session_file_get_hash(CUVIS_SESSION_FILE session, CUVIS_CHAR *out) {
    if (scenario == 13) return status_not_available;
    strcpy(out, "hash"); return status_ok;
}
CUVIS_STATUS cuvis_session_file_get_reference_mesu(CUVIS_SESSION_FILE session, CUVIS_INT index,
                                                  CUVIS_REFERENCE_TYPE type, CUVIS_MESU *out) {
    if (index != 0) abort();
    if (type != Reference_White) return status_no_measurement;
    *out = 2; return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_count(CUVIS_MESU m, CUVIS_INT *out) {
    *out = 5; return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_info(CUVIS_MESU m, CUVIS_CHAR *key,
                                            CUVIS_DATA_TYPE *type, CUVIS_INT i) {
    const char *names[] = {"","cube","GPS","note","sensor"};
    if (i < 0 || i > 4) abort();
    strcpy(key,names[i]); *type = (CUVIS_DATA_TYPE)i; return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_string_length(CUVIS_MESU m, const CUVIS_CHAR *key, CUVIS_SIZE *n) {
    *n = 4; return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_string(CUVIS_MESU m, const CUVIS_CHAR *key, CUVIS_SIZE n, CUVIS_CHAR *out) {
    if (n < 5) abort();
    strcpy(out, "text"); return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_sensor_info(CUVIS_MESU m, const CUVIS_CHAR *key, CUVIS_SENSOR_INFO *out) {
    memset(out,0,sizeof(*out)); out->raw_frame_id = UINT64_MAX; return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_data_gps(CUVIS_MESU m, const CUVIS_CHAR *key, CUVIS_GPS *out) {
    memset(out,0,sizeof(*out)); out->latitude=50; return status_ok;
}

CUVIS_STATUS cuvis_measurement_load(const CUVIS_CHAR *path, CUVIS_MESU *out) {
    if (strcmp(path, "example.cu3")) return status_error;
    *out = 2;
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_create_from_session_file(CUVIS_SESSION_FILE session,
    CUVIS_INT load, CUVIS_PROC_CONT *out) {
    *out = load ? 4 : 5;
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_free(CUVIS_PROC_CONT *handle) {
    if (*handle == 7) factory_context_open = 0;
    *handle = 0; return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_get_reference(CUVIS_PROC_CONT ctx, CUVIS_MESU *out,
    CUVIS_REFERENCE_TYPE type) {
    if (ctx != 4 || type != Reference_Dark) return status_not_available;
    *out = 2;
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_is_capable(CUVIS_PROC_CONT ctx, CUVIS_MESU measurement,
    CUVIS_PROC_ARGS args, CUVIS_INT *out) {
    if (ctx == 7) {
        if (args.allow_recalib || args.processing_mode != Cube_Reflectance) abort();
        *out = scenario != 36;
        return status_ok;
    }
    if (args.processing_mode == Preview) return status_error;
    *out = args.processing_mode == Cube_Raw ||
        (args.processing_mode == Cube_Reflectance && ctx == 4 && !args.allow_recalib);
    return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_calib_id(CUVIS_MESU m, CUVIS_CHAR *out) {
    strcpy(out, "calibration-A");
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_get_calib_id(CUVIS_PROC_CONT ctx, CUVIS_CHAR *out) {
    if (ctx == 5) return status_not_available;
    if (scenario == 38) { strcpy(out, "different"); return status_ok; }
    strcpy(out, "calibration-A");
    return status_ok;
}
CUVIS_STATUS cuvis_measurement_get_capabilities(CUVIS_MESU m, CUVIS_INT *out) {
    *out = CUVIS_MODE_CAPABILITY_PROCESSING_REQUIRE_WHITEDARK_REFLECTANCE;
    return status_ok;
}

CUVIS_STATUS cuvis_calib_create_from_path(const CUVIS_CHAR *dir, CUVIS_CALIB *out) {
    if (calibration_open || factory_context_open) abort();
    calibration_open = 1;
    *out = 6;
    return status_ok;
}
CUVIS_STATUS cuvis_calib_get_id(CUVIS_CALIB calibration, CUVIS_CHAR *out) {
    strcpy(out, scenario == 34 ? "different" : "calibration-A");
    return status_ok;
}
CUVIS_STATUS cuvis_calib_free(CUVIS_CALIB *calibration) {
    if (factory_context_open || !calibration_open) abort();
    calibration_open = 0;
    *calibration = 0;
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_create_from_calib(CUVIS_CALIB calibration, CUVIS_PROC_CONT *out) {
    if (!calibration_open || factory_context_open) abort();
    factory_context_open = 1;
    *out = 7;
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_has_reference(CUVIS_PROC_CONT ctx, CUVIS_REFERENCE_TYPE type,
                                            CUVIS_INT *present) {
    *present = scenario == 35 && type == Reference_White;
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_set_args(CUVIS_PROC_CONT ctx, CUVIS_PROC_ARGS args) {
    if (ctx != 7 || args.processing_mode != Cube_Reflectance || args.allow_recalib) abort();
    return status_ok;
}
CUVIS_STATUS cuvis_proc_cont_apply(CUVIS_PROC_CONT ctx, CUVIS_MESU m) {
    return scenario == 37 ? status_error : status_ok;
}
