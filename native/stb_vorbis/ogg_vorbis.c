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

EXPORT int encore_ogg_channels(void *ogg) {
  return stb_vorbis_get_info((stb_vorbis *)ogg).channels;
}

EXPORT int encore_ogg_rate(void *ogg) {
  return (int)stb_vorbis_get_info((stb_vorbis *)ogg).sample_rate;
}

// Fills out with up to count samples, the channels in turn. The samples of
// each channel read: 0 at the end.
EXPORT int encore_ogg_read(void *ogg, int channels, short *out, int count) {
  return stb_vorbis_get_samples_short_interleaved((stb_vorbis *)ogg, channels,
                                                  out, count);
}

EXPORT void encore_ogg_close(void *ogg) { stb_vorbis_close((stb_vorbis *)ogg); }
