#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#include "xm.h"
#include "xm2cues.h"

static char program_version[] = "xm2cues 1.0";

/* Prints usage message and exits. */
static void usage(void)
{
    printf(
        "Usage: xm2cues [--output=FILE]\n"
        "              [--verbose]\n"
        "              [--help] [--usage] [--version]\n"
        "              FILE\n");
    exit(0);
}

/* Prints help message and exits. */
static void help(void)
{
    printf("Usage: xm2cues [OPTION...] FILE\n"
           "xm2cues converts Fasttracker ][ eXtended Module (XM) files to D-pad Hero button data.\n\n"
           "Options:\n\n"
           "  --output=FILE                   Store output in FILE\n"
           "  --verbose                       Print progress information to standard output\n"
           "  --help                          Give this help list\n"
           "  --usage                         Give a short usage message\n"
           "  --version                       Print program version\n");
    exit(0);
}

/* Prints version and exits. */
static void version(void)
{
    printf("%s\n", program_version);
    exit(0);
}

/**
  Program entrypoint.
*/
int main(int argc, char *argv[])
{
    int exit_code = 0;
    int verbose = 0;
    const char *input_filename = 0;
    const char *output_filename = 0;
    struct xm2cues_options options;
    options.label_prefix = 0;
    /* Process arguments. */
    {
        for (int i = 1; i < argc; ++i) {
            const char *p = argv[i];
            if (!strncmp("--", p, 2)) {
                const char *opt = &p[2];
                if (!strncmp("output=", opt, 7)) {
                    output_filename = &opt[7];
                } else if (!strcmp("verbose", opt)) {
                    verbose = 1;
                } else if (!strcmp("help", opt)) {
                    help();
                } else if (!strcmp("usage", opt)) {
                    usage();
                } else if (!strcmp("version", opt)) {
                    version();
                } else {
                    fprintf(stderr, "xm2cues: unrecognized option `%s'\n"
			    "Try `xm2cues --help' or `xm2cues --usage' for more information.\n", p);
                    return(-1);
                }
            } else if (input_filename) {
                fprintf(stderr, "xm2cues: expected one input file\n");
                return EXIT_FAILURE;
            } else {
                input_filename = p;
            }
        }
    }

    if (!input_filename) {
        fprintf(stderr, "xm2cues: no filename given\n"
                        "Try `xm2cues --help' or `xm2cues --usage' for more information.\n");
        return(-1);
    }

    FILE *in = fopen(input_filename, "rb");
    if (!in) {
        fprintf(stderr, "xm2cues: failed to open '%s' for reading\n", input_filename);
        return EXIT_FAILURE;
    }
    struct xm xm;
    int ret = xm_read(in, &xm);
    fclose(in);
    if (ret != XM_NO_ERROR) {
        const char *reason = "invalid XM file";
        switch (ret) {
            case XM_VERSION_ERROR: reason = "unsupported XM version"; break;
            case XM_HEADER_SIZE_ERROR: reason = "invalid header size"; break;
            case XM_PREMATURE_END_OF_FILE_ERROR: reason = "truncated XM file"; break;
            case XM_MEMORY_ERROR: reason = "out of memory"; break;
        }
        fprintf(stderr, "xm2cues: %s: %s\n", input_filename, reason);
        return EXIT_FAILURE;
    }

    if (verbose)
        xm_print_header(&xm.header, stdout);

    const char *slash = strrchr(input_filename, '/');
    const char *begin = slash ? slash + 1 : input_filename;
    const char *dot = strrchr(begin, '.');
    size_t len = dot ? (size_t)(dot - begin) : strlen(begin);
    char *prefix = malloc(len + 2);
    if (!prefix) {
        fprintf(stderr, "xm2cues: out of memory\n");
        xm_destroy(&xm);
        return EXIT_FAILURE;
    }
    memcpy(prefix, begin, len);
    strcpy(prefix + len, "_");
    options.label_prefix = prefix;
    options.input_filename = input_filename;
    options.program_version = program_version;

    struct stat src, dst;
    if (output_filename && stat(input_filename, &src) == 0 &&
        stat(output_filename, &dst) == 0 && src.st_dev == dst.st_dev &&
        src.st_ino == dst.st_ino) {
        fprintf(stderr, "xm2cues: input and output must be different files\n");
        exit_code = EXIT_FAILURE;
    } else {
        FILE *out = output_filename ? fopen(output_filename, "w") : stdout;
        if (!out) {
            fprintf(stderr, "xm2cues: failed to open '%s' for writing\n", output_filename);
            exit_code = EXIT_FAILURE;
        } else {
            if (!convert_xm_to_cues(&xm, &options, out))
                exit_code = EXIT_FAILURE;
            int failed = ferror(out);
            if (fclose(out) != 0 || failed) {
                fprintf(stderr, "xm2cues: failed to write output\n");
                exit_code = EXIT_FAILURE;
            }
        }
    }
    free(prefix);
    xm_destroy(&xm);
    return exit_code;
}
