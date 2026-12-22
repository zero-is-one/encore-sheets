#include "incoming_files.h"

#include <flutter/standard_method_codec.h>
#include <ole2.h>
#include <shellapi.h>
#include <shlobj.h>

#include "utils.h"

namespace {

constexpr char kChannel[] = "encore/incoming_files";
#ifdef NDEBUG
constexpr wchar_t kListenerClass[] = L"EncoreSheetsIncomingFiles";
constexpr wchar_t kRunningMutex[] = L"Local\\EncoreSheetsRunning";
#else
// A build being worked on runs beside the installed app.
constexpr wchar_t kListenerClass[] = L"EncoreSheetsIncomingFilesDebug";
constexpr wchar_t kRunningMutex[] = L"Local\\EncoreSheetsRunningDebug";
#endif

// Marks a WM_COPYDATA message as ours: paths, each ending in a null.
constexpr ULONG_PTR kFilesMessage = 0x454E4346;
constexpr DWORD kMaxMessageBytes = 4 * 1024 * 1024;

// What the app imports (ImportKind.importable and the backups of other
// apps, in lib/features/import).
constexpr const wchar_t* kFileTypes[] = {
    L".pdf",  L".jpg",      L".jpeg",  L".png",    L".tif",
    L".tiff", L".gif",      L".bmp",   L".webp",   L".txt",
    L".cho",  L".chopro",   L".chordpro", L".crd", L".pro",
    L".abc",  L".musicxml", L".xml",   L".mxl",    L".mscx",
    L".mscz", L".ly",       L".docx",  L".docm",   L".dotx",
    L".msb",  L".4sb",
};

// The app's own packages: it is what opens them.
constexpr const wchar_t* kPackageTypes[] = {L".encorescore", L".encoresetlist"};
constexpr wchar_t kPackageId[] = L"EncoreSheets.Package";

const std::wstring kClasses = L"Software\\Classes\\";

std::wstring ReadValue(const std::wstring& key, const wchar_t* name) {
  wchar_t value[1024];
  DWORD size = sizeof(value);
  if (::RegGetValueW(HKEY_CURRENT_USER, (kClasses + key).c_str(), name,
                     RRF_RT_REG_SZ, nullptr, value, &size) != ERROR_SUCCESS) {
    return std::wstring();
  }
  return value;
}

void WriteValue(const std::wstring& key, const wchar_t* name,
                const std::wstring& value) {
  ::RegSetKeyValueW(HKEY_CURRENT_USER, (kClasses + key).c_str(), name, REG_SZ,
                    value.c_str(),
                    static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
}

// The paths of the files in |data| (a drag from Explorer).
std::vector<std::wstring> DroppedFiles(IDataObject* data) {
  std::vector<std::wstring> files;
  FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
  STGMEDIUM medium = {};
  if (!data || FAILED(data->GetData(&format, &medium))) return files;
  HDROP drop = static_cast<HDROP>(medium.hGlobal);
  UINT count = ::DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
  for (UINT i = 0; i < count; i++) {
    std::wstring path(::DragQueryFileW(drop, i, nullptr, 0) + 1, L'\0');
    UINT length =
        ::DragQueryFileW(drop, i, path.data(), static_cast<UINT>(path.size()));
    path.resize(length);
    if (!path.empty()) files.push_back(path);
  }
  ::ReleaseStgMedium(&medium);
  return files;
}

}  // namespace

// Takes files dragged over the main window.
class IncomingFiles::DropTarget : public IDropTarget {
 public:
  explicit DropTarget(IncomingFiles* owner) : owner_(owner) {}
  virtual ~DropTarget() = default;

  // The app is closing: OLE may hold on to this a little longer.
  void Forget() { owner_ = nullptr; }

  IFACEMETHODIMP QueryInterface(REFIID iid, void** out) override {
    if (!out) return E_POINTER;
    if (iid == IID_IUnknown || iid == IID_IDropTarget) {
      *out = static_cast<IDropTarget*>(this);
      AddRef();
      return S_OK;
    }
    *out = nullptr;
    return E_NOINTERFACE;
  }

  IFACEMETHODIMP_(ULONG) AddRef() override {
    return ::InterlockedIncrement(&references_);
  }

  IFACEMETHODIMP_(ULONG) Release() override {
    ULONG left = ::InterlockedDecrement(&references_);
    if (left == 0) delete this;
    return left;
  }

  IFACEMETHODIMP DragEnter(IDataObject* data, DWORD keys, POINTL point,
                           DWORD* effect) override {
    FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1,
                        TYMED_HGLOBAL};
    files_ = data && data->QueryGetData(&format) == S_OK;
    if (files_ && owner_) owner_->SetDragging(true);
    return DragOver(keys, point, effect);
  }

  IFACEMETHODIMP DragOver(DWORD, POINTL, DWORD* effect) override {
    if (effect) {
      *effect = files_ ? (*effect & DROPEFFECT_COPY) : DROPEFFECT_NONE;
    }
    return S_OK;
  }

  IFACEMETHODIMP DragLeave() override {
    if (files_ && owner_) owner_->SetDragging(false);
    files_ = false;
    return S_OK;
  }

  IFACEMETHODIMP Drop(IDataObject* data, DWORD keys, POINTL point,
                      DWORD* effect) override {
    DragOver(keys, point, effect);
    if (files_ && owner_) {
      owner_->SetDragging(false);
      owner_->Receive(DroppedFiles(data));
      owner_->BringForward();
    }
    files_ = false;
    return S_OK;
  }

 private:
  LONG references_ = 1;
  IncomingFiles* owner_;
  bool files_ = false;
};

IncomingFiles::IncomingFiles() {
  WNDCLASSW window_class = {};
  window_class.lpszClassName = kListenerClass;
  window_class.hInstance = ::GetModuleHandle(nullptr);
  window_class.lpfnWndProc = IncomingFiles::WndProc;
  ::RegisterClassW(&window_class);
  listener_ =
      ::CreateWindowExW(0, kListenerClass, L"", 0, 0, 0, 0, 0, HWND_MESSAGE,
                        nullptr, window_class.hInstance, nullptr);
  if (listener_) {
    ::SetWindowLongPtr(listener_, GWLP_USERDATA,
                       reinterpret_cast<LONG_PTR>(this));
  }
}

IncomingFiles::~IncomingFiles() {
  Detach();
  if (listener_) ::DestroyWindow(listener_);
}

// static
std::vector<std::wstring> IncomingFiles::FromCommandLine() {
  std::vector<std::wstring> files;
  int count = 0;
  wchar_t** arguments = ::CommandLineToArgvW(::GetCommandLineW(), &count);
  if (!arguments) return files;
  for (int i = 1; i < count; i++) {
    DWORD attributes = ::GetFileAttributesW(arguments[i]);
    if (attributes == INVALID_FILE_ATTRIBUTES ||
        (attributes & FILE_ATTRIBUTE_DIRECTORY)) {
      continue;
    }
    // In full: the copy already running has a working folder of its own.
    DWORD size = ::GetFullPathNameW(arguments[i], 0, nullptr, nullptr);
    if (size == 0) continue;
    std::wstring path(size, L'\0');
    DWORD length = ::GetFullPathNameW(arguments[i], size, path.data(), nullptr);
    if (length == 0 || length >= size) continue;
    path.resize(length);
    files.push_back(path);
  }
  ::LocalFree(arguments);
  return files;
}

// static
bool IncomingFiles::HandOver(const std::vector<std::wstring>& files) {
  // The running copy owns this until its process ends.
  HANDLE mutex = ::CreateMutexW(nullptr, FALSE, kRunningMutex);
#ifndef NDEBUG
  // And beside another such build.
  if (files.empty()) {
    if (mutex) ::WaitForSingleObject(mutex, 0);
    return false;
  }
#endif
  if (!mutex) return false;

  std::wstring text;
  for (const std::wstring& file : files) {
    text += file;
    text.push_back(L'\0');
  }
  COPYDATASTRUCT data = {};
  data.dwData = kFilesMessage;
  data.cbData = static_cast<DWORD>(text.size() * sizeof(wchar_t));
  data.lpData = text.data();
  // Several files opened at once start several copies at once: the first
  // may not be listening yet. Or it is closing, and this one takes over
  // once it's gone.
  const ULONGLONG start = ::GetTickCount64();
  do {
    HWND listener =
        ::FindWindowExW(HWND_MESSAGE, nullptr, kListenerClass, nullptr);
    if (listener) {
      // Started by a click, this copy may come forward: pass that on.
      DWORD process = 0;
      ::GetWindowThreadProcessId(listener, &process);
      ::AllowSetForegroundWindow(process);
      DWORD_PTR taken = FALSE;
      // The first copy may be busy starting up.
      if (::SendMessageTimeoutW(listener, WM_COPYDATA, 0,
                                reinterpret_cast<LPARAM>(&data), SMTO_NORMAL,
                                20000, &taken) != 0 &&
          taken == TRUE) {
        return true;
      }
    }
    DWORD wait = ::WaitForSingleObject(mutex, 50);
    if (wait == WAIT_OBJECT_0 || wait == WAIT_ABANDONED) return false;
  } while (::GetTickCount64() - start < 20000);
  // It runs but doesn't answer. Two copies would write over each other's
  // library, so this one still doesn't open.
  return true;
}

// static
void IncomingFiles::RegisterFileTypes() {
  std::wstring exe(32768, L'\0');
  DWORD length = ::GetModuleFileNameW(nullptr, exe.data(),
                                      static_cast<DWORD>(exe.size()));
  if (length == 0 || length >= exe.size()) return;
  exe.resize(length);
  const std::wstring command = L"\"" + exe + L"\" \"%1\"";
  const std::wstring app =
      L"Applications\\" + exe.substr(exe.find_last_of(L'\\') + 1);
  const std::wstring package = kPackageId;
  if (ReadValue(app + L"\\shell\\open\\command", nullptr) == command &&
      ReadValue(package + L"\\shell\\open\\command", nullptr) == command) {
    return;
  }

  WriteValue(app, L"FriendlyAppName", L"Encore Sheets");
  for (const wchar_t* type : kFileTypes) {
    WriteValue(app + L"\\SupportedTypes", type, L"");
  }
  WriteValue(package, nullptr, L"Encore Sheets");
  WriteValue(package + L"\\DefaultIcon", nullptr, L"\"" + exe + L"\",0");
  for (const wchar_t* type : kPackageTypes) {
    WriteValue(app + L"\\SupportedTypes", type, L"");
    WriteValue(std::wstring(type) + L"\\OpenWithProgids", kPackageId, L"");
    if (ReadValue(type, nullptr).empty()) WriteValue(type, nullptr, package);
  }
  // Last, as they mark the rest as written. "Player": Explorer opens any
  // number of selected files, not 15 at most.
  for (const std::wstring& key : {app, package}) {
    WriteValue(key + L"\\shell\\open", L"MultiSelectModel", L"Player");
    WriteValue(key + L"\\shell\\open\\command", nullptr, command);
  }
  ::SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nullptr, nullptr);
}

void IncomingFiles::Receive(const std::vector<std::wstring>& files) {
  if (files.empty()) return;
  waiting_.insert(waiting_.end(), files.begin(), files.end());
  if (channel_) channel_->InvokeMethod("arrived", nullptr);
}

void IncomingFiles::Attach(flutter::BinaryMessenger* messenger, HWND window) {
  Detach();
  closing_ = false;
  window_ = window;
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, kChannel, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "take") {
          flutter::EncodableList files;
          for (const std::wstring& file : waiting_) {
            files.push_back(
                flutter::EncodableValue(Utf8FromUtf16(file.c_str())));
          }
          waiting_.clear();
          result->Success(flutter::EncodableValue(flutter::EncodableMap{
              {flutter::EncodableValue("files"),
               flutter::EncodableValue(files)},
              {flutter::EncodableValue("failed"), flutter::EncodableValue(0)},
          }));
        } else if (call.method_name() == "done") {
          // They are the user's own files, not copies: nothing to remove.
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  // Flutter's view fills the window and takes no drops itself, so OLE
  // offers them to the window it's in.
  drop_target_ = new DropTarget(this);
  ::RegisterDragDrop(window_, drop_target_);
}

void IncomingFiles::Detach() {
  closing_ = true;
  if (drop_target_) {
    ::RevokeDragDrop(window_);
    drop_target_->Forget();
    drop_target_->Release();
    drop_target_ = nullptr;
  }
  channel_ = nullptr;
  window_ = nullptr;
}

void IncomingFiles::SetDragging(bool dragging) {
  if (!channel_) return;
  channel_->InvokeMethod("dragging",
                         std::make_unique<flutter::EncodableValue>(dragging));
}

void IncomingFiles::BringForward() {
  if (!window_) return;
  if (::IsIconic(window_)) ::ShowWindow(window_, SW_RESTORE);
  ::SetForegroundWindow(window_);
}

// static
LRESULT CALLBACK IncomingFiles::WndProc(HWND window, UINT message,
                                        WPARAM wparam,
                                        LPARAM lparam) noexcept {
  auto* self = reinterpret_cast<IncomingFiles*>(
      ::GetWindowLongPtr(window, GWLP_USERDATA));
  if (message != WM_COPYDATA || !self) {
    return ::DefWindowProc(window, message, wparam, lparam);
  }
  const auto* data = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
  // Closing: the copy that asks opens in this one's place.
  if (self->closing_) return FALSE;
  // No files: the app was only started again.
  if (!data || data->dwData != kFilesMessage ||
      (!data->lpData && data->cbData != 0) || data->cbData > kMaxMessageBytes || data->cbData % sizeof(wchar_t) != 0) {
    return FALSE;
  }
  const auto* text = static_cast<const wchar_t*>(data->lpData);
  const size_t size = data->cbData / sizeof(wchar_t);
  std::vector<std::wstring> files;
  std::wstring file;
  for (size_t i = 0; i < size; i++) {
    if (text[i] != L'\0') {
      file.push_back(text[i]);
    } else if (!file.empty()) {
      files.push_back(file);
      file.clear();
    }
  }
  self->Receive(files);
  self->BringForward();
  return TRUE;
}
