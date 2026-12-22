#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "incoming_files.h"
#include "score_windows.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Only one copy runs: it gets the files opened with this one, or just
  // comes forward.
  const std::vector<std::wstring> files = IncomingFiles::FromCommandLine();
  if (IncomingFiles::HandOver(files)) return EXIT_SUCCESS;
  // Listening from here on, before anything slow.
  IncomingFiles incoming;
  incoming.Receive(files);

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  // And OLE, for files dropped on the window.
  ::OleInitialize(nullptr);
#ifdef NDEBUG
  // Not from debug builds: the last build to run would take the name.
  IncomingFiles::RegisterFileTypes();
#endif

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  MainWindow window(project, &incoming);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"encore_sheets", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  // Score windows close with the app, before COM goes.
  score_windows::CloseAll();

  ::OleUninitialize();
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
