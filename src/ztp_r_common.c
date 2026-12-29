/* ztp_r_common.c -- raising conditions, checking arguments, reading
   integers wider than a double, and zutempo_info()'s native part. */

#include "ztp_r.h"
#include "ztp_probe.h"

#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>

void ztp_r_raise(const ztp_ctx *ctx)
{
    /* stop_zutempo(message, kind, index, position = ) in the package
       namespace. The index and the position travel as doubles so that long
       vectors and strings are covered; R turns 0 into NULL. */
    SEXP name = PROTECT(Rf_mkString("zutempo"));
    SEXP ns = PROTECT(R_FindNamespace(name));
    /* The message quotes inputs read with Rf_translateCharUTF8(), and
       ztp_fail() keeps it valid UTF-8, so it is marked as such. */
    SEXP message = PROTECT(Rf_ScalarString(Rf_mkCharCE(ctx->msg, CE_UTF8)));
    SEXP kind = PROTECT(Rf_mkString(ztp_status_kind(ctx->status)));
    SEXP index = PROTECT(Rf_ScalarReal((double)ctx->index));
    SEXP position = PROTECT(Rf_ScalarReal((double)ctx->position));
    SEXP call = PROTECT(Rf_lang5(Rf_install("stop_zutempo"), message, kind,
                                 index, position));
    SET_TAG(CDR(CDR(CDR(CDR(call)))), Rf_install("position"));
    Rf_eval(call, ns);
    /* Not reached: stop_zutempo() signals an error. Unprotect for form. */
    UNPROTECT(7);
    Rf_error("zutempo: stop_zutempo() returned");
}

void ztp_r_type_error(R_xlen_t index, const char *fmt, ...)
{
    char buf[ZTP_MSG_CAP];
    va_list ap;
    ztp_ctx ctx;

    va_start(ap, fmt);
    vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    ztp_ctx_init(&ctx);
    ztp_fail(&ctx, ZTP_ERR_TYPE, (size_t)index, "%s", buf);
    ztp_r_raise(&ctx);
}

R_xlen_t ztp_r_arg(SEXP x, SEXPTYPE type, R_xlen_t n, const char *name)
{
    R_xlen_t len;

    if (TYPEOF(x) != type)
        ztp_r_type_error(0, "internal: `%s` must be of type %s, not %s", name,
                         Rf_type2char(type), Rf_type2char(TYPEOF(x)));
    len = XLENGTH(x);
    if (n >= 0 && len != n)
        ztp_r_type_error(0, "internal: `%s` must have length %.0f, not %.0f", name, (double)n,
                         (double)len);
    return len;
}

void ztp_r_arg_or_null(SEXP x, SEXPTYPE type, R_xlen_t n, const char *name)
{
    if (x != R_NilValue) ztp_r_arg(x, type, n, name);
}

void ztp_r_scalar(SEXP x, const char *name)
{
    SEXPTYPE t = TYPEOF(x);
    if ((t != LGLSXP && t != INTSXP && t != REALSXP) || XLENGTH(x) != 1)
        ztp_r_type_error(0, "internal: `%s` must be a single number", name);
}

int ztp_r_option_int(SEXP x, const char *name)
{
    ztp_r_scalar(x, name);
    return Rf_asInteger(x);
}

double ztp_r_option_real(SEXP x, const char *name)
{
    ztp_r_scalar(x, name);
    return Rf_asReal(x);
}

int ztp_r_option_code(SEXP x, const char *name, int lo, int hi)
{
    int v = ztp_r_option_int(x, name);
    if (v == NA_INTEGER || v < lo || v > hi)
        ztp_r_type_error(0, "internal: `%s` must be a code from %d to %d", name, lo, hi);
    return v;
}

int64_t ztp_r_option_increment(SEXP x, const char *name)
{
    double v = ztp_r_option_real(x, name);
    if (!(v >= 1 && v <= 1e9) || v != trunc(v))
        ztp_r_type_error(0, "internal: `%s` must be a whole number from 1 to 1e9", name);
    return (int64_t)v;
}

R_xlen_t ztp_r_duration_arg(SEXP list, R_xlen_t n, const char *name)
{
    if (TYPEOF(list) != VECSXP || XLENGTH(list) != ZTP_DURATION_FIELDS)
        ztp_r_type_error(0, "`%s` is not a valid duration(): it must be a list of %d fields",
                         name, ZTP_DURATION_FIELDS);
    if (n < 0) n = Rf_xlength(VECTOR_ELT(list, 0));
    for (int f = 0; f < ZTP_DURATION_FIELDS; f++) {
        SEXP field = VECTOR_ELT(list, f);
        if (TYPEOF(field) != REALSXP || XLENGTH(field) != n)
            ztp_r_type_error(0,
                             "`%s` is not a valid duration(): its fields must be doubles of "
                             "one length",
                             name);
    }
    return n;
}

R_xlen_t ztp_r_zoned_arg(SEXP x, SEXP codes, SEXP zones, R_xlen_t n)
{
    R_xlen_t len;

    if (TYPEOF(x) != CPLXSXP || (n >= 0 && XLENGTH(x) != n))
        ztp_r_type_error(0, "internal: a zoned value must be a complex vector%s",
                         n >= 0 ? " of the common length" : "");
    len = XLENGTH(x);
    ztp_r_zone_codes_arg(codes, zones, len);
    return len;
}

void ztp_r_zone_codes_arg(SEXP codes, SEXP zones, R_xlen_t len)
{
    R_xlen_t nz;
    const int *pc;

    if (TYPEOF(zones) != STRSXP)
        ztp_r_type_error(0, "the value is not a valid %s: its zone table is not a character vector",
                         "zoned_date_time()");
    nz = XLENGTH(zones);
    for (R_xlen_t k = 0; k < nz; k++)
        if (STRING_ELT(zones, k) == NA_STRING)
            ztp_r_type_error(0, "the value is not a valid %s: its zone table holds NA",
                             "zoned_date_time()");
    if (TYPEOF(codes) != INTSXP || XLENGTH(codes) != len)
        ztp_r_type_error(0,
                         "the value is not a valid %s: its zone codes must be an integer "
                         "vector of its length",
                         "zoned_date_time()");
    pc = INTEGER(codes);
    for (R_xlen_t i = 0; i < len; i++)
        if (pc[i] != NA_INTEGER && (pc[i] < 1 || pc[i] > nz))
            ztp_r_type_error(i + 1, "the value is not a valid %s: its zone code is out of range",
                             "zoned_date_time()");
}

bool ztp_r_integer_get(ztp_ctx *ctx, SEXP x, R_xlen_t i, zuf_i128 *out)
{
    const char *s;
    size_t len;
    zuf_result r;

    if (TYPEOF(x) == REALSXP) {
        /* Copied as bytes: read as a double, an integer with the bits of a
           signalling NaN could change on its way. */
        int64_t v;
        memcpy(&v, REAL(x) + i, sizeof v);
        if (v == INT64_MIN) return false;
        *out = zuf_i128_from_i64(v);
        return true;
    }
    if (STRING_ELT(x, i) == NA_STRING) return false;
    s = Rf_translateCharUTF8(STRING_ELT(x, i));
    len = strlen(s);
    r = zuf_parse_i128(s, s + len, out);
    if (r.status != ZUF_OK || r.ptr != s + len) {
        ztp_fail(ctx, ZTP_ERR_RANGE, (size_t)i + 1, "\"%.*s\" is %s",
                 (int)ztp_utf8_prefix(s, len, 40), s,
                 r.status == ZUF_ERR_RANGE && r.ptr == s + len ? "out of range"
                                                               : "not a decimal integer");
        ztp_r_raise(ctx);
    }
    return true;
}

/* Integers for an argument that the engine takes as doubles: x as for
   ztp_r_integer_get(), name the argument's. An integer that no double equals
   is a zutempo_range_error, never rounded. */
SEXP ztp_r_integer_to_double(SEXP x, SEXP name)
{
    const char *arg;
    R_xlen_t n;
    SEXP out;
    double *po;
    ztp_ctx ctx;

    if (!ztp_r_is_integer64(x)) ztp_r_arg(x, STRSXP, -1, "x");
    ztp_r_arg(name, STRSXP, 1, "name");
    arg = Rf_translateCharUTF8(STRING_ELT(name, 0));
    n = XLENGTH(x);
    out = PROTECT(Rf_allocVector(REALSXP, n));
    po = REAL(out);
    ztp_ctx_init(&ctx);
    for (R_xlen_t i = 0; i < n; i++) {
        zuf_i128 v, held;
        if (!ztp_r_integer_get(&ctx, x, i, &v)) {
            po[i] = NA_REAL;
            continue;
        }
        po[i] = ztp_i128_to_double(v);
        if (!ztp_i128_from_double(po[i], &held) || zuf_i128_cmp(v, held) != 0) {
            char digits[ZUF_I128_MAX_CHARS + 1];
            *zuf_write_i128(digits, v) = '\0';
            ztp_fail(&ctx, ZTP_ERR_RANGE, (size_t)i + 1,
                     "`%s` is %s, an integer beyond 2^53 that no double equals", arg, digits);
            ztp_r_raise(&ctx);
        }
    }
    UNPROTECT(1);
    return out;
}

SEXP ztp_r_info(void)
{
    const char *names[] = {"zufast", "int128", ""};
    SEXP out = PROTECT(Rf_mkNamed(VECSXP, names));
    SET_VECTOR_ELT(out, 0, Rf_mkString(ztp_probe_zufast_version()));
    SET_VECTOR_ELT(out, 1, Rf_ScalarLogical(ztp_probe_have_int128()));
    UNPROTECT(1);
    return out;
}
