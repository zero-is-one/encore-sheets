#ifndef RUNNER_SCORE_WINDOWS_H_
#define RUNNER_SCORE_WINDOWS_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "flutter_window.h"
#include "incoming_files.h"

// The app's main window: also answers "encore/score_windows" (score
// details > New window), opening each score in a ScoreWindow, and takes the
// files that arrive in |incoming|, which outlives it.
//
// Closing it lets the app save what's still open first
// (lib/core/unsaved_work.dart, "encore/app_exit"): the engine asks Dart about
// closing only for the last window, and tells it nothing in time otherwise.
// So does the end of the Windows session. If it couldn't, the window stays,
// and Dart asks whether to close anyway (`close`).
class MainWindow : public FlutterWindow {
 public:
  MainWindow(const flutter::DartProject& project, IncomingFiles* incoming);
  ~MainWindow() override;

 protected:
  void ConfigureEngine(flutter::FlutterEngine* engine) override;
  void OnDestroy() override;

  // Closes once the app has saved (`closing`), or after a while if it
  // doesn't answer.
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  IncomingFiles* incoming_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> exit_;

  // Has the app save (`closing`): Saved follows, once it has answered,
  // with whether it may close.
  void Save(HWND hwnd);
  void Saved(HWND hwnd, bool may_close);

  // The session is ending, and the process with it once this returns: waits
  // for the app to save, for a few seconds at most.
  void EndSession(HWND hwnd);

  // Whether Dart has started and answers `closing`.
  bool exit_ready_ = false;
  bool closing_ = false;
  // In EndSession.
  bool ending_ = false;
  // The last save asked for, whether it's answered, and whether the app may
  // close.
  WPARAM save_ = 0;
  bool saved_ = false;
  bool may_close_ = true;
};

// One score window: its own Flutter engine, run from `scoreWindowMain` with
// the score's uid and page. The engine reads the library itself and saves
// nothing. It tells the window the score showing ("encore/score_window":
// `state`) for its title. Closing the window shuts the engine down, which
// closes its PDFs.
class ScoreWindow : public FlutterWindow {
 public:
  explicit ScoreWindow(const flutter::DartProject& project);
  ~ScoreWindow() override;

 protected:
  void ConfigureEngine(flutter::FlutterEngine* engine) override;
  void OnDestroy() override;

  // Closing asks the engine to let go of its PDFs first (`release`), and
  // closes once it has, or after a few seconds whatever happens.
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  bool releasing_ = false;
};

namespace score_windows {

// Opens score |uid| on 0-based |page| ("" for where it was left) in a new
// window titled |title|. False if no window opened.
bool Open(const std::string& uid, const std::string& title,
          const std::string& page);

// Closes every score window (the app is quitting).
void CloseAll();

}  // namespace score_windows

#endif  // RUNNER_SCORE_WINDOWS_H_
