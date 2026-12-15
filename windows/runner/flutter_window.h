#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <functional>
#include <memory>

#include "win32_window.h"

// A top-level window hosting a Flutter view. The main window can open one
// detached "live screen" window (a second engine running `liveWindowMain`)
// through the `xrecover/window` method channel.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project, bool is_main = true);
  virtual ~FlutterWindow();

  void SetOnDestroyed(std::function<void()> callback) { on_destroyed_ = std::move(callback); }

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void HandleCall(const flutter::MethodCall<flutter::EncodableValue>& call,
                  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void OpenLiveWindow(const std::string& serial, const std::string& title, const std::string& lang);

  // The project to run.
  flutter::DartProject project_;
  bool is_main_;
  std::function<void()> on_destroyed_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;

  // Detached live screen window (main window only).
  std::unique_ptr<FlutterWindow> live_window_;
  bool live_window_open_ = false;

  // Aspect lock for the live window: client = (content * aspect) + extra.
  double aspect_ = 0;      // content width / height
  double extra_w_ = 0;     // logical px of chrome around the content (horizontal)
  double extra_h_ = 0;     // logical px of chrome around the content (vertical)
  void ApplyAspect();
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
