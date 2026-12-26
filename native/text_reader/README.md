# Reading printed text

`encore_text_read` (text_reader.h) finds the words in a picture of a page
with the system's own text recognition:

- **Windows:** `Windows.Media.Ocr`, in the languages set up on the PC.
- **iPad and Mac:** Apple's Vision framework.

`hook/build.dart` builds it; `lib/core/text_reader/` calls it. Nothing is
bundled and nothing leaves the device.

**Android** has no recognition of its own, so it uses Tesseract through
Tesseract4Android (`TextReader.kt`), with English data in
`android/app/src/main/assets/tessdata/eng.traineddata`. That file is from
[tessdata_fast](https://github.com/tesseract-ocr/tessdata_fast). Both are
Apache 2.0.
