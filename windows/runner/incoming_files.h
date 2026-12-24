#ifndef RUNNER_INCOMING_FILES_H_
#define RUNNER_INCOMING_FILES_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <string>
#include <vector>

// Files opened with the app (Explorer > Open with) or dropped on its main
// window ("encore/incoming_files", see incoming_files.dart). They are kept
// until the app takes them, which may be well after it started.
//
// Explorer starts the app once per file, also while it runs: a later start
// hands its files to the copy already running and quits (HandOver). So does
// one with no files, which only brings that copy forward: two copies would
// write over each other's library. Each copy listens on a message-only window made before anything else.
class IncomingFiles {
 public:
  IncomingFiles();
  ~IncomingFiles();
  IncomingFiles(const IncomingFiles&) = delete;
  IncomingFiles& operator=(const IncomingFiles&) = delete;

  // The files named on this process's command line.
  static std::vector<std::wstring> FromCommandLine();

  // Gives |files| (none: just the word to come forward) to the copy of the
  // app already running. False if there is none, and this one is to open.
  // A debug build with no files always opens. Call once, before making an IncomingFiles.
  static bool HandOver(const std::vector<std::wstring>& files);

  // Puts the app in Explorer's Open with list for the kinds of file it
  // imports, for this user, and makes it open its own packages. Takes over
  // no other kind of file.
  static void RegisterFileTypes();

  // |files| arrived.
  void Receive(const std::vector<std::wstring>& files);

  // The main window |window| is up, with its engine's |messenger|.
  void Attach(flutter::BinaryMessenger* messenger, HWND window);
  // The main window is to close, once the app has saved: files opened from
  // now on are for the copy that opens next.
  void Closing() { closing_ = true; }
  // It stays after all.
  void NotClosing() { closing_ = false; }
  // The main window closes.
  void Detach();

  // Files are over the window, or no longer.
  void SetDragging(bool dragging);

 private:
  class DropTarget;

  static LRESULT CALLBACK WndProc(HWND window, UINT message, WPARAM wparam,
                                  LPARAM lparam) noexcept;
  void BringForward();

  HWND listener_ = nullptr;
  HWND window_ = nullptr;
  // The main window closes or has closed; the process is about to end.
  bool closing_ = false;
  DropTarget* drop_target_ = nullptr;
  std::vector<std::wstring> waiting_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_INCOMING_FILES_H_
