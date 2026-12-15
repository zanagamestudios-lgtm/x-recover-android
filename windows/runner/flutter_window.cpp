#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::wstring WideFromUtf8(const std::string& s) {
  if (s.empty()) return std::wstring();
  int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
  std::wstring out(n, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), out.data(), n);
  return out;
}

std::string StringArg(const flutter::EncodableMap* map, const char* key) {
  if (!map) return std::string();
  auto it = map->find(flutter::EncodableValue(key));
  if (it == map->end()) return std::string();
  if (const auto* s = std::get_if<std::string>(&it->second)) return *s;
  return std::string();
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project, bool is_main)
    : project_(project), is_main_(is_main) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "xrecover/window",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleCall(call, std::move(result));
  });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::HandleCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  const std::string& name = call.method_name();
  if (name == "openLive" && is_main_) {
    OpenLiveWindow(StringArg(args, "serial"), StringArg(args, "title"), StringArg(args, "lang"));
    result->Success(flutter::EncodableValue(live_window_open_));
  } else if (name == "closeLive" && is_main_) {
    if (live_window_ && live_window_open_) live_window_->Destroy();
    result->Success();
  } else if (name == "setTopmost") {
    bool on = false;
    if (const auto* b = std::get_if<bool>(call.arguments())) on = *b;
    SetWindowPos(GetHandle(), on ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    result->Success();
  } else if (name == "setAspect") {
    auto num = [&](const char* key) -> double {
      if (!args) return 0;
      auto it = args->find(flutter::EncodableValue(key));
      if (it == args->end()) return 0;
      if (const auto* d = std::get_if<double>(&it->second)) return *d;
      if (const auto* i = std::get_if<int32_t>(&it->second)) return *i;
      return 0;
    };
    aspect_ = num("aspect");
    extra_w_ = num("extraW");
    extra_h_ = num("extraH");
    ApplyAspect();
    result->Success();
  } else if (name == "closeSelf") {
    PostMessage(GetHandle(), WM_CLOSE, 0, 0);
    result->Success();
  } else if (name == "setTitle") {
    SetWindowText(GetHandle(), WideFromUtf8(StringArg(args, "title")).c_str());
    result->Success();
  } else {
    result->NotImplemented();
  }
}

// Resizes the window so its client area matches the locked aspect ratio,
// keeping the current width.
void FlutterWindow::ApplyAspect() {
  if (aspect_ <= 0) return;
  HWND hwnd = GetHandle();
  RECT wr, cr;
  GetWindowRect(hwnd, &wr);
  GetClientRect(hwnd, &cr);
  const int fw = (wr.right - wr.left) - (cr.right - cr.left);
  const int fh = (wr.bottom - wr.top) - (cr.bottom - cr.top);
  const double s = GetDpiForWindow(hwnd) / 96.0;
  int cw = cr.right - cr.left;
  int ch = static_cast<int>((cw - extra_w_ * s) / aspect_ + extra_h_ * s);

  // Keep the whole window inside the monitor's work area.
  MONITORINFO mi = {sizeof(mi)};
  GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &mi);
  const RECT& work = mi.rcWork;
  const int max_ch = (work.bottom - work.top) - fh - static_cast<int>(16 * s);
  if (ch > max_ch) {
    ch = max_ch;
    cw = static_cast<int>((ch - extra_h_ * s) * aspect_ + extra_w_ * s);
  }
  int x = wr.left, y = wr.top;
  if (y + ch + fh > work.bottom) y = work.bottom - ch - fh;
  if (y < work.top) y = work.top;
  if (x + cw + fw > work.right) x = work.right - cw - fw;
  if (x < work.left) x = work.left;
  SetWindowPos(hwnd, nullptr, x, y, cw + fw, ch + fh, SWP_NOZORDER | SWP_NOACTIVATE);
}

void FlutterWindow::OpenLiveWindow(const std::string& serial, const std::string& title,
                                   const std::string& lang) {
  if (live_window_ && live_window_open_) {
    HWND h = live_window_->GetHandle();
    ShowWindow(h, SW_RESTORE);
    SetForegroundWindow(h);
    return;
  }
  live_window_.reset();

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint("liveWindowMain");
  project.set_dart_entrypoint_arguments({serial, title, lang});
  live_window_ = std::make_unique<FlutterWindow>(project, false);
  live_window_->SetMinSize(220, 380);
  live_window_->SetOnDestroyed([this]() {
    live_window_open_ = false;
    if (channel_) channel_->InvokeMethod("liveClosed", nullptr);
  });

  // Place it at the right edge of the main window (logical coordinates).
  RECT rc;
  GetWindowRect(GetHandle(), &rc);
  const double scale = GetDpiForWindow(GetHandle()) / 96.0;
  const int w = 420, h = 860;
  int x = static_cast<int>(rc.right / scale) - w - 24;
  int y = static_cast<int>(rc.top / scale) + 40;
  if (x < 0) x = 0;
  if (y < 0) y = 0;
  // The Dart side sets the final (Turkish) title via "setTitle".
  std::wstring wtitle = L"X Recover";
  live_window_open_ = live_window_->Create(wtitle, Win32Window::Point(x, y), Win32Window::Size(w, h));
}

void FlutterWindow::OnDestroy() {
  if (live_window_ && live_window_open_) {
    live_window_->SetOnDestroyed(nullptr);
    live_window_->Destroy();
  }
  channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
  if (on_destroyed_) on_destroyed_();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_SIZING:
      if (aspect_ > 0) {
        RECT* r = reinterpret_cast<RECT*>(lparam);
        RECT wr, cr;
        GetWindowRect(hwnd, &wr);
        GetClientRect(hwnd, &cr);
        const int fw = (wr.right - wr.left) - (cr.right - cr.left);
        const int fh = (wr.bottom - wr.top) - (cr.bottom - cr.top);
        const double s = GetDpiForWindow(hwnd) / 96.0;
        const double ew = extra_w_ * s, eh = extra_h_ * s;
        int cw = (r->right - r->left) - fw;
        int ch = (r->bottom - r->top) - fh;
        const int min_cw = static_cast<int>(220 * s);
        if (cw < min_cw) cw = min_cw;
        if (wparam == WMSZ_TOP || wparam == WMSZ_BOTTOM) {
          cw = static_cast<int>((ch - eh) * aspect_ + ew);
          r->right = r->left + cw + fw;
        } else {
          ch = static_cast<int>((cw - ew) / aspect_ + eh);
          if (wparam == WMSZ_TOP || wparam == WMSZ_TOPLEFT || wparam == WMSZ_TOPRIGHT) {
            r->top = r->bottom - ch - fh;
          } else {
            r->bottom = r->top + ch + fh;
          }
        }
        return TRUE;
      }
      break;
    case WM_FONTCHANGE:
      if (flutter_controller_) flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
