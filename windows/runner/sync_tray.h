#pragma once
#include <windows.h>
#include <shellapi.h>
#include "resource.h"

// One UI engine continues to own SQLite and the signed session while hidden.
class SyncTray {
 public:
  static constexpr UINT kRestore = WM_APP + 143;
  bool Handle(HWND hwnd, UINT message, LPARAM action) {
    static const UINT taskbar = RegisterWindowMessageW(L"TaskbarCreated");
    if (message == WM_CLOSE && !quitting_) {
      if (Add(hwnd)) {
        ShowWindow(hwnd, SW_HIDE);
        return true;
      }
      // Never leave an inaccessible window if Explorer is unavailable.
      ShowWindow(hwnd, SW_MINIMIZE);
      return true;
    }
    if (message == kRestore) {
      Restore(hwnd);
      return true;
    }
    if (taskbar && message == taskbar && added_) {
      added_ = false;
      if (!Add(hwnd)) Restore(hwnd);
      return true;
    }
    if (message == WM_DESTROY) Remove();
    if (message != kCallback) return false;
    if (action == WM_LBUTTONUP) Restore(hwnd);
    if (action == WM_RBUTTONUP) {
      POINT pt{};
      GetCursorPos(&pt);
      HMENU menu = CreatePopupMenu();
      if (!menu) return true;
      AppendMenuW(menu, MF_STRING, 1, L"Open KALLAH POS");
      AppendMenuW(menu, MF_STRING, 2, L"Quit and stop background sync");
      SetForegroundWindow(hwnd);
      const int command = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON,
                                        pt.x, pt.y, 0, hwnd, nullptr);
      DestroyMenu(menu);
      PostMessageW(hwnd, WM_NULL, 0, 0);
      if (command == 1) Restore(hwnd);
      if (command == 2) {
        quitting_ = true;
        Remove();
        PostMessageW(hwnd, WM_CLOSE, 0, 0);
      }
    }
    return true;
  }

 private:
  static constexpr UINT kCallback = WM_APP + 144;
  NOTIFYICONDATAW icon_{};
  bool added_ = false;
  bool quitting_ = false;
  void Remove() {
    if (added_) Shell_NotifyIconW(NIM_DELETE, &icon_);
    added_ = false;
  }
  void Restore(HWND hwnd) {
    Remove();
    ShowWindow(hwnd, IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
    SetForegroundWindow(hwnd);
  }
  bool Add(HWND hwnd) {
    if (added_) return true;
    icon_.cbSize = sizeof(icon_);
    icon_.hWnd = hwnd;
    icon_.uID = 1;
    icon_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
    icon_.uCallbackMessage = kCallback;
    icon_.hIcon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
    wcscpy_s(icon_.szTip, L"" KALLAH_PRODUCT_NAME L" - Background sync");
    added_ = Shell_NotifyIconW(NIM_ADD, &icon_) != FALSE;
    return added_;
  }
};
