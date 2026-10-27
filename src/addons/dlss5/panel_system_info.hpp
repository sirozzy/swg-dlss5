/*
 * Copyright (C) 2026 Prock (SWG Restoration fan)
 * SPDX-License-Identifier: MIT
 */

// What the simple panel's PC & GAME section shows: the hardware, Windows and
// the versions in play, read once, and the live load, temperature and memory,
// read at most once a second and only while the panel is open.  GPU figures
// come from NVML (nvml.dll, part of every NVIDIA driver), loaded on first
// use; without it those rows say "not available".
//
// Included by simple_panel.hpp INSIDE namespace internal.

#pragma once

namespace panel_info {

// NVML's C API, as far as the panel uses it (nvml.h: nvmlReturn_t 0 is
// NVML_SUCCESS; sensor 0 is NVML_TEMPERATURE_GPU, clock 0 NVML_CLOCK_GRAPHICS).
using NvmlDevice = void*;
struct NvmlUtilization {
  unsigned int gpu;
  unsigned int memory;
};
struct NvmlMemory {
  unsigned long long total;
  unsigned long long free;
  unsigned long long used;
};
struct Nvml {
  int (*init)() = nullptr;
  int (*device_by_index)(unsigned int, NvmlDevice*) = nullptr;
  int (*device_name)(NvmlDevice, char*, unsigned int) = nullptr;
  int (*driver_version)(char*, unsigned int) = nullptr;
  int (*temperature)(NvmlDevice, int, unsigned int*) = nullptr;
  int (*utilization)(NvmlDevice, NvmlUtilization*) = nullptr;
  int (*power)(NvmlDevice, unsigned int*) = nullptr;
  int (*memory)(NvmlDevice, NvmlMemory*) = nullptr;
  int (*clock)(NvmlDevice, int, unsigned int*) = nullptr;
  NvmlDevice device = nullptr;
};
inline Nvml nvml;

inline bool LoadNvml() {
  const HMODULE module = LoadLibraryExW(L"nvml.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
  if (module == nullptr) return false;
  const auto bind = [module](auto* function, const char* name) {
    *function = reinterpret_cast<std::remove_reference_t<decltype(*function)>>(GetProcAddress(module, name));
    return *function != nullptr;
  };
  const bool bound = bind(&nvml.init, "nvmlInit_v2") && bind(&nvml.device_by_index, "nvmlDeviceGetHandleByIndex_v2")
                     && bind(&nvml.device_name, "nvmlDeviceGetName")
                     && bind(&nvml.driver_version, "nvmlSystemGetDriverVersion")
                     && bind(&nvml.temperature, "nvmlDeviceGetTemperature")
                     && bind(&nvml.utilization, "nvmlDeviceGetUtilizationRates")
                     && bind(&nvml.power, "nvmlDeviceGetPowerUsage") && bind(&nvml.memory, "nvmlDeviceGetMemoryInfo")
                     && bind(&nvml.clock, "nvmlDeviceGetClockInfo");
  if (!bound || nvml.init() != 0 || nvml.device_by_index(0, &nvml.device) != 0) {
    nvml.device = nullptr;
    return false;
  }
  return true;
}

inline std::string Utf8(const wchar_t* text) {
  const int size = WideCharToMultiByte(CP_UTF8, 0, text, -1, nullptr, 0, nullptr, nullptr);
  if (size <= 1) return {};
  std::string result(static_cast<size_t>(size - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, text, -1, result.data(), size, nullptr, nullptr);
  return result;
}

inline std::string RegistryString(const wchar_t* key, const wchar_t* value) {
  wchar_t buffer[256] = {};
  DWORD size = sizeof(buffer);
  if (RegGetValueW(HKEY_LOCAL_MACHINE, key, value, RRF_RT_REG_SZ, nullptr, buffer, &size) != ERROR_SUCCESS) return {};
  return Utf8(buffer);
}

// "a.b.c.d" from a loaded module's version resource, or empty.
inline std::string ModuleVersion(HMODULE module) {
  wchar_t path[MAX_PATH] = {};
  if (module == nullptr || GetModuleFileNameW(module, path, MAX_PATH) == 0) return {};
  DWORD ignored = 0;
  const DWORD size = GetFileVersionInfoSizeW(path, &ignored);
  if (size == 0) return {};
  std::vector<BYTE> data(size);
  VS_FIXEDFILEINFO* info = nullptr;
  UINT length = 0;
  if (!GetFileVersionInfoW(path, 0, size, data.data())
      || !VerQueryValueW(data.data(), L"\\", reinterpret_cast<void**>(&info), &length) || info == nullptr) {
    return {};
  }
  char text[48];
  std::snprintf(text, sizeof(text), "%u.%u.%u.%u", HIWORD(info->dwFileVersionMS), LOWORD(info->dwFileVersionMS),
                HIWORD(info->dwFileVersionLS), LOWORD(info->dwFileVersionLS));
  return text;
}

struct Static {
  std::string gpu = "not available";
  std::string driver = "not available";
  std::string cpu = "unknown";
  uint32_t cores = 0;
  uint32_t threads = 0;
  double ram_gb = 0.0;
  std::string windows = "Windows";
  std::string dlss = "not loaded";
  std::string reshade = "unknown";
};
inline Static fixed;
inline bool fixed_read = false;

inline void ReadStatic() {
  fixed_read = true;
  if (LoadNvml()) {
    char text[96] = {};
    if (nvml.device_name(nvml.device, text, sizeof(text)) == 0) fixed.gpu = text;
    if (nvml.driver_version(text, sizeof(text)) == 0) fixed.driver = text;
  }

  fixed.cpu = RegistryString(L"HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0", L"ProcessorNameString");
  while (!fixed.cpu.empty() && fixed.cpu.back() == ' ') fixed.cpu.pop_back();
  DWORD length = 0;
  GetLogicalProcessorInformationEx(RelationProcessorCore, nullptr, &length);
  std::vector<char> cores(length);
  if (length != 0
      && GetLogicalProcessorInformationEx(
          RelationProcessorCore, reinterpret_cast<PSYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX>(cores.data()), &length)) {
    for (DWORD offset = 0; offset < length;) {
      offset += reinterpret_cast<PSYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX>(cores.data() + offset)->Size;
      ++fixed.cores;
    }
  }
  fixed.threads = GetActiveProcessorCount(ALL_PROCESSOR_GROUPS);
  MEMORYSTATUSEX memory{.dwLength = sizeof(MEMORYSTATUSEX)};
  if (GlobalMemoryStatusEx(&memory)) fixed.ram_gb = static_cast<double>(memory.ullTotalPhys) / (1ull << 30);

  // ProductName still says "Windows 10" on Windows 11; build 22000 is 11.
  constexpr const wchar_t* kCurrentVersion = L"SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion";
  std::string product = RegistryString(kCurrentVersion, L"ProductName");
  const std::string build = RegistryString(kCurrentVersion, L"CurrentBuildNumber");
  if (std::atoi(build.c_str()) >= 22000) {
    if (const size_t at = product.find("Windows 10"); at != std::string::npos) product.replace(at, 10, "Windows 11");
  }
  fixed.windows = product + " " + RegistryString(kCurrentVersion, L"DisplayVersion") + " (build " + build + ")";

  if (std::string dlss = ModuleVersion(GetModuleHandleW(L"nvngx_dlss.dll")); !dlss.empty()) fixed.dlss = dlss;
  if (std::string version = ModuleVersion(reshade::internal::get_reshade_module_handle()); !version.empty()) {
    fixed.reshade = version;
  }
}

struct Live {
  int gpu_temperature = -1;
  int gpu_load = -1;
  int gpu_clock = -1;
  float gpu_watts = -1.f;
  double vram_used_gb = -1.0;
  double vram_total_gb = -1.0;
  float cpu_load = -1.f;
  double ram_used_gb = -1.0;
  double game_gb = -1.0;
};
inline Live live;
inline double live_read_at = -10.0;

// At most once a second: NVML and the system counters are cheap, but not
// free, and the panel draws every frame.
inline void ReadLive(double now) {
  if (now - live_read_at < 1.0) return;
  live_read_at = now;
  if (nvml.device != nullptr) {
    unsigned int value = 0;
    live.gpu_temperature = (nvml.temperature(nvml.device, 0, &value) == 0 ? static_cast<int>(value) : -1);
    live.gpu_clock = (nvml.clock(nvml.device, 0, &value) == 0 ? static_cast<int>(value) : -1);
    live.gpu_watts = (nvml.power(nvml.device, &value) == 0 ? static_cast<float>(value) / 1000.f : -1.f);
    NvmlUtilization utilization{};
    live.gpu_load = (nvml.utilization(nvml.device, &utilization) == 0 ? static_cast<int>(utilization.gpu) : -1);
    NvmlMemory memory{};
    if (nvml.memory(nvml.device, &memory) == 0) {
      live.vram_used_gb = static_cast<double>(memory.used) / (1ull << 30);
      live.vram_total_gb = static_cast<double>(memory.total) / (1ull << 30);
    }
  }

  static ULONGLONG last_idle = 0;
  static ULONGLONG last_total = 0;
  FILETIME idle_time{};
  FILETIME kernel_time{};
  FILETIME user_time{};
  if (GetSystemTimes(&idle_time, &kernel_time, &user_time)) {
    const auto ticks = [](const FILETIME& time) {
      return (static_cast<ULONGLONG>(time.dwHighDateTime) << 32) | time.dwLowDateTime;
    };
    const ULONGLONG idle = ticks(idle_time);
    // Kernel time includes the idle time.
    const ULONGLONG total = ticks(kernel_time) + ticks(user_time);
    if (last_total != 0 && total > last_total) {
      live.cpu_load = static_cast<float>(
          100.0 * (1.0 - static_cast<double>(idle - last_idle) / static_cast<double>(total - last_total)));
    }
    last_idle = idle;
    last_total = total;
  }

  MEMORYSTATUSEX memory{.dwLength = sizeof(MEMORYSTATUSEX)};
  if (GlobalMemoryStatusEx(&memory)) {
    live.ram_used_gb = static_cast<double>(memory.ullTotalPhys - memory.ullAvailPhys) / (1ull << 30);
  }
  PROCESS_MEMORY_COUNTERS counters{};
  if (GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof(counters))) {
    live.game_gb = static_cast<double>(counters.WorkingSetSize) / (1ull << 30);
  }
}

}  // namespace panel_info
