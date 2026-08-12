#ifndef RUNNER_AUDIO_SYSTEM_H_
#define RUNNER_AUDIO_SYSTEM_H_

#include <windows.h>
#include <mmeapi.h>
#include <vector>
#include <thread>
#include <mutex>
#include <atomic>
#include <condition_variable>

class AudioSystem {
public:
  AudioSystem() : hWaveOut(nullptr), running(false), deviceOpen(false) {}
  ~AudioSystem() { Shutdown(); }

  bool Initialize() {
    running = true;
    mixerThread = std::thread(&AudioSystem::MixerLoop, this);
    return true;
  }

  void Shutdown() {
    if (running) {
      running = false;
      cv.notify_all();
      if (mixerThread.joinable()) {
        mixerThread.join();
      }
    }
    CloseDevice();
  }

  void Play(const std::vector<char>& wavBuffer) {
    if (wavBuffer.size() <= 44) return;
    
    const int16_t* samplesPtr = reinterpret_cast<const int16_t*>(wavBuffer.data() + 44);
    uint32_t numSamples = static_cast<uint32_t>((wavBuffer.size() - 44) / sizeof(int16_t));

    {
      std::lock_guard<std::mutex> lock(mixerMutex);
      
      bool retriggered = false;
      for (auto& s : activeSounds) {
        if (s.samples == samplesPtr) {
          s.cursor = 0;
          s.active = true;
          retriggered = true;
          break;
        }
      }

      if (!retriggered) {
        bool found = false;
        for (auto& s : activeSounds) {
          if (!s.active) {
            s.samples = samplesPtr;
            s.numSamples = numSamples;
            s.cursor = 0;
            s.active = true;
            found = true;
            break;
          }
        }
        if (!found) {
          activeSounds.push_back({samplesPtr, numSamples, 0, true});
        }
      }
    }

    // Wake up the mixer thread
    cv.notify_one();
  }

private:
  bool OpenDevice() {
    if (deviceOpen) return true;

    WAVEFORMATEX wfx;
    wfx.wFormatTag = WAVE_FORMAT_PCM;
    wfx.nChannels = 1;
    wfx.nSamplesPerSec = 44100;
    wfx.wBitsPerSample = 16;
    wfx.nBlockAlign = 2;
    wfx.nAvgBytesPerSec = 44100 * 2;
    wfx.cbSize = 0;

    MMRESULT res = waveOutOpen(&hWaveOut, WAVE_MAPPER, &wfx, 0, 0, CALLBACK_NULL);
    if (res == MMSYSERR_NOERROR) {
      deviceOpen = true;
      return true;
    }
    return false;
  }

  void CloseDevice() {
    if (deviceOpen) {
      if (hWaveOut) {
        waveOutReset(hWaveOut);
        waveOutClose(hWaveOut);
        hWaveOut = nullptr;
      }
      deviceOpen = false;
    }
  }

  void MixerLoop() {
    const int bufferSizeSamples = 882; // 20ms
    const int bufferSizeBytes = bufferSizeSamples * sizeof(int16_t);
    
    WAVEHDR headers[2];
    std::vector<int16_t> mixBuffers[2];
    mixBuffers[0].resize(bufferSizeSamples);
    mixBuffers[1].resize(bufferSizeSamples);

    int currentBufferIdx = 0;
    bool headersPrepared = false;

    while (running) {
      // Check if there are any active sounds
      bool anyActive = false;
      {
        std::lock_guard<std::mutex> lock(mixerMutex);
        for (const auto& s : activeSounds) {
          if (s.active) {
            anyActive = true;
            break;
          }
        }
      }

      if (!anyActive) {
        if (deviceOpen) {
          // Keep device open for 5 seconds of idle time to prevent waveOutOpen latency on subsequent chimes
          auto idleStart = std::chrono::steady_clock::now();
          bool gotActive = false;
          while (running) {
            std::this_thread::sleep_for(std::chrono::milliseconds(50));
            
            // Check if any sound became active
            {
              std::lock_guard<std::mutex> lock(mixerMutex);
              for (const auto& s : activeSounds) {
                if (s.active) {
                  gotActive = true;
                  break;
                }
              }
            }
            if (gotActive || !running) break;

            auto now = std::chrono::steady_clock::now();
            if (std::chrono::duration_cast<std::chrono::milliseconds>(now - idleStart).count() >= 5000) {
              break;
            }
          }

          if (gotActive && running) {
            continue; // Resume mixing immediately using the already open device
          }
        }

        // If device is open, clean up headers and close it on true idle timeout
        if (headersPrepared && hWaveOut) {
          for (int i = 0; i < 2; ++i) {
            waveOutUnprepareHeader(hWaveOut, &headers[i], sizeof(WAVEHDR));
          }
          headersPrepared = false;
        }
        CloseDevice();

        // Wait until a new sound is played or we are shutting down
        std::unique_lock<std::mutex> lock(mixerMutex);
        cv.wait(lock, [this]() {
          if (!running) return true;
          for (const auto& s : activeSounds) {
            if (s.active) return true;
          }
          return false;
        });

        if (!running) break;
        continue;
      }

      // Open device if not already open
      if (!OpenDevice()) {
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
        continue;
      }

      // Prepare headers if not already prepared
      if (!headersPrepared && hWaveOut) {
        for (int i = 0; i < 2; ++i) {
          ZeroMemory(&headers[i], sizeof(WAVEHDR));
          headers[i].lpData = reinterpret_cast<LPSTR>(mixBuffers[i].data());
          headers[i].dwBufferLength = bufferSizeBytes;
          waveOutPrepareHeader(hWaveOut, &headers[i], sizeof(WAVEHDR));
          headers[i].dwFlags |= WHDR_DONE; // Mark initially done
        }
        headersPrepared = true;
        currentBufferIdx = 0;
      }

      WAVEHDR* header = &headers[currentBufferIdx];

      // Wait for buffer to finish playing
      while (running && !(header->dwFlags & WHDR_DONE)) {
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
      }

      if (!running) break;

      // Mix samples
      int16_t* mixBuf = mixBuffers[currentBufferIdx].data();
      ZeroMemory(mixBuf, bufferSizeBytes);

      {
        std::lock_guard<std::mutex> lock(mixerMutex);
        for (auto& s : activeSounds) {
          if (!s.active) continue;

          for (int j = 0; j < bufferSizeSamples; ++j) {
            if (s.cursor >= s.numSamples) {
              s.active = false;
              break;
            }

            int32_t mixed = mixBuf[j] + s.samples[s.cursor];
            if (mixed > 32767) mixed = 32767;
            else if (mixed < -32768) mixed = -32768;

            mixBuf[j] = static_cast<int16_t>(mixed);
            s.cursor++;
          }
        }
      }

      // Write to device
      header->dwFlags &= ~WHDR_DONE;
      waveOutWrite(hWaveOut, header, sizeof(WAVEHDR));

      currentBufferIdx = 1 - currentBufferIdx;
    }

    if (headersPrepared && hWaveOut) {
      for (int i = 0; i < 2; ++i) {
        waveOutUnprepareHeader(hWaveOut, &headers[i], sizeof(WAVEHDR));
      }
    }
  }

  struct PlayingSound {
    const int16_t* samples;
    uint32_t numSamples;
    uint32_t cursor;
    bool active;
  };

  HWAVEOUT hWaveOut;
  std::thread mixerThread;
  std::mutex mixerMutex;
  std::condition_variable cv;
  std::atomic<bool> running;
  std::atomic<bool> deviceOpen;
  std::vector<PlayingSound> activeSounds;
};

#endif // RUNNER_AUDIO_SYSTEM_H_
