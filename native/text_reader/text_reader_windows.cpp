#include "text_reader.h"

#include <windows.h>

#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>

#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>

namespace {

using winrt::Windows::Graphics::Imaging::BitmapPixelFormat;
using winrt::Windows::Graphics::Imaging::SoftwareBitmap;
using winrt::Windows::Media::Ocr::OcrEngine;
using winrt::Windows::Storage::Streams::Buffer;

// Reads the user's languages, or any it can when it knows none of them.
OcrEngine Engine() {
  if (auto engine = OcrEngine::TryCreateFromUserProfileLanguages()) {
    return engine;
  }
  for (const auto& language : OcrEngine::AvailableRecognizerLanguages()) {
    if (auto engine = OcrEngine::TryCreateFromLanguage(language)) {
      return engine;
    }
  }
  return nullptr;
}

bool Read(const uint8_t* gray, int32_t width, int32_t height,
          std::string& out) {
  const OcrEngine engine = Engine();
  if (!engine) return false;
  const uint32_t most = OcrEngine::MaxImageDimension();
  if (static_cast<uint32_t>(width) > most ||
      static_cast<uint32_t>(height) > most) {
    return false;
  }
  const uint32_t size = static_cast<uint32_t>(width) * height;
  Buffer pixels(size);
  pixels.Length(size);
  std::memcpy(pixels.data(), gray, size);
  const auto bitmap = SoftwareBitmap::CreateCopyFromBuffer(
      pixels, BitmapPixelFormat::Gray8, width, height);
  const auto result = engine.RecognizeAsync(bitmap).get();
  for (const auto& line : result.Lines()) {
    for (const auto& word : line.Words()) {
      const auto box = word.BoundingRect();
      out += std::to_string(box.X) + '\t' + std::to_string(box.Y) + '\t' +
             std::to_string(box.X + box.Width) + '\t' +
             std::to_string(box.Y + box.Height) + "\t-1\t" +
             winrt::to_string(word.Text()) + '\n';
    }
  }
  return true;
}

}  // namespace

char* encore_text_read(const uint8_t* gray, int32_t width, int32_t height) {
  if (!gray || width <= 0 || height <= 0) return nullptr;
  std::string out;
  bool read = false;
  // On a thread of its own: waiting for the system isn't allowed on one that
  // something else has set up as single-threaded.
  std::thread([&] {
    try {
      winrt::init_apartment();
      try {
        read = Read(gray, width, height, out);
      } catch (...) {
        read = false;
      }
      winrt::uninit_apartment();
    } catch (...) {
    }
  }).join();
  if (!read) return nullptr;
  char* text = static_cast<char*>(std::malloc(out.size() + 1));
  if (text) std::memcpy(text, out.c_str(), out.size() + 1);
  return text;
}

void encore_text_free(char* text) { std::free(text); }
