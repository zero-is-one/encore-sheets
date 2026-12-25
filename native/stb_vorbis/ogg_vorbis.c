// What lib/core/audio/ogg_vorbis.dart calls to read Ogg Vorbis files.

#define STB_VORBIS_NO_STDIO
#define STB_VORBIS_NO_PUSHDATA_API
#include "stb_vorbis.c"

#if defined(_WIN32)
#define EXPORT __declspec(dllexport)
#else
#define EXPORT __attribute__((visibility("default")))
#endif

// Null if it isn't Ogg Vorbis. data must stay until encore_ogg_close.
EXPORT void *encore_ogg_open(const unsigned char *data, int length) {
  int error = 0;
  return stb_vorbis_open_memory(data, length, &error, NULL);
}

// How many samples each channel has, as the file says. 0 if it doesn't.
EXPORT long long encore_ogg_length(void *ogg) {
  return stb_vorbis_stream_length_in_samples((stb_vorbis *)ogg);
}

EXPORT int encore_ogg_channels(void *ogg) {
  return stb_vorbis_get_info((stb_vorbis *)ogg).channels;
}

EXPORT int encore_ogg_rate(void *ogg) {
  return (int)stb_vorbis_get_info((stb_vorbis *)ogg).sample_rate;
}

// Fills out with up to count samples, the channels in turn. The samples of
// each channel read: 0 at the end. Damaged spots are skipped: the decoder
// stops at one, but each new try is a step further into the file.
EXPORT int encore_ogg_read(void *ogg, int channels, short *out, int count) {
  stb_vorbis *v = (stb_vorbis *)ogg;
  int n = 0;
  for (int tries = 0; n == 0 && !v->eof && tries < 1 << 26; tries++) {
    n = stb_vorbis_get_samples_short_interleaved(v, channels, out, count);
  }
  return n;
}

EXPORT void encore_ogg_close(void *ogg) { stb_vorbis_close((stb_vorbis *)ogg); }
