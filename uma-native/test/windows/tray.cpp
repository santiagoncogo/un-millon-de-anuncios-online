// Native Windows message loop with a simulated shell. No real system notices.
#include <windows.h>
#include <commctrl.h>
#include <shellapi.h>
#include <shlobj.h>
#include <wtsapi32.h>
#include <cstdio>

static bool allow_icon = true;
static bool allow_session = true;
static bool allow_alerts = true;
static bool icon = false;
static bool watching = false;
static int cleared = 0;

static BOOL Notify(DWORD op, NOTIFYICONDATAW* data) {
  if (data->hWnd == nullptr) return FALSE;
  if (op == NIM_DELETE) {
    icon = false;
    return TRUE;
  }
  if (!allow_icon || (op == NIM_MODIFY && !icon) ||
      (data->uFlags & NIF_INFO)) return FALSE;
  icon = true;
  return TRUE;
}
static BOOL Subscribe(HWND, DWORD) {
  watching = allow_session;
  return watching ? TRUE : FALSE;
}
static BOOL Unsubscribe(HWND) {
  watching = false;
  return TRUE;
}
static HRESULT Policy(QUERY_USER_NOTIFICATION_STATE* state) {
  *state = allow_alerts ? QUNS_ACCEPTS_NOTIFICATIONS : QUNS_BUSY;
  return S_OK;
}
#define Shell_NotifyIconW Notify
#define WTSRegisterSessionNotification Subscribe
#define WTSUnRegisterSessionNotification Unsubscribe
#define SHQueryUserNotificationState Policy
#include "../../tools/windows/uma_tray.h"
#undef Shell_NotifyIconW
#undef WTSRegisterSessionNotification
#undef WTSUnRegisterSessionNotification
#undef SHQueryUserNotificationState
#define EXPECT(expr) do { if (!(expr)) { std::printf("Failed at %d\n", __LINE__); return 1; } ++checks; } while (0)

int main() {
  int checks = 0;
  auto window = [] {
    return CreateWindowExW(WS_EX_TOOLWINDOW, L"STATIC", L"", WS_POPUP, 0, 0,
                           1, 1, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
  };
  HWND w = window();
  EXPECT(w && uma_tray::Install(w, [] { ++cleared; }));
  EXPECT(!uma_tray::active && !icon && !watching);
  SendMessageW(w, WM_CLOSE, 0, 0);
  EXPECT(!IsWindow(w));
  w = window();
  EXPECT(w && uma_tray::Install(w, [] { ++cleared; }));
  allow_session = false;
  EXPECT(!uma_tray::Start() && !watching && !icon);
  allow_session = true;
  allow_icon = false;
  EXPECT(!uma_tray::Start() && !watching && !icon);
  allow_icon = true;
  EXPECT(uma_tray::Start() && watching && icon);
  EXPECT(uma_tray::CanShow(false));
  // Keep the old foreground state while the WTS notification is in flight.
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_SESSION_LOCK, 0);
  EXPECT(!uma_tray::CanShow(false) && !uma_tray::CanShow(true));
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_REMOTE_DISCONNECT, 0);
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_REMOTE_CONNECT, 0);
  EXPECT(!uma_tray::CanShow(false));
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_SESSION_UNLOCK, 0);
  EXPECT(uma_tray::CanShow(false));
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_CONSOLE_DISCONNECT, 0);
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_SESSION_UNLOCK, 0);
  EXPECT(!uma_tray::CanShow(false));
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_CONSOLE_CONNECT, 0);
  EXPECT(uma_tray::CanShow(false));
  SendMessageW(w, WM_CLOSE, 0, 0);
  EXPECT(IsWindow(w) && !IsWindowVisible(w) && uma_tray::hidden);
  EXPECT(uma_tray::State() == 2);
  const int before = cleared;
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_SESSION_LOCK, 0);
  EXPECT(cleared > before && uma_tray::State() == 1);
  SendMessageW(w, WM_WTSSESSION_CHANGE, WTS_SESSION_UNLOCK, 0);
  EXPECT(uma_tray::State() == 2);
  allow_alerts = false;
  EXPECT(uma_tray::State() == 1);
  allow_alerts = true;
  icon = false;
  SendMessageW(w, uma_tray::explorer_started, 0, 0);
  EXPECT(icon && uma_tray::active);
  SendMessageW(w, uma_tray::kTrayMessage, uma_tray::kIcon, WM_LBUTTONUP);
  EXPECT(!uma_tray::hidden && IsWindowVisible(w));
  SendMessageW(w, WM_CLOSE, 0, 0);
  allow_icon = false;
  SendMessageW(w, uma_tray::explorer_started, 0, 0);
  EXPECT(!uma_tray::active && !watching && !icon && IsWindowVisible(w));
  allow_icon = true;
  EXPECT(uma_tray::Start());
  uma_tray::Stop(false);
  EXPECT(!watching && !icon && uma_tray::State() == 0);
  SendMessageW(w, WM_CLOSE, 0, 0);
  EXPECT(!IsWindow(w) && !uma_tray::owner);
  std::printf("Windows tray: %d checks passed (simulated shell)\n", checks);
  return 0;
}
