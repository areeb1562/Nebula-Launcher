#include "flutter_window.h"

#include <optional>
#include <cmath>
#include <windows.h>
#include <mmsystem.h>
#include <iostream>
#include <thread>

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

  // Pre-warm the Win32 audio subsystem with a tiny silent sound
  std::vector<char> silence = GenerateSilenceSound();
  PlaySoundA(reinterpret_cast<LPCSTR>(silence.data()), NULL, SND_MEMORY | SND_NODEFAULT);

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

  return true;
}

void FlutterWindow::OnDestroy() {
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
    double envelope = std::exp(-120.0 * t);
    double signal = std::sin(2.0 * 3.14159265 * 850.0 * t) * envelope;
    samples[i] = static_cast<int16_t>(signal * 14000.0);
  }
  return buffer;
}

std::vector<char> FlutterWindow::GenerateSelectSound() {
  uint32_t sampleRate = 44100;
  double duration = 0.35; // 350 ms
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
    double envelope = std::exp(-12.0 * t);
    // PlayStation dual-tone warm chime (C5 + E5 + G5 major chord)
    double s1 = std::sin(2.0 * 3.14159265 * 523.25 * t);
    double s2 = std::sin(2.0 * 3.14159265 * 659.25 * t);
    double s3 = std::sin(2.0 * 3.14159265 * 783.99 * t);
    double signal = (s1 + 0.6 * s2 + 0.4 * s3) / 2.0 * envelope;
    samples[i] = static_cast<int16_t>(signal * 22000.0);
  }
  return buffer;
}

std::vector<char> FlutterWindow::GenerateBackSound() {
  uint32_t sampleRate = 44100;
  double duration = 0.18; // 180 ms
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
    double envelope = std::exp(-18.0 * t);
    double signal = std::sin(2.0 * 3.14159265 * 380.0 * t) * envelope;
    samples[i] = static_cast<int16_t>(signal * 18000.0);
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
    std::vector<char> sound_data = *sound_buffer;
    std::thread([sound_data]() {
      PlaySoundA(reinterpret_cast<LPCSTR>(sound_data.data()), NULL, SND_MEMORY | SND_NODEFAULT);
    }).detach();
  }
}
