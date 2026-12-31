#ifndef UMA_SESSION_NOTICES_H_
#define UMA_SESSION_NOTICES_H_

#include <windows.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <memory>
#include <string>
#include <variant>
#include "uma_tray.h"

// One transient window owned by the runner. No toast history, shell commands,
// external links, disk writes or private messages left after the owner exits.
namespace uma_notices {
inline HWND popup = nullptr;

inline void Clear() {
  if (popup != nullptr) {
    DestroyWindow(popup);
  }
}

inline LRESULT CALLBACK NoticeProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
  switch (msg) {
    case WM_TIMER:
    case WM_CLOSE:
      DestroyWindow(hwnd);
      return 0;
    case WM_LBUTTONUP:
      DestroyWindow(hwnd);
      if (uma_tray::active) uma_tray::Restore();
      return 0;
    case WM_NCDESTROY:
      if (popup == hwnd) popup = nullptr;
      break;
  }
  return DefWindowProcW(hwnd, msg, wp, lp);
}

inline std::wstring Field(const flutter::EncodableMap& data, const char* name) {
  const auto it = data.find(flutter::EncodableValue(name));
  if (it == data.end()) return {};
  const auto* s = std::get_if<std::string>(&it->second);
  if (s == nullptr || s->empty() || s->size() > 16384 ||
      s->find('\0') != std::string::npos) return {};
  const int bytes = static_cast<int>(s->size());
  const int len = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
                                       s->data(), bytes, nullptr, 0);
  if (len <= 0) return {};
  std::wstring out(static_cast<size_t>(len), L' ');
  if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s->data(), bytes,
                          out.data(), len) != len) return {};
  return out;
}

inline bool Show(HWND owner, const flutter::EncodableMap& data) {
  if (!IsWindow(owner)) return false;
  const bool background = IsIconic(owner) || !IsWindowVisible(owner) ||
                          GetForegroundWindow() != owner;
  if (background && uma_tray::State() != 2) return false;
  const auto title = Field(data, "title");
  const auto body = Field(data, "body");
  // The in-app banner can offer an inbox button for incomplete messages.
  if (title.empty() || body.empty() || title == body) return false;
  RECT area{};
  if (background) {
    if (!SystemParametersInfoW(SPI_GETWORKAREA, 0, &area, 0)) return false;
  } else if (!GetWindowRect(owner, &area)) return false;
  const auto instance = GetModuleHandleW(nullptr);
  constexpr wchar_t cls[] = L"UMA_SessionNotice_168";
  WNDCLASSW wc{};
  wc.lpfnWndProc = NoticeProc;
  wc.hInstance = instance;
  wc.hbrBackground = GetSysColorBrush(COLOR_BTNFACE);
  wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
  wc.lpszClassName = cls;
  if (!RegisterClassW(&wc) && GetLastError() != ERROR_CLASS_ALREADY_EXISTS) {
    return false;
  }
  const int available = static_cast<int>(area.right - area.left) - 40;
  if (available < 250 || area.bottom - area.top < 175) return false;
  const int width = available > 420 ? 420 : available;
  Clear();
  const DWORD styles = WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW |
      (background ? WS_EX_TOPMOST : 0);
  popup = CreateWindowExW(styles, cls, L"",
                          WS_POPUP | WS_BORDER, area.right - width - 20,
                          area.bottom - 126, width, 102, background ? nullptr : owner, nullptr,
                          instance, nullptr);
  if (!popup) return false;
  auto label = [width, instance](const std::wstring& text, int y,
                                 int height, DWORD format) {
    const HWND child = CreateWindowExW(0, L"STATIC", text.c_str(),
      WS_CHILD | WS_VISIBLE | SS_NOPREFIX | format, 12, y,
      width - 26, height, popup, nullptr, instance, nullptr);
    if (child) SendMessageW(child, WM_SETFONT,
          reinterpret_cast<WPARAM>(GetStockObject(DEFAULT_GUI_FONT)), FALSE);
    return child != nullptr;
  };
  if (!label(title, 9, 21, SS_ENDELLIPSIS) || !label(body, 32, 62, SS_LEFT) ||
      !SetTimer(popup, 1, 9000, nullptr)) {
    Clear();
    return false;
  }
  ShowWindow(popup, SW_SHOWNOACTIVATE);
  if (!IsWindowVisible(popup)) {
    Clear();
    return false;
  }
  return true;
}

inline void Register(flutter::BinaryMessenger* messenger, HWND owner) {
  using Value = flutter::EncodableValue;
  uma_tray::Install(owner, Clear);
  flutter::MethodChannel<Value> channel(
      messenger, "uma/windows-notices", &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([owner](const flutter::MethodCall<Value>& call,
      std::unique_ptr<flutter::MethodResult<Value>> result) {
    if (call.method_name() == "tray") {
      const auto* enabled = std::get_if<bool>(call.arguments());
      if (enabled && *enabled) {
        result->Success(Value(uma_tray::Start()));
      } else {
        uma_tray::Stop();
        result->Success(Value(true));
      }
    } else if (call.method_name() == "trayState") {
      result->Success(Value(uma_tray::State()));
    } else if (call.method_name() == "clear") {
      Clear();
      result->Success(Value(true));
    } else if (call.method_name() == "show") {
      const auto* data = std::get_if<flutter::EncodableMap>(call.arguments());
      result->Success(Value(data && Show(owner, *data)));
    } else {
      result->NotImplemented();
    }
  });
}
}  // namespace uma_notices
#endif  // UMA_SESSION_NOTICES_H_
