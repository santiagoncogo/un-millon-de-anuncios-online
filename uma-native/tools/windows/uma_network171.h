#ifndef UMA_NETWORK171_H_
#define UMA_NETWORK171_H_
#include <windows.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <netlistmgr.h>
#include <wrl/client.h>
#include <memory>
#include <string>

// Windows NCSI hints are advisory. The UMA HTTPS probe is authoritative.
// connectivity_plus reports the transport; never infer Wi-Fi from reachability.
namespace uma_network171 {
using Value = flutter::EncodableValue;
inline Value Read() {
  flutter::EncodableMap fields;
  fields[Value("transport")] = Value("unknown");
  fields[Value("internet")] = Value();
  Microsoft::WRL::ComPtr<INetworkListManager> manager;
  const auto hr = CoCreateInstance(__uuidof(NetworkListManager), nullptr, CLSCTX_ALL,
                                  IID_PPV_ARGS(manager.GetAddressOf()));
  if (SUCCEEDED(hr) && manager) {
    NLM_CONNECTIVITY status = NLM_CONNECTIVITY_DISCONNECTED;
    if (SUCCEEDED(manager->GetConnectivity(&status))) {
      if (status == NLM_CONNECTIVITY_DISCONNECTED) fields[Value("transport")] = Value("none");
      fields[Value("internet")] = Value((status & (NLM_CONNECTIVITY_IPV4_INTERNET |
                                                  NLM_CONNECTIVITY_IPV6_INTERNET)) != 0);
    }
  }
  return Value(fields);
}

inline void Register(flutter::BinaryMessenger* messenger) {
  flutter::MethodChannel<Value> channel(
      messenger, "uma/network171", &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([](const flutter::MethodCall<Value>& call,
      std::unique_ptr<flutter::MethodResult<Value>> result) {
    if (call.method_name() == "read") result->Success(Read());
    else result->NotImplemented();
  });
}
}  // namespace uma_network171
#endif
