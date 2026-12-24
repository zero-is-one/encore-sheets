#include "score_windows.h"

#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <windows.h>

#include <algorithm>
#include <vector>

namespace {

constexpr char kWindowsChannel[] = "encore/score_windows";
constexpr char kWindowChannel[] = "encore/score_window";
constexpr char kExitChannel[] = "encore/app_exit";
constexpr char kEntrypoint[] = "scoreWindowMain";

// Posted once the engine has let go of its PDFs; the timer closes the
// window anyway if it doesn't answer.
constexpr UINT kReleased = WM_APP + 1;
constexpr UINT_PTR kReleaseTimer = 1;
constexpr UINT kReleaseTimeoutMs = 3000;

// The same for the main window, once the app has saved (wparam: which
// save; lparam: whether it may close).
constexpr UINT kSaved = WM_APP + 2;
constexpr UINT_PTR kSaveTimer = 2;
constexpr UINT kSaveTimeoutMs = 10000;
// At the end of the session: under the 5 seconds after which Windows takes
// an app for hung.
constexpr ULONGLONG kEndSessionTimeoutMs = 4000;
// The user closes the app anyway, though not everything is saved.
constexpr UINT kCloseAnyway = WM_APP + 3;

// The score windows opened so far. A closed one has no handle any more and
// is let go of at the next Open (never from inside its own messages).
std::vector<std::unique_ptr<ScoreWindow>> g_windows;

std::wstring Utf16FromUtf8(const std::string& s) {
  if (s.empty()) return std::wstring();
  int length = ::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.data(),
                                     static_cast<int>(s.size()), nullptr, 0);
  if (length <= 0) return std::wstring();
  std::wstring out(length, L'\0');
  ::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.data(),
                        static_cast<int>(s.size()), out.data(), length);
  return out;
}

// The string argument |key| of a call, or "".
std::string Argument(const flutter::MethodCall<flutter::EncodableValue>& call,
                     const char* key) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  if (!args) return std::string();
  auto it = args->find(flutter::EncodableValue(std::string(key)));
  if (it == args->end()) return std::string();
  const auto* value = std::get_if<std::string>(&it->second);
  return value ? *value : std::string();
}

// A score uid as the library writes them; "" for anything else.
std::string ValidUid(const std::string& s) {
  if (s.empty() || s.size() > 128) return std::string();
  for (char c : s) {
    bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '.' || c == '_' || c == ':' ||
              c == '-';
    if (!ok) return std::string();
  }
  return s;
}

// A 0-based page number, or "" (where the score was left).
std::string ValidPage(const std::string& s) {
  if (s.empty() || s.size() > 6) return std::string();
  for (char c : s) {
    if (c < '0' || c > '9') return std::string();
  }
  return s;
}

// The window's title: the score's, or the app's with none.
std::wstring TitleFor(const std::string& title) {
  std::wstring t = Utf16FromUtf8(title.substr(0, 600));
  return t.empty() ? std::wstring(L"Encore Sheets") : t;
}

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> Channel(
    flutter::FlutterEngine* engine, const char* name) {
  return std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), name,
      &flutter::StandardMethodCodec::GetInstance());
}

}  // namespace

MainWindow::MainWindow(const flutter::DartProject& project,
                       IncomingFiles* incoming)
    : FlutterWindow(project), incoming_(incoming) {}

MainWindow::~MainWindow() {}

void MainWindow::ConfigureEngine(flutter::FlutterEngine* engine) {
  incoming_->Attach(engine->messenger(), GetHandle());
  channel_ = Channel(engine, kWindowsChannel);
  channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "supported") {
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "open") {
          bool opened = score_windows::Open(Argument(call, "uid"),
                                            Argument(call, "title"),
                                            Argument(call, "page"));
          result->Success(flutter::EncodableValue(opened));
        } else {
          result->NotImplemented();
        }
      });
  exit_ = Channel(engine, kExitChannel);
  exit_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "ready") {
          exit_ready_ = true;
          result->Success();
        } else if (call.method_name() == "close") {
          // Not from inside the engine's own call.
          if (HWND hwnd = GetHandle()) ::PostMessage(hwnd, kCloseAnyway, 0, 0);
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

void MainWindow::OnDestroy() {
  incoming_->Detach();
  channel_ = nullptr;
  exit_ = nullptr;
  FlutterWindow::OnDestroy();
}

void MainWindow::Save(HWND hwnd) {
  saved_ = false;
  const WPARAM save = ++save_;
  auto done = [hwnd, save](bool may_close) {
    ::PostMessage(hwnd, kSaved, save, may_close ? 1 : 0);
  };
  exit_->InvokeMethod(
      "closing", nullptr,
      std::make_unique<flutter::MethodResultFunctions<flutter::EncodableValue>>(
          [done](const flutter::EncodableValue* value) {
            const bool* may_close = value ? std::get_if<bool>(value) : nullptr;
            done(!may_close || *may_close);
          },
          [done](const std::string&, const std::string&,
                 const flutter::EncodableValue*) { done(true); },
          [done]() { done(true); }));
}

void MainWindow::Saved(HWND hwnd, bool may_close) {
  ::KillTimer(hwnd, kSaveTimer);
  saved_ = true;
  may_close_ = may_close;
  // EndSession, further up the stack, still needs the window.
  if (!closing_ || ending_) return;
  if (may_close) {
    ::DestroyWindow(hwnd);
    return;
  }
  // Stays, and Dart asks: where it can be seen.
  closing_ = false;
  incoming_->NotClosing();
  if (::IsIconic(hwnd)) ::ShowWindow(hwnd, SW_RESTORE);
  ::SetForegroundWindow(hwnd);
}

void MainWindow::EndSession(HWND hwnd) {
  ending_ = true;
  // A close under way is saving already.
  if (!closing_) Save(hwnd);
  // Dart answers through this thread's messages. No exit_: the window went.
  const ULONGLONG until = ::GetTickCount64() + kEndSessionTimeoutMs;
  while (!saved_ && exit_) {
    const ULONGLONG now = ::GetTickCount64();
    if (now >= until) break;
    ::MsgWaitForMultipleObjectsEx(0, nullptr, static_cast<DWORD>(until - now),
                                  QS_ALLINPUT, MWMO_INPUTAVAILABLE);
    MSG msg;
    if (!::PeekMessage(&msg, nullptr, 0, 0, PM_REMOVE)) continue;
    if (msg.message == WM_QUIT) {
      // The main loop's to see.
      ::PostQuitMessage(static_cast<int>(msg.wParam));
      break;
    }
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }
  ending_ = false;
  // The close that waited goes on, should Windows let the app live on.
  if (closing_ && exit_) {
    ::PostMessage(hwnd, kSaved, save_, !saved_ || may_close_ ? 1 : 0);
  }
}

LRESULT MainWindow::MessageHandler(HWND hwnd, UINT const message,
                                   WPARAM const wparam,
                                   LPARAM const lparam) noexcept {
  switch (message) {
    case WM_CLOSE:
      if (closing_) return 0;
      if (exit_ && exit_ready_) {
        closing_ = true;
        incoming_->Closing();
        // The session's end is saving already, and closes after.
        if (ending_) return 0;
        ::SetTimer(hwnd, kSaveTimer, kSaveTimeoutMs, nullptr);
        Save(hwnd);
        return 0;
      }
      break;
    case WM_ENDSESSION:
      // Shutting down, signing out or restarting for updates sends no
      // WM_CLOSE. Nothing is saved at WM_QUERYENDSESSION: that can still be
      // called off (wparam FALSE here), and saving closes Rearrange.
      if (!wparam || !exit_ || !exit_ready_) break;
      if (!ending_) EndSession(hwnd);
      return 0;
    case WM_TIMER:
      if (wparam != kSaveTimer) break;
      Saved(hwnd, true);
      return 0;
    case kSaved:
      // Not the late answer to an earlier save.
      if (wparam == save_) Saved(hwnd, lparam != 0);
      return 0;
    case kCloseAnyway:
      // The session's end closes it itself.
      if (!ending_) ::DestroyWindow(hwnd);
      return 0;
  }
  return FlutterWindow::MessageHandler(hwnd, message, wparam, lparam);
}

ScoreWindow::ScoreWindow(const flutter::DartProject& project)
    : FlutterWindow(project) {}

ScoreWindow::~ScoreWindow() {}

void ScoreWindow::ConfigureEngine(flutter::FlutterEngine* engine) {
  channel_ = Channel(engine, kWindowChannel);
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "state") {
          if (HWND hwnd = GetHandle()) {
            ::SetWindowTextW(hwnd, TitleFor(Argument(call, "title")).c_str());
          }
          result->Success();
        } else if (call.method_name() == "close") {
          if (HWND hwnd = GetHandle()) ::PostMessage(hwnd, WM_CLOSE, 0, 0);
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

void ScoreWindow::OnDestroy() {
  channel_ = nullptr;
  FlutterWindow::OnDestroy();
}

LRESULT ScoreWindow::MessageHandler(HWND hwnd, UINT const message,
                                    WPARAM const wparam,
                                    LPARAM const lparam) noexcept {
  switch (message) {
    case WM_CLOSE:
      if (releasing_) return 0;
      if (channel_) {
        releasing_ = true;
        ::SetTimer(hwnd, kReleaseTimer, kReleaseTimeoutMs, nullptr);
        auto done = [hwnd]() { ::PostMessage(hwnd, kReleased, 0, 0); };
        channel_->InvokeMethod(
            "release", nullptr,
            std::make_unique<
                flutter::MethodResultFunctions<flutter::EncodableValue>>(
                [done](const flutter::EncodableValue*) { done(); },
                [done](const std::string&, const std::string&,
                       const flutter::EncodableValue*) { done(); },
                [done]() { done(); }));
        return 0;
      }
      break;
    case WM_TIMER:
      if (wparam != kReleaseTimer) break;
      [[fallthrough]];
    case kReleased:
      ::KillTimer(hwnd, kReleaseTimer);
      ::DestroyWindow(hwnd);
      return 0;
  }
  return FlutterWindow::MessageHandler(hwnd, message, wparam, lparam);
}

namespace score_windows {

bool Open(const std::string& uid, const std::string& title,
          const std::string& page) {
  std::string score = ValidUid(uid);
  if (score.empty()) return false;
  // Let go of the windows closed since.
  g_windows.erase(std::remove_if(g_windows.begin(), g_windows.end(),
                                 [](const std::unique_ptr<ScoreWindow>& w) {
                                   return w->GetHandle() == nullptr;
                                 }),
                  g_windows.end());

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint(kEntrypoint);
  project.set_dart_entrypoint_arguments({score, ValidPage(page)});

  // A page's shape, as tall as the work area allows, a little in from the
  // corner (and each next one further in).
  RECT work{};
  ::SystemParametersInfo(SPI_GETWORKAREA, 0, &work, 0);
  POINT corner{work.left, work.top};
  double scale =
      FlutterDesktopGetDpiForMonitor(
          ::MonitorFromPoint(corner, MONITOR_DEFAULTTOPRIMARY)) /
      96.0;
  if (scale <= 0) scale = 1;
  unsigned int height = static_cast<unsigned int>(
      std::clamp((work.bottom - work.top) / scale - 80, 400.0, 1100.0));
  unsigned int width = static_cast<unsigned int>(height * 0.78);
  int step = 30 * static_cast<int>(g_windows.size() % 8);
  Win32Window::Point origin(
      static_cast<unsigned int>(work.left / scale + 60 + step),
      static_cast<unsigned int>(work.top / scale + 30 + step));

  auto window = std::make_unique<ScoreWindow>(project);
  if (!window->Create(TitleFor(title), origin,
                      Win32Window::Size(width, height))) {
    return false;
  }
  g_windows.push_back(std::move(window));
  return true;
}

void CloseAll() { g_windows.clear(); }

}  // namespace score_windows
