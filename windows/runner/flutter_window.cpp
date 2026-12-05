#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>
#include <wincrypt.h>

#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  // Native ChenJian Security Channel (DPAPI + Screen Capture Affinity)
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.nhqme.chenjian/security",
          &flutter::StandardMethodCodec::GetInstance());

  HWND window_handle = GetHandle();
  channel->SetMethodCallHandler(
      [window_handle](
          const flutter::MethodCall<flutter::EncodableValue>& call,
          std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
              result) {
        const std::string& method = call.method_name();
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());

        if (method == "setSecureScreen") {
          bool enabled = false;
          if (args) {
            auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end() && std::holds_alternative<bool>(it->second)) {
              enabled = std::get<bool>(it->second);
            }
          }
          SetWindowDisplayAffinity(
              window_handle,
              enabled ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE);
          result->Success(flutter::EncodableValue(true));
          return;
        }

        if (method == "sealBytes") {
          if (!args) {
            result->Error("INVALID_ARGS", "Missing arguments");
            return;
          }
          auto it = args->find(flutter::EncodableValue("data"));
          if (it == args->end() ||
              !std::holds_alternative<std::vector<uint8_t>>(it->second)) {
            result->Error("INVALID_ARGS", "Missing byte vector");
            return;
          }
          const auto& plain = std::get<std::vector<uint8_t>>(it->second);
          DATA_BLOB in_blob{};
          in_blob.pbData = const_cast<BYTE*>(plain.data());
          in_blob.cbData = static_cast<DWORD>(plain.size());
          DATA_BLOB out_blob{};

          if (!CryptProtectData(&in_blob, L"ChenJianSecret", nullptr, nullptr,
                                nullptr, CRYPTPROTECT_UI_FORBIDDEN,
                                &out_blob)) {
            result->Error("DPAPI_SEAL_FAILED", "CryptProtectData failed");
            return;
          }
          std::vector<uint8_t> encrypted(
              out_blob.pbData, out_blob.pbData + out_blob.cbData);
          LocalFree(out_blob.pbData);
          result->Success(flutter::EncodableValue(encrypted));
          return;
        }

        if (method == "unsealBytes") {
          if (!args) {
            result->Error("INVALID_ARGS", "Missing arguments");
            return;
          }
          auto it = args->find(flutter::EncodableValue("data"));
          if (it == args->end() ||
              !std::holds_alternative<std::vector<uint8_t>>(it->second)) {
            result->Error("INVALID_ARGS", "Missing byte vector");
            return;
          }
          const auto& enc = std::get<std::vector<uint8_t>>(it->second);
          DATA_BLOB in_blob{};
          in_blob.pbData = const_cast<BYTE*>(enc.data());
          in_blob.cbData = static_cast<DWORD>(enc.size());
          DATA_BLOB out_blob{};

          if (!CryptUnprotectData(&in_blob, nullptr, nullptr, nullptr, nullptr,
                                  CRYPTPROTECT_UI_FORBIDDEN, &out_blob)) {
            result->Error("DPAPI_UNSEAL_FAILED", "CryptUnprotectData failed");
            return;
          }
          std::vector<uint8_t> plain(
              out_blob.pbData, out_blob.pbData + out_blob.cbData);
          SecureZeroMemory(out_blob.pbData, out_blob.cbData);
          LocalFree(out_blob.pbData);
          result->Success(flutter::EncodableValue(plain));
          return;
        }

        result->NotImplemented();
      });

  // Keep channel alive for the lifetime of the window
  static auto retained_channel = std::move(channel);

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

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
