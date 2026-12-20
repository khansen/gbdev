#include "xm.h"
#include <stdlib.h>
#include <string.h>

#define read_byte(fp) (unsigned char)fgetc(fp)

/* Reads a short (little-endian) */
static unsigned short read_ushort(FILE *fp)
{
    unsigned short result;
    result = read_byte(fp);        /* Low byte */
    result |= (unsigned short)(read_byte(fp) << 8);  /* High byte */
    return result;
}
/* Reads an int (little-endian) */
static unsigned int read_uint(FILE *fp)
{
    unsigned int result;
    result = read_byte(fp);        /* Low byte */
    result |= (unsigned int)read_byte(fp) << 8;
    result |= (unsigned int)read_byte(fp) << 16;
    result |= (unsigned int)read_byte(fp) << 24;

    return result;
}

static int xm_read_header(FILE *fp, struct xm_header *out)
{
    if (fread(out->id_text, 1, 17, fp) != 17)
        return XM_PREMATURE_END_OF_FILE_ERROR;
    if (strncmp(out->id_text, "Extended Module: ", 17) != 0) {
        return XM_FORMAT_ERROR;
    }
    if (fread(out->module_name, 1, 20, fp) != 20)
        return XM_PREMATURE_END_OF_FILE_ERROR;
    out->pad1a = (char)read_byte(fp);
    if (out->pad1a != 0x1A)
        return XM_FORMAT_ERROR;
    if (fread(out->tracker_name, 1, 20, fp) != 20)
        return XM_PREMATURE_END_OF_FILE_ERROR;
    out->version = read_ushort(fp);
    if (out->version < 0x0104)
        return XM_VERSION_ERROR;
    out->header_size = read_uint(fp);
    if (out->header_size != 0x0114)
        return XM_HEADER_SIZE_ERROR;
    out->song_length = read_ushort(fp);
    out->restart_position = read_ushort(fp);
    out->channel_count = read_ushort(fp);
    out->pattern_count = read_ushort(fp);
    out->instrument_count = read_ushort(fp);
    out->flags = read_ushort(fp);
    out->default_tempo = read_ushort(fp);
    out->default_bpm = read_ushort(fp);
    if (fread(out->pattern_order_table, 1, 256, fp) != 256)
        return XM_PREMATURE_END_OF_FILE_ERROR;
    if (out->song_length > 256 || out->pattern_count > 256 ||
        !out->pattern_count || !out->channel_count || out->channel_count > 32)
        return XM_FORMAT_ERROR;
    for (int i = 0; i < out->song_length; ++i) {
        if (out->pattern_order_table[i] >= out->pattern_count)
            return XM_FORMAT_ERROR;
    }
    return XM_NO_ERROR;
}

static int xm_read_pattern(FILE *fp, int channel_count, struct xm_pattern *out)
{
    unsigned int header_length;
    unsigned char packing_type;
    unsigned short row_count;
    unsigned short packed_data_size;
    long pos_before;
    header_length = read_uint(fp);
    if (header_length != 9)
        return XM_FORMAT_ERROR;
    packing_type = read_byte(fp);
    if (packing_type != 0)
        return XM_FORMAT_ERROR;
    row_count = read_ushort(fp);
    packed_data_size = read_ushort(fp);
    pos_before = ftell(fp);
    if (feof(fp) || ferror(fp) || pos_before < 0)
        return XM_PREMATURE_END_OF_FILE_ERROR;
    if (!row_count || row_count > 256)
        return XM_FORMAT_ERROR;
    out->row_count = row_count;
    out->data = calloc((size_t)channel_count * row_count, sizeof(*out->data));
    if (!out->data)
        return XM_MEMORY_ERROR;
    if (packed_data_size != 0) {
        /* unpack pattern data */
        int row, column;
        struct xm_pattern_slot *slot;
        slot = out->data;
        for (row = 0; row < row_count; ++row) {
	    for (column = 0; column < channel_count; ++column) {
	        unsigned char pattern_byte;
                unsigned char note = 0, instrument = 0, volume = 0, effect_type = 0, effect_param = 0;
	        pattern_byte = read_byte(fp);
                if (pattern_byte & 0x80) {
                    /* compressed */
                    if (pattern_byte & 0x01)
		        note = read_byte(fp);
		    if (pattern_byte & 0x02)
		        instrument = read_byte(fp);
		    if (pattern_byte & 0x04)
		        volume = read_byte(fp);
		    if (pattern_byte & 0x08)
		        effect_type = read_byte(fp);
		    if (pattern_byte & 0x10)
		        effect_param = read_byte(fp);
	        } else {
		    /* uncompressed */
		    note = pattern_byte;
		    instrument = read_byte(fp);
		    volume = read_byte(fp);
		    effect_type = read_byte(fp);
		    effect_param = read_byte(fp);
	        }
	        slot->note = note;
	        slot->instrument = instrument;
	        slot->volume = volume;
	        /* ### hackensack */
	        if ((effect_type == 0) && (effect_param != 0)) effect_type = 5; /* arpeggio */
	        slot->effect_type = effect_type;
	        slot->effect_param = effect_param;
                ++slot;
	    }
        }
        if (feof(fp) || ferror(fp))
            return XM_PREMATURE_END_OF_FILE_ERROR;
        if (ftell(fp) - pos_before != packed_data_size)
            return XM_FORMAT_ERROR;
    }
    return XM_NO_ERROR;
}

int xm_read(FILE *fp, struct xm *xm)
{
    /* read header */
    int ret = xm_read_header(fp, &xm->header);
    if (ret)
        return ret;
    /* read patterns */
    xm->patterns = calloc(xm->header.pattern_count, sizeof(*xm->patterns));
    if (!xm->patterns)
        return XM_MEMORY_ERROR;
    {
        int i;
        for (i = 0; i < xm->header.pattern_count; ++i) {
            ret = xm_read_pattern(fp, xm->header.channel_count, &xm->patterns[i]);
            if (ret) {
                xm_destroy(xm);
                return ret;
            }
        }
    }
    return XM_NO_ERROR;
}

void xm_print_header(const struct xm_header *head, FILE *fp)
{
    {
        char tmp[21];
        tmp[20] = '\0';
        memcpy(tmp, head->module_name, 20);
        fprintf(fp, "Module name: '%s'\n", tmp);
        memcpy(tmp, head->tracker_name, 20);
        fprintf(fp, "Tracker name: '%s'\n", tmp);
    }
    fprintf(fp, "Version: %.4X\n", head->version);
    fprintf(fp, "Song length: %d\n", head->song_length);
    fprintf(fp, "Restart position: %d\n", head->restart_position);
    fprintf(fp, "Number of channels: %d\n", head->channel_count);
    fprintf(fp, "Number of patterns: %d\n", head->pattern_count);
    fprintf(fp, "Number of instruments: %d\n", head->instrument_count);
    fprintf(fp, "Flags: %d\n", head->flags);
    fprintf(fp, "Default tempo: %d\n", head->default_tempo);
    fprintf(fp, "Default BPM: %d\n", head->default_bpm);
}

void xm_print_pattern(const struct xm *xm, int pindex, FILE *fp)
{
    int row;
    const struct xm_pattern *pat = &xm->patterns[pindex];
    for (row = 0; row < pat->row_count; ++row) {
        const struct xm_pattern_slot *slot = &pat->data[row * xm->header.channel_count];
        fprintf(fp, "%.2x: %.2x %.2x %.2x %.2x %.2x\n",
                row, slot->note, slot->instrument, slot->volume,
                slot->effect_type, slot->effect_param);
    }
}

void xm_destroy(struct xm *xm)
{
    int i;
    for (i = 0; i < xm->header.pattern_count; ++i)
        free(xm->patterns[i].data);
    free(xm->patterns);
}
