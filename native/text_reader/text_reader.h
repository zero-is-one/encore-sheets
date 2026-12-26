#pragma once

// Reads the words printed in a picture with the system's own text
// recognition. The same two functions on Windows (text_reader_windows.cpp)
// and on iPad and Mac (text_reader_apple.m).

#include <stdint.h>

#if defined(_WIN32)
#define ENCORE_EXPORT __declspec(dllexport)
#else
#define ENCORE_EXPORT __attribute__((visibility("default"))) __attribute__((used))
#endif

#ifdef __cplusplus
extern "C" {
#endif

// The words in a picture of |width| x |height| gray pixels (one byte each,
// 0 is black), as UTF-8: one a line, its left, top, right and bottom in
// pixels, how sure it is (0-100, or -1 when the system doesn't say) and the
// word, with tabs between. Null when the system can't read text. Blocks, so
// not for the UI thread. Free with encore_text_free.
ENCORE_EXPORT char* encore_text_read(const uint8_t* gray, int32_t width,
                                     int32_t height);

ENCORE_EXPORT void encore_text_free(char* text);

#ifdef __cplusplus
}
#endif
