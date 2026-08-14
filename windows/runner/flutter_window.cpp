#include "flutter_window.h"

#include <optional>
#include <cmath>
#include <windows.h>
#include <mmsystem.h>
#include <timeapi.h>
#include <iostream>
#include <thread>
#include <psapi.h>

#pragma comment(lib, "psapi.lib")
#pragma comment(lib, "winmm.lib")

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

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

  // Pre-generate audio buffers in memory
  navigate_sound_ = GenerateNavigateSound();
  select_sound_ = GenerateSelectSound();
  back_sound_ = GenerateBackSound();
  std::cout << "[C++] Sound buffers initialized. Sizes: navigate=" << navigate_sound_.size()
            << ", select=" << select_sound_.size() << ", back=" << back_sound_.size() << std::endl;

  // Initialize the audio mixing system
  audio_system_.Initialize();

  window_channel_ = std::make_unique<flutter::MethodChannel<>>(
      flutter_controller_->engine()->messenger(),
      "com.nebula.launcher/window",
      &flutter::StandardMethodCodec::GetInstance());

  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<>& call,
             std::unique_ptr<flutter::MethodResult<>> result) {
        if (call.method_name() == "setFullscreen") {
          const auto* arguments = std::get_if<bool>(call.arguments());
          if (arguments) {
            bool fullscreen = *arguments;
            this->SetFullscreen(fullscreen);
            result->Success();
          } else {
            result->Error("BAD_ARGS", "Expected a boolean argument.");
          }
        } else if (call.method_name() == "playSound") {
          const auto* arguments = std::get_if<std::string>(call.arguments());
          if (arguments) {
            this->PlaySystemSound(*arguments);
            result->Success();
          } else {
            result->Error("BAD_ARGS", "Expected a string argument.");
          }
        } else if (call.method_name() == "minimize") {
          HWND hwnd = this->GetHandle();
          if (hwnd) {
            ShowWindow(hwnd, SW_MINIMIZE);
            // Push active physical memory of the process to the standby or page file list
            EmptyWorkingSet(GetCurrentProcess());
          }
          result->Success();
        } else if (call.method_name() == "restore") {
          HWND hwnd = this->GetHandle();
          if (hwnd) {
            ShowWindow(hwnd, SW_RESTORE);
            SetForegroundWindow(hwnd);
          }
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  // -----------------------------------------------------------------------
  // 100 Hz frame-rate pacemaker
  // -----------------------------------------------------------------------
  // Flutter on Windows presents at the monitor's native VSync rate by default.
  // On 144/165/240 Hz monitors this burns CPU/GPU keeping scratch buffers hot
  // even on a mostly-static UI.  We install a high-resolution multimedia timer
  // at 10 ms (100 Hz) which calls ForceRedraw().  DWM's own VSync will then
  // gate actual on-screen presentation to ≤100 Hz while the engine's render
  // budget stays bounded — effectively locking the visible frame rate to 100.
  //
  // timeBeginPeriod(1) raises the system timer resolution to 1 ms for the
  // lifetime of this process so the 10 ms multimedia timer fires accurately.
  timeBeginPeriod(1);
  pacemaker_id_ = timeSetEvent(
      10,   // 10 ms interval = 100 Hz ceiling
      1,    // 1 ms resolution
      [](UINT, UINT, DWORD_PTR dwUser, DWORD_PTR, DWORD_PTR) {
        auto* win = reinterpret_cast<FlutterWindow*>(dwUser);
        if (win && win->flutter_controller_) {
          win->flutter_controller_->ForceRedraw();
        }
      },
      reinterpret_cast<DWORD_PTR>(this),
      TIME_PERIODIC | TIME_CALLBACK_FUNCTION);

  return true;
}

void FlutterWindow::OnDestroy() {
  // Stop the 100 Hz pacemaker timer before tearing down the engine.
  if (pacemaker_id_ != 0) {
    timeKillEvent(pacemaker_id_);
    pacemaker_id_ = 0;
    timeEndPeriod(1);
  }

  audio_system_.Shutdown();

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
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
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

std::vector<char> FlutterWindow::GenerateNavigateSound() {
  uint32_t sampleRate = 44100;
  double duration = 0.04; // 40 ms
  uint32_t numSamples = static_cast<uint32_t>(std::round(sampleRate * duration));
  uint32_t dataSize = numSamples * sizeof(int16_t);

  WavHeader header{};
  header.chunkSize = 36 + dataSize;
  header.subchunk2Size = dataSize;

  std::vector<char> buffer(sizeof(WavHeader) + dataSize);
  std::memcpy(buffer.data(), &header, sizeof(WavHeader));

  int16_t* samples = reinterpret_cast<int16_t*>(buffer.data() + sizeof(WavHeader));
  for (uint32_t i = 0; i < numSamples; ++i) {
    double t = static_cast<double>(i) / sampleRate;
    double envelope = std::exp(-150.0 * t); // Decays faster
    double signal = std::sin(2.0 * 3.14159265 * 800.0 * t) * envelope;
    
    double val = signal * 14000.0;
    if (val > 32767.0) val = 32767.0;
    if (val < -32768.0) val = -32768.0;
    
    samples[i] = static_cast<int16_t>(val);
  }
  return buffer;
}

std::vector<char> FlutterWindow::GenerateSilenceSound() {
  uint32_t sampleRate = 44100;
  double duration = 0.001; // 1 ms
  uint32_t numSamples = static_cast<uint32_t>(std::round(sampleRate * duration));
  uint32_t dataSize = numSamples * sizeof(int16_t);

  WavHeader header{};
  header.chunkSize = 36 + dataSize;
  header.subchunk2Size = dataSize;

  std::vector<char> buffer(sizeof(WavHeader) + dataSize, 0);
  std::memcpy(buffer.data(), &header, sizeof(WavHeader));
  return buffer;
}

void FlutterWindow::PlaySystemSound(const std::string& name) {
  const std::vector<char>* sound_buffer = nullptr;
  if (name == "navigate") {
    sound_buffer = &navigate_sound_;
  } else if (name == "select") {
    sound_buffer = &select_sound_;
  } else if (name == "back") {
    sound_buffer = &back_sound_;
  }

  if (sound_buffer && !sound_buffer->empty()) {
    audio_system_.Play(*sound_buffer);
  }
}

std::vector<char> FlutterWindow::GenerateSelectSound() {
  uint32_t sampleRate = 44100;
  double duration = 0.05; // 50 ms
  uint32_t numSamples = static_cast<uint32_t>(std::round(sampleRate * duration));
  uint32_t dataSize = numSamples * sizeof(int16_t);

  WavHeader header{};
  header.chunkSize = 36 + dataSize;
  header.subchunk2Size = dataSize;

  std::vector<char> buffer(sizeof(WavHeader) + dataSize);
  std::memcpy(buffer.data(), &header, sizeof(WavHeader));

  int16_t* samples = reinterpret_cast<int16_t*>(buffer.data() + sizeof(WavHeader));
  for (uint32_t i = 0; i < numSamples; ++i) {
    double t = static_cast<double>(i) / sampleRate;
    double envelope = std::exp(-130.0 * t); // Snappy decay
    double signal = std::sin(2.0 * 3.14159265 * 1000.0 * t) * envelope;
    
    double val = signal * 15000.0;
    if (val > 32767.0) val = 32767.0;
    if (val < -32768.0) val = -32768.0;
    
    samples[i] = static_cast<int16_t>(val);
  }
  return buffer;
}

std::vector<char> FlutterWindow::GenerateBackSound() {
  uint32_t sampleRate = 44100;
  double duration = 0.06; // 60 ms
  uint32_t numSamples = static_cast<uint32_t>(std::round(sampleRate * duration));
  uint32_t dataSize = numSamples * sizeof(int16_t);

  WavHeader header{};
  header.chunkSize = 36 + dataSize;
  header.subchunk2Size = dataSize;

  std::vector<char> buffer(sizeof(WavHeader) + dataSize);
  std::memcpy(buffer.data(), &header, sizeof(WavHeader));

  int16_t* samples = reinterpret_cast<int16_t*>(buffer.data() + sizeof(WavHeader));
  for (uint32_t i = 0; i < numSamples; ++i) {
    double t = static_cast<double>(i) / sampleRate;
    double envelope = std::exp(-110.0 * t); // Snappy decay
    double signal = std::sin(2.0 * 3.14159265 * 600.0 * t) * envelope;
    
    double val = signal * 14000.0;
    if (val > 32767.0) val = 32767.0;
    if (val < -32768.0) val = -32768.0;
    
    samples[i] = static_cast<int16_t>(val);
  }
  return buffer;
}
