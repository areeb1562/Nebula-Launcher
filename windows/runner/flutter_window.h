#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <vector>
#include <string>

#include "win32_window.h"
#include "audio_system.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  // Called by the 100 Hz pacemaker timer to request a new frame from the engine.
  void ForceEngineRedraw() {
    if (flutter_controller_) {
      flutter_controller_->ForceRedraw();
    }
  }

  // Public helper to request engine redraw.
  void ForceRedraw() {
    ForceEngineRedraw();
  }

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Method channel for window management.
  std::unique_ptr<flutter::MethodChannel<>> window_channel_;

  // 100 Hz frame-rate pacemaker timer handle.
  MMRESULT pacemaker_id_ = 0;

#pragma pack(push, 1)
  struct WavHeader {
    char chunkId[4] = {'R', 'I', 'F', 'F'};
    uint32_t chunkSize;
    char format[4] = {'W', 'A', 'V', 'E'};
    char subchunk1Id[4] = {'f', 'm', 't', ' '};
    uint32_t subchunk1Size = 16;
    uint16_t audioFormat = 1; // PCM
    uint16_t numChannels = 1; // Mono
    uint32_t sampleRate = 44100;
    uint32_t byteRate = 44100 * 2; // sampleRate * numChannels * bitsPerSample/8
    uint16_t blockAlign = 2; // numChannels * bitsPerSample/8
    uint16_t bitsPerSample = 16;
    char subchunk2Id[4] = {'d', 'a', 't', 'a'};
    uint32_t subchunk2Size;
  };
#pragma pack(pop)

  // Cached synthesized audio buffers
  std::vector<char> navigate_sound_;
  std::vector<char> select_sound_;
  std::vector<char> back_sound_;

  // Sound generator methods
  std::vector<char> GenerateNavigateSound();
  std::vector<char> GenerateSelectSound();
  std::vector<char> GenerateBackSound();
  std::vector<char> GenerateSilenceSound();

  // Playback helper
  void PlaySystemSound(const std::string& name);

  // Dynamic mixing audio system
  AudioSystem audio_system_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
