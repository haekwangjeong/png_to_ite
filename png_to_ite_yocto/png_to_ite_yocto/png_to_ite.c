/*
 * png_to_ite.c  -  PNG to ITE / ITE_ITG converter (C implementation)
 *
 * Replaces the Python version; no Python or Pillow required.
 * External binaries (uclpack, itgconv) in Resource/ are still used as-is.
 *
 * Build (Linux):
 *   gcc -O2 -o png_to_ite png_to_ite.c -lpng -lz -lm
 *
 * Usage:
 *   ./png_to_ite <image.png> [options]
 *
 * Options:
 *   --target ite|ite_itg   Output format (default: ite_itg)
 *   --out <file>           Output path   (default: <input>.dat)
 *   --lossy <1-100>        Lossy quality for ite_itg  (default: 0 = lossless)
 *   --rgb565               Use RGB565 instead of RGBA8888 (ite_itg only)
 *   --dat-header           Prepend guicreator 16-byte outer header
 *
 * Output with --dat-header is byte-identical to the Python version.
 *
 * Header layout (little-endian, 16 bytes):
 *   [0:4]  magic    = 0x500a0105  (bytes: 05 01 0a 50)
 *   [4:8]  size     = payload size in bytes
 *   [8:12] hdr_sz   = 16
 *   [12:16] reserved = 0
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <limits.h>
#include <png.h>

/* =========================================================================
 * Path helpers
 * ========================================================================= */

static void get_exe_dir(char *buf, size_t bufsz)
{
    ssize_t len = readlink("/proc/self/exe", buf, (int)bufsz - 1);
    if (len > 0) {
        buf[len] = '\0';
        char *slash = strrchr(buf, '/');
        if (slash) *slash = '\0';
        else { buf[0] = '.'; buf[1] = '\0'; }
    } else {
        strncpy(buf, ".", bufsz - 1);
        buf[bufsz - 1] = '\0';
    }
}

/* Locate a binary: Resource/ next to exe, then exe dir, then rely on PATH */
static void resource_bin(const char *name, char *out, size_t outsz)
{
    char exedir[PATH_MAX];
    get_exe_dir(exedir, sizeof(exedir));

    snprintf(out, outsz, "%s/Resource/%s", exedir, name);
    if (access(out, X_OK) == 0) return;

    snprintf(out, outsz, "%s/%s", exedir, name);
    if (access(out, X_OK) == 0) return;

    strncpy(out, name, outsz - 1);
    out[outsz - 1] = '\0';
}

/* Prepend Resource/ dir to LD_LIBRARY_PATH (mirrors Python _run()) */
static void set_ld_library_path(void)
{
    char exedir[PATH_MAX];
    get_exe_dir(exedir, sizeof(exedir));

    char lib_dir[PATH_MAX];
    snprintf(lib_dir, sizeof(lib_dir), "%s/Resource", exedir);

    const char *old = getenv("LD_LIBRARY_PATH");
    char newval[PATH_MAX * 2];
    if (old && old[0])
        snprintf(newval, sizeof(newval), "%s:%s", lib_dir, old);
    else
        strncpy(newval, lib_dir, sizeof(newval) - 1);
    newval[sizeof(newval) - 1] = '\0';
    setenv("LD_LIBRARY_PATH", newval, 1);
}

/* =========================================================================
 * File helpers
 * ========================================================================= */

static void silent_remove(const char *path)
{
    if (path && path[0] && remove(path) != 0 && errno != ENOENT)
        perror(path);
}

static long file_size(const char *path)
{
    struct stat st;
    return (stat(path, &st) == 0) ? (long)st.st_size : -1L;
}

/* Replace extension: "/foo/bar.png" + ".dat" -> "/foo/bar.dat" */
static void replace_ext(const char *src, const char *new_ext,
                         char *out, size_t outsz)
{
    strncpy(out, src, outsz - 1);
    out[outsz - 1] = '\0';
    char *dot = strrchr(out, '.');
    if (dot) *dot = '\0';
    strncat(out, new_ext, outsz - strlen(out) - 1);
}

/* =========================================================================
 * run_cmd: fork/execvp equivalent of Python subprocess.run(list)
 *
 * argv must be NULL-terminated.
 * LD_LIBRARY_PATH must already be set before calling.
 * stdout/stderr are silenced (redirected to /dev/null).
 * ========================================================================= */
static int run_cmd(char *const argv[])
{
    pid_t pid = fork();
    if (pid < 0) { perror("fork"); return -1; }

    if (pid == 0) {
        /* Child: redirect stdout/stderr to /dev/null */
        int devnull = open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            dup2(devnull, STDOUT_FILENO);
            dup2(devnull, STDERR_FILENO);
            close(devnull);
        }
        execvp(argv[0], argv);
        _exit(127);
    }

    int status = 0;
    waitpid(pid, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

/* =========================================================================
 * PNG I/O  (libpng)
 * ========================================================================= */

typedef struct { uint32_t width, height; uint8_t *pixels; /* RGBA */ } Image;

static void free_image(Image *img)
{
    if (img && img->pixels) { free(img->pixels); img->pixels = NULL; }
}

/* Read any PNG -> RGBA8888 pixel buffer (same as Pillow img.convert("RGBA")) */
static int read_png_rgba(const char *path, Image *img)
{
    FILE *fp = fopen(path, "rb");
    if (!fp) { perror(path); return -1; }

    unsigned char sig[8];
    if (fread(sig, 1, 8, fp) != 8 || png_sig_cmp(sig, 0, 8)) {
        fprintf(stderr, "ERROR: not a PNG: %s\n", path);
        fclose(fp); return -1;
    }

    png_structp png  = png_create_read_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
    png_infop   info = png_create_info_struct(png);
    if (!png || !info) {
        fprintf(stderr, "ERROR: libpng init failed\n");
        fclose(fp); return -1;
    }

    if (setjmp(png_jmpbuf(png))) {
        fprintf(stderr, "ERROR: libpng read error: %s\n", path);
        png_destroy_read_struct(&png, &info, NULL);
        fclose(fp); return -1;
    }

    png_init_io(png, fp);
    png_set_sig_bytes(png, 8);
    png_read_info(png, info);

    uint32_t w = png_get_image_width(png, info);
    uint32_t h = png_get_image_height(png, info);
    png_byte ct = png_get_color_type(png, info);
    png_byte bd = png_get_bit_depth(png, info);

    /* Expand everything to 8-bit RGBA */
    if (bd == 16)                                    png_set_strip_16(png);
    if (ct == PNG_COLOR_TYPE_PALETTE)                png_set_palette_to_rgb(png);
    if (ct == PNG_COLOR_TYPE_GRAY && bd < 8)         png_set_expand_gray_1_2_4_to_8(png);
    if (png_get_valid(png, info, PNG_INFO_tRNS))     png_set_tRNS_to_alpha(png);
    if (ct == PNG_COLOR_TYPE_RGB   ||
        ct == PNG_COLOR_TYPE_GRAY  ||
        ct == PNG_COLOR_TYPE_PALETTE)                png_set_filler(png, 0xFF, PNG_FILLER_AFTER);
    if (ct == PNG_COLOR_TYPE_GRAY  ||
        ct == PNG_COLOR_TYPE_GRAY_ALPHA)             png_set_gray_to_rgb(png);

    png_read_update_info(png, info);

    uint8_t *pixels = malloc((size_t)w * h * 4);
    if (!pixels) { fprintf(stderr, "ERROR: out of memory\n"); return -1; }

    png_bytep *rows = malloc(h * sizeof(png_bytep));
    for (uint32_t y = 0; y < h; y++) rows[y] = pixels + (size_t)y * w * 4;
    png_read_image(png, rows);
    free(rows);

    png_destroy_read_struct(&png, &info, NULL);
    fclose(fp);

    img->width = w; img->height = h; img->pixels = pixels;
    return 0;
}

/* Check whether a PNG file is already RGBA (no conversion needed) */
static int png_is_rgba(const char *path)
{
    FILE *fp = fopen(path, "rb");
    if (!fp) return 0;
    unsigned char sig[8];
    if (fread(sig, 1, 8, fp) != 8 || png_sig_cmp(sig, 0, 8)) { fclose(fp); return 0; }

    png_structp png  = png_create_read_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
    png_infop   info = png_create_info_struct(png);
    int is_rgba = 0;
    if (png && info) {
        if (setjmp(png_jmpbuf(png)) == 0) {
            png_init_io(png, fp);
            png_set_sig_bytes(png, 8);
            png_read_info(png, info);
            is_rgba = (png_get_color_type(png, info) == PNG_COLOR_TYPE_RGBA);
        }
    }
    if (png) png_destroy_read_struct(&png, &info, NULL);
    fclose(fp);
    return is_rgba;
}

/* Write an RGBA pixel buffer back as a PNG file */
static int write_png_rgba(const char *path, const Image *img)
{
    FILE *fp = fopen(path, "wb");
    if (!fp) { perror(path); return -1; }

    png_structp pw = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
    png_infop   iw = png_create_info_struct(pw);
    if (!pw || !iw) { fclose(fp); return -1; }

    if (setjmp(png_jmpbuf(pw))) {
        png_destroy_write_struct(&pw, &iw); fclose(fp); return -1;
    }

    png_init_io(pw, fp);
    png_set_IHDR(pw, iw, img->width, img->height, 8,
                 PNG_COLOR_TYPE_RGBA, PNG_INTERLACE_NONE,
                 PNG_COMPRESSION_TYPE_DEFAULT, PNG_FILTER_TYPE_DEFAULT);
    png_write_info(pw, iw);
    for (uint32_t y = 0; y < img->height; y++)
        png_write_row(pw, img->pixels + (size_t)y * img->width * 4);
    png_write_end(pw, NULL);
    png_destroy_write_struct(&pw, &iw);
    fclose(fp);
    return 0;
}

/* =========================================================================
 * dat header  (Python: _prepend_dat_header)
 *
 * struct.pack('<4sIII', b'\x05\x01\x0aP', len(data), 16, 0)
 *   -> bytes: 05 01 0a 50 | <payload_size LE> | 10 00 00 00 | 00 00 00 00
 * ========================================================================= */
static int prepend_dat_header(const char *path)
{
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); return -1; }

    fseek(f, 0, SEEK_END);
    long psz = ftell(f);
    rewind(f);

    uint8_t *payload = malloc(psz);
    if (!payload || (long)fread(payload, 1, psz, f) != psz) {
        free(payload); fclose(f); return -1;
    }
    fclose(f);

    f = fopen(path, "wb");
    if (!f) { free(payload); perror(path); return -1; }

    /*
     * Python: struct.pack('<4sIII', b'\x05\x01\x0aP', len(data), 16, 0)
     * Write each field byte-by-byte in little-endian to avoid platform padding.
     *
     * magic bytes: b'\x05\x01\x0aP' => 05 01 0a 50
     */
    uint8_t hdr[16];
    hdr[0] = 0x05; hdr[1] = 0x01; hdr[2] = 0x0a; hdr[3] = 0x50;
    /* payload size LE */
    uint32_t u = (uint32_t)psz;
    hdr[4]  = (uint8_t)(u);        hdr[5]  = (uint8_t)(u >>  8);
    hdr[6]  = (uint8_t)(u >> 16);  hdr[7]  = (uint8_t)(u >> 24);
    /* header size = 16, LE */
    hdr[8]  = 0x10; hdr[9]  = 0x00; hdr[10] = 0x00; hdr[11] = 0x00;
    /* reserved = 0 */
    hdr[12] = 0x00; hdr[13] = 0x00; hdr[14] = 0x00; hdr[15] = 0x00;

    fwrite(hdr, 1, 16, f);
    fwrite(payload, 1, psz, f);
    fclose(f);
    free(payload);
    return 0;
}

/* =========================================================================
 * ITE: PNG -> BGRA raw temp -> uclpack --nrv2e -> dst
 *
 * Python equivalent:
 *   img = Image.open(src).convert("RGBA")
 *   raw = img.tobytes("raw", "BGRA")  <- write to tmp file
 *   subprocess.run([uclpack, "--nrv2e", tmp, dst])
 * ========================================================================= */
static int convert_ite(const char *src, const char *dst)
{
    Image img = {0};
    if (read_png_rgba(src, &img) != 0) return -1;

    uint32_t w = img.width, h = img.height;
    size_t   npix = (size_t)w * h;

    /* RGBA -> BGRA (swap R and B channels) */
    for (size_t i = 0; i < npix; i++) {
        uint8_t r = img.pixels[i*4];
        img.pixels[i*4]   = img.pixels[i*4+2];
        img.pixels[i*4+2] = r;
    }

    /* Write raw BGRA to a temp file */
    char tmp_path[] = "/tmp/png_to_ite_XXXXXX";
    int fd = mkstemp(tmp_path);
    if (fd < 0) { perror("mkstemp"); free_image(&img); return -1; }

    size_t total = npix * 4;
    ssize_t written = write(fd, img.pixels, total);
    close(fd);
    free_image(&img);

    if (written != (ssize_t)total) {
        perror("write tmp"); silent_remove(tmp_path); return -1;
    }

    silent_remove(dst);

    /* run: uclpack --nrv2e <tmp> <dst> */
    char uclpack[PATH_MAX];
    resource_bin("uclpack", uclpack, sizeof(uclpack));
    set_ld_library_path();

    char *argv[] = { uclpack, "--nrv2e", tmp_path, (char *)dst, NULL };
    run_cmd(argv);
    silent_remove(tmp_path);

    long sz = file_size(dst);
    if (sz < 0) {
        fprintf(stderr, "ERROR: uclpack failed to produce output.\n");
        return -1;
    }

    printf("[ITE]     %s  (%ld bytes, %ux%u, ratio=%.1f%%)\n",
           dst, sz, w, h, (double)sz / (w * h * 4.0) * 100.0);
    return 0;
}

/* =========================================================================
 * ITE_ITG: PNG -> itgconv (2-pass default vs speedy) -> optional dat header
 *
 * Python equivalent:
 *   cmd = [itgconv, work_src, "-r", depth_flag]
 *   cmd += extra_flags
 *   if lossy: cmd += ["-j", f"-q {lossy}"]
 *   subprocess.run(cmd)
 * ========================================================================= */

/* Run one itgconv pass.
 * extra_flag: NULL for default pass, "-s" for speedy pass.
 * lossy: 0 = lossless, else quality value. */
static void run_itgconv(const char *itgconv_bin, const char *work_src,
                         const char *depth_flag, const char *extra_flag,
                         int lossy)
{
    char lossy_q[32];
    char *argv[9];
    int n = 0;

    argv[n++] = (char *)itgconv_bin;
    argv[n++] = (char *)work_src;
    argv[n++] = "-r";
    argv[n++] = (char *)depth_flag;
    if (extra_flag) argv[n++] = (char *)extra_flag;
    if (lossy > 0) {
        /* Python: cmd += ["-j", f"-q {lossy}"]
         * Two separate args, same as subprocess list element */
        snprintf(lossy_q, sizeof(lossy_q), "-q %d", lossy);
        argv[n++] = "-j";
        argv[n++] = lossy_q;
    }
    argv[n] = NULL;

    run_cmd(argv);
}

static int convert_ite_itg(const char *src, const char *dst,
                             int lossy, int rgb565, int dat_header)
{
    /* Read dimensions (for ratio printout) */
    Image img = {0};
    if (read_png_rgba(src, &img) != 0) return -1;
    uint32_t w = img.width, h = img.height;
    free_image(&img);

    set_ld_library_path();

    char itgconv_bin[PATH_MAX];
    resource_bin("itgconv", itgconv_bin, sizeof(itgconv_bin));

    const char *depth_flag = rgb565 ? "-5" : "-8";

    /*
     * Python: if not rgb565 and img.mode != "RGBA"
     *           -> img.convert("RGBA").save(tmp_png)
     *              work_src = tmp_png
     */
    char tmp_png[PATH_MAX] = {0};
    char work_src[PATH_MAX];
    strncpy(work_src, src, sizeof(work_src) - 1);
    work_src[sizeof(work_src) - 1] = '\0';

    if (!rgb565 && !png_is_rgba(src)) {
        replace_ext(src, ".tmp.png", tmp_png, sizeof(tmp_png));
        Image rgba = {0};
        if (read_png_rgba(src, &rgba) != 0) return -1;
        if (write_png_rgba(tmp_png, &rgba) != 0) { free_image(&rgba); return -1; }
        free_image(&rgba);
        strncpy(work_src, tmp_png, sizeof(work_src) - 1);
    }

    /* itgconv writes its output as <work_src_basename>.itg */
    char itg_path[PATH_MAX];
    replace_ext(work_src, ".itg", itg_path, sizeof(itg_path));

    /* ---- First pass: default algorithm ---- */
    silent_remove(itg_path);
    run_itgconv(itgconv_bin, work_src, depth_flag, NULL, lossy);
    long size_default = file_size(itg_path);
    if (size_default < 0) size_default = 0;

    /* Stash default result aside */
    char tmp_default[PATH_MAX] = {0};
    if (size_default > 0) {
        snprintf(tmp_default, sizeof(tmp_default), "%s.default", itg_path);
        rename(itg_path, tmp_default);
    }

    /* ---- Second pass: speedy algorithm (-s) ---- */
    run_itgconv(itgconv_bin, work_src, depth_flag, "-s", lossy);
    long size_speedy = file_size(itg_path);
    if (size_speedy < 0) size_speedy = 0;

    /*
     * Python: if size_speedy * 0.9 < size_default -> use speedy
     *         else                                 -> use default
     */
    if (size_default > 0 &&
        (size_speedy == 0 || (double)size_speedy * 0.9 >= (double)size_default)) {
        /* default wins */
        silent_remove(itg_path);
        if (tmp_default[0]) rename(tmp_default, itg_path);
    } else {
        /* speedy wins */
        if (tmp_default[0]) silent_remove(tmp_default);
    }

    if (tmp_png[0]) silent_remove(tmp_png);

    /* Move .itg -> dst */
    silent_remove(dst);
    if (rename(itg_path, dst) != 0) {
        /* Cross-device move: manual copy */
        FILE *fin  = fopen(itg_path, "rb");
        FILE *fout = fopen(dst, "wb");
        if (!fin || !fout) {
            if (fin)  fclose(fin);
            if (fout) fclose(fout);
            fprintf(stderr, "ERROR: itgconv did not produce output.\n");
            return -1;
        }
        char buf[65536]; size_t n;
        while ((n = fread(buf, 1, sizeof(buf), fin)) > 0) fwrite(buf, 1, n, fout);
        fclose(fin); fclose(fout);
        silent_remove(itg_path);
    }

    if (file_size(dst) < 0) {
        fprintf(stderr, "ERROR: itgconv did not produce output.\n");
        return -1;
    }

    if (dat_header && prepend_dat_header(dst) != 0) {
        fprintf(stderr, "ERROR: Failed to prepend dat header.\n");
        return -1;
    }

    long sz = file_size(dst);
    printf("[ITE_ITG] %s  (%ld bytes, %ux%u, ratio=%.1f%%)%s\n",
           dst, sz, w, h,
           (double)sz / (w * h * 4.0) * 100.0,
           dat_header ? " [+dat header]" : "");
    return 0;
}

/* =========================================================================
 * main / CLI
 * ========================================================================= */

static void usage(const char *prog)
{
    fprintf(stderr,
        "Usage: %s <image.png> [options]\n\n"
        "Options:\n"
        "  --target ite|ite_itg   Output format (default: ite_itg)\n"
        "  --out <file>           Output path   (default: <input>.dat)\n"
        "  --lossy <1-100>        Lossy quality for ite_itg (default: 0 = lossless)\n"
        "  --rgb565               Use RGB565 instead of RGBA8888 (ite_itg only)\n"
        "  --dat-header           Prepend guicreator 16-byte outer header\n",
        prog);
}

int main(int argc, char *argv[])
{
    if (argc < 2) { usage(argv[0]); return 1; }

    const char *input    = NULL;
    const char *target   = "ite_itg";
    const char *out_path = NULL;
    int lossy      = 0;
    int rgb565     = 0;
    int dat_header = 0;

    for (int i = 1; i < argc; i++) {
        if      (!strcmp(argv[i], "--target")     && i+1 < argc) target   = argv[++i];
        else if (!strcmp(argv[i], "--out")         && i+1 < argc) out_path = argv[++i];
        else if (!strcmp(argv[i], "--lossy")       && i+1 < argc) lossy    = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--rgb565"))                     rgb565     = 1;
        else if (!strcmp(argv[i], "--dat-header"))                 dat_header = 1;
        else if (argv[i][0] != '-')                                input      = argv[i];
        else {
            fprintf(stderr, "Unknown option: %s\n", argv[i]);
            usage(argv[0]); return 1;
        }
    }

    if (!input) {
        fprintf(stderr, "ERROR: No input file specified.\n");
        usage(argv[0]); return 1;
    }
    if (access(input, R_OK) != 0) {
        fprintf(stderr, "ERROR: File not found: %s\n", input);
        return 1;
    }
    if (strcmp(target, "ite") != 0 && strcmp(target, "ite_itg") != 0) {
        fprintf(stderr, "ERROR: --target must be 'ite' or 'ite_itg'\n");
        return 1;
    }

    char default_out[PATH_MAX];
    replace_ext(input, ".dat", default_out, sizeof(default_out));
    const char *dst = out_path ? out_path : default_out;

    int ret = (strcmp(target, "ite") == 0)
        ? convert_ite(input, dst)
        : convert_ite_itg(input, dst, lossy, rgb565, dat_header);

    return (ret == 0) ? 0 : 1;
}