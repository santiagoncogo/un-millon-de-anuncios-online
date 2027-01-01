#ifndef UMA_SESSION_TRAY_H_
#define UMA_SESSION_TRAY_H_

#include <windows.h>
#include <commctrl.h>
#include <shellapi.h>
#include <shlobj.h>
#include <wtsapi32.h>

#pragma comment(lib, "Comctl32.lib")
#pragma comment(lib, "Shell32.lib")
#pragma comment(lib, "Wtsapi32.lib")

// Session only. No autostart, saved identity, message history or background service.
namespace uma_tray {
inline HWND owner = nullptr;
inline void (*clear_notice)() = nullptr;
inline bool active = false;
inline bool hidden = false;
inline bool session_locked = false;
inline bool disconnected = false;
inline UINT explorer_started = 0;
constexpr UINT kTrayMessage = WM_APP + 0x3A0;
constexpr UINT_PTR kSubclass = 0x554D4101;
constexpr UINT kIcon = 0x554D;

inline void Clear() {
  if (clear_notice) clear_notice();
}

inline bool Icon(DWORD op) {
  NOTIFYICONDATAW data{};
  data.cbSize = static_cast<DWORD>(sizeof(data));
  data.hWnd = owner;
  data.uID = kIcon;
  if (op != NIM_DELETE) {
    data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
    data.uCallbackMessage = kTrayMessage;
    data.hIcon = reinterpret_cast<HICON>(GetClassLongPtrW(owner, GCLP_HICON));
    if (!data.hIcon) data.hIcon = LoadIconW(nullptr, IDI_APPLICATION);
    wcscpy_s(data.szTip, L"UMA \u00B7 Avisos activos. Clic derecho para salir.");
  }
  return Shell_NotifyIconW(op, &data) != FALSE;
}

inline void Restore() {
  if (!owner) return;
  hidden = false;
  Clear();
  ShowWindow(owner, SW_RESTORE);
  SetForegroundWindow(owner);
}

inline void Stop(bool recover = true) {
  if (!active) return;
  active = false;
  Icon(NIM_DELETE);
  WTSUnRegisterSessionNotification(owner);
  Clear();
  // If consent expires while hidden, keep the task accessible but minimized.
  if (hidden && recover && IsWindow(owner)) ShowWindow(owner, SW_SHOWMINNOACTIVE);
  hidden = false;
}

inline bool Start() {
  if (!owner || !IsWindow(owner)) return false;
  if (active) return true;
  if (!WTSRegisterSessionNotification(owner, NOTIFY_FOR_THIS_SESSION)) return false;
  if (!Icon(NIM_ADD)) {
    WTSUnRegisterSessionNotification(owner);
    return false;
  }
  session_locked = false;
  disconnected = false;
  active = true;
  return true;
}

inline bool Allowed() {
  if (!active || session_locked || disconnected) return false;
  QUERY_USER_NOTIFICATION_STATE state = QUNS_NOT_PRESENT;
  return SUCCEEDED(SHQueryUserNotificationState(&state)) &&
         state == QUNS_ACCEPTS_NOTIFICATIONS;
}

inline int State() {
  if (!active) return 0;
  const auto focus = GetForegroundWindow();
  const bool elsewhere = hidden || IsIconic(owner) ||
      (focus != owner && (!focus || GetAncestor(focus, GA_ROOTOWNER) != owner));
  return elsewhere && Allowed() ? 2 : 1;
}

// A lock event can arrive before Windows changes the foreground window.
// Connecting the session does not by itself unlock it.
inline bool CanShow(bool background) {
  if (active && (session_locked || disconnected)) return false;
  return !background || State() == 2;
}

inline void Menu() {
  POINT pt{};
  if (!GetCursorPos(&pt)) return;
  const auto menu = CreatePopupMenu();
  if (!menu) return;
  AppendMenuW(menu, MF_STRING, 1, L"Abrir UMA");
  AppendMenuW(menu, MF_STRING, 2, L"Salir y detener los avisos");
  SetForegroundWindow(owner);
  const auto action = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY |
      TPM_RIGHTBUTTON, pt.x, pt.y, 0, owner, nullptr);
  DestroyMenu(menu);
  if (!active) return;
  PostMessageW(owner, WM_NULL, 0, 0);
  if (action == 1) Restore();
  if (action == 2) {
    Stop(false);
    PostMessageW(owner, WM_CLOSE, 0, 0);
  }
}

inline LRESULT CALLBACK Proc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp,
                             UINT_PTR id, DWORD_PTR) {
  if (msg == WM_NCDESTROY) {
    Stop(false);
    Clear();
    RemoveWindowSubclass(hwnd, Proc, id);
    owner = nullptr;
    clear_notice = nullptr;
  } else if (active) {
    if (msg == WM_CLOSE) {
      // Do not hide the last accessible window if Explorer has lost the icon.
      if (Icon(NIM_MODIFY) || Icon(NIM_ADD)) {
        Clear();
        hidden = true;
        ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      Stop(false);
    } else if (msg == kTrayMessage && wp == kIcon) {
      if (lp == WM_LBUTTONUP) Restore();
      if (lp == WM_RBUTTONUP || lp == WM_CONTEXTMENU) Menu();
      return 0;
    } else if (msg == WM_WTSSESSION_CHANGE) {
      if (wp == WTS_SESSION_LOCK || wp == WTS_CONSOLE_DISCONNECT ||
          wp == WTS_REMOTE_DISCONNECT || wp == WTS_SESSION_LOGOFF) {
        if (wp == WTS_SESSION_LOCK || wp == WTS_SESSION_LOGOFF) {
          session_locked = true;
        } else {
          disconnected = true;
        }
        Clear();
      } else if (wp == WTS_SESSION_UNLOCK) {
        session_locked = false;
      } else if (wp == WTS_CONSOLE_CONNECT || wp == WTS_REMOTE_CONNECT) {
        disconnected = false;
      }
    } else if (msg == WM_ENDSESSION && wp) {
      Stop(false);
    } else if (msg == explorer_started) {
      if (!Icon(NIM_ADD) && !Icon(NIM_MODIFY)) Stop();
    }
  }
  return DefSubclassProc(hwnd, msg, wp, lp);
}

inline bool Install(HWND hwnd, void (*clear)()) {
  if (!hwnd || owner) return false;
  explorer_started = RegisterWindowMessageW(L"TaskbarCreated");
  if (!explorer_started || !SetWindowSubclass(hwnd, Proc, kSubclass, 0)) return false;
  owner = hwnd;
  clear_notice = clear;
  return true;
}
}  // namespace uma_tray
#endif
