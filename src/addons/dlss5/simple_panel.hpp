/*
 * Copyright (C) 2026 Prock (SWG Restoration fan)
 * SPDX-License-Identifier: MIT
 */

// The simple panel (SWG edition): the add-on's own window, so players never
// need ReShade's overlay.  Ctrl+Shift+D, or Home (which would open ReShade's
// overlay), opens and closes it during gameplay.  It draws from the
// reshade_overlay pass while ReShade's own overlay is closed, blocks the
// game's input while it is open (InputProcessing's default blocks everything)
// and draws ImGui's cursor, which ReShade only does for its own overlay.
// Every control goes through the same Settings the full panel uses, so a
// change is saved and applied exactly as there.
//
// Two views share the window: Simple, for everyone, and Advanced, the
// expert controls, below it in the same scrolling body.  The panel is drawn,
// not laid out: a fixed design (design/panel-mockups.ps1, 640 wide, 15 px
// labels at ReShade's default 13 px font) scaled by the overlay's font size,
// with invisible buttons over the drawn controls.  Three skins share it.
//
// Presets cover what styles the image and how fast it runs: the Strength,
// Look, Look result, Performance and Stacking settings.  Built-in ones are in
// code; the player's own are in SWG-DLSS5-Presets.ini next to the add-on.
//
// Included by dlssnr.hpp INSIDE namespace internal, after OnOverlay.  The
// open flag and the entry points PollHotkeys, OnPresent and
// OnReshadeOpenOverlay call are declared before them.
//
// English only on purpose: the labels do not go through ui::Tr.

#pragma once

#include "panel_system_info.hpp"

// Its own config section: the add-on's section is validated key by key
// (DropIniIssue), and these are not its settings.
inline constexpr const char* kSimplePanelSection = "SWG.SimplePanel";

enum class PanelDeco : uint8_t { kGoldLine, kHologram, kClean };

struct PanelSkin {
  const char* name;
  ImVec4 window;
  ImVec4 card;
  ImVec4 control;
  ImVec4 control_hover;
  ImVec4 stroke;
  ImVec4 text;
  ImVec4 text_secondary;
  ImVec4 accent;
  ImVec4 on_accent;
  ImVec4 good;
  ImVec4 warn;
  ImVec4 bad;
  float radius;
  PanelDeco deco;
};

using ui::tokens::Hex;
inline constexpr PanelSkin kPanelSkins[] = {
    {"SWG Gold", Hex(0x0B1020, 0.94f), Hex(0x131B2D), Hex(0x1B2539), Hex(0x243049), Hex(0x2A3654),
     Hex(0xEDE7D6), Hex(0x97A1B5), Hex(0xFFE81F), Hex(0x0B1020), Hex(0x5FD06C), Hex(0xF2B33D),
     Hex(0xEB5757), 8.f, PanelDeco::kGoldLine},
    {"Hologram", Hex(0x03101A, 0.84f), Hex(0x06202E, 0.75f), Hex(0x0A2B3B, 0.8f), Hex(0x0F3A4E, 0.85f),
     Hex(0x1C6E86), Hex(0xD2F6FF), Hex(0x6CB2C5), Hex(0x3FE0FF), Hex(0x021219), Hex(0x5CF2C2),
     Hex(0xFFD166), Hex(0xFF6B6B), 2.f, PanelDeco::kHologram},
    {"Modern clean", Hex(0x14161A, 0.96f), Hex(0x1D2026), Hex(0x262A31), Hex(0x2F343C), Hex(0x30353E),
     Hex(0xE8EAED), Hex(0x9AA0A8), Hex(0x76B900), Hex(0x0D1104), Hex(0x76B900), Hex(0xF5A623),
     Hex(0xEB5757), 6.f, PanelDeco::kClean},
};

inline constexpr const char* kSimpleLooks[][2] = {
    {"Default", "Model's own look"}, {"Natural", "Soft, true to life"}, {"Cinematic", "Film-like contrast"}};
// kResolutionPresets[0..3]: Full, Quality, Balanced, Performance.
inline constexpr const char* kSimpleSpeeds[] = {"Sharpest", "Quality", "Balanced", "Fastest"};
inline constexpr const char* kSimpleSpeedTips[] = {
    "Full resolution: the sharpest result, the highest cost",
    "67 % resolution: nearly as sharp, about a third cheaper - the best trade",
    "58 % resolution: softer, only a little cheaper than Quality",
    "50 % resolution: the lowest cost, but little below Quality - each pass has a fixed cost"};

// ---- presets -------------------------------------------------------------------

// What a preset holds: every setting that shapes the picture.  The look
// groups are a built-in preset's to set (the ones it does not list go to
// their defaults).  The environment groups - where DLSS 5 runs and the
// colour fixes - keep their current value unless a preset lists them, so
// "Natural" does not move the player's hook point; Default resets them too.
// On/off, the hotkeys and the diagnostics are not part of a look.
inline constexpr SettingGroup kPresetLookGroups[] = {
    kStrengthSettings, kLookSettings, kLookResultSettings, kPerformanceSettings, kStackingSettings};
inline constexpr SettingGroup kPresetEnvironmentGroups[] = {kHookPointSettings, kFixesSettings};

template <typename Visit>
void ForEachPresetSetting(Visit&& visit) {
  for (const SettingGroup& group : kPresetLookGroups) {
    for (const Setting* setting : group) visit(*setting, false);
  }
  for (const SettingGroup& group : kPresetEnvironmentGroups) {
    for (const Setting* setting : group) visit(*setting, true);
  }
}

struct PresetValue {
  const char* key;
  float value;
};
// Prock's own tuning (SWG, RTX 4090, 2026-10), hook point included: Upscaled
// since 1.1.2 (Present through 1.1.1), where SWG draws its HUD after DLSS 5
// and Turbo runs too.
inline constexpr PresetValue kPresetProcksCinematic[] = {
    {"NRIntensity", 0.74f}, {"NRStyle", 2.f}, {"NRLocalTone", 1.13f}, {"NRSkinStructure", 1.f},
    {"NRPreset", 3.f}, {"NRDetailStability", 2.f}, {"NRUICorrection", 1.f}, {"NRResolutionScale", 0.67f},
    {"NRHookPoint", 0.f}};
// Prock's favourite (2026-10-25): his complete setup, every preset setting
// listed - Cinematic, two passes, the Upscaled hook point as above.
inline constexpr PresetValue kPresetProcksFavourite[] = {
    {"NRIntensity", 0.68f}, {"NRPreset", 3.0f}, {"NRStyle", 2.0f}, {"NRLocalTone", 1.13f},
    {"NRLocalStructure", 1.0f}, {"NRSkinStructure", 1.0f}, {"NRSkinIndependent", 1.0f}, {"NRAutoMask", 1.0f},
    {"NRUICorrection", 1.0f}, {"NRDetailStability", 0.0f}, {"NRLookMode", 0.0f}, {"NRLookStrength", 1.0f},
    {"NRLookBrighten", 1.0f}, {"NRLookDarken", 1.0f}, {"NRLookColour", 1.0f}, {"NRLookHue", 1.0f},
    {"NRLookShadows", 1.0f}, {"NRLookMidtones", 1.0f}, {"NRLookHighlights", 1.0f}, {"NRLookMaxBrighten", 0.0f},
    {"NRLookMaxDarken", 0.0f}, {"NRLookMaxColour", 0.0f}, {"NRLookTone", 1.0f}, {"NRLookDetail", 1.0f},
    {"NRLookDetailRadius", 1.0f}, {"NRLookHalo", 0.0f}, {"NRLookHaloBrightSide", 0.0f}, {"NRLookStabilize", 0.0f},
    {"NRLookStabilizeMs", 60.0f}, {"NRLookStabilizeDetail", 0.0f}, {"NRFollowInputRes", 0.0f}, {"NRResolutionScale", 1.0f},
    {"NRLookUpsample", 0.0f}, {"NRPasses", 2.0f}, {"NRPass2Intensity", 1.0f}, {"NRPass3Intensity", 1.0f},
    {"NRPass4Intensity", 1.0f}, {"NRPass2Transfer", 1.0f}, {"NRPass3Transfer", 1.0f}, {"NRPass4Transfer", 1.0f},
    {"NRPass2Color", 1.0f}, {"NRPass3Color", 1.0f}, {"NRPass4Color", 1.0f}, {"NRPass2FollowPass1", 1.0f},
    {"NRPass3FollowPass1", 1.0f}, {"NRPass4FollowPass1", 1.0f}, {"NRPass2Style", 0.0f}, {"NRPass3Style", 0.0f},
    {"NRPass4Style", 0.0f}, {"NRPass2LocalTone", 1.0f}, {"NRPass3LocalTone", 1.0f}, {"NRPass4LocalTone", 1.0f},
    {"NRPass2Structure", 1.0f}, {"NRPass3Structure", 1.0f}, {"NRPass4Structure", 1.0f}, {"NRPass2Skin", -1.0f},
    {"NRPass3Skin", -1.0f}, {"NRPass4Skin", -1.0f}, {"NRPass2AutoMask", 0.0f}, {"NRPass3AutoMask", 0.0f},
    {"NRPass4AutoMask", 0.0f}, {"NRPass2UICorrection", 0.0f}, {"NRPass3UICorrection", 0.0f}, {"NRPass4UICorrection", 0.0f},
    {"NRHookPoint", 0.0f}, {"NRPresentGuides", 0.0f}, {"NRPresentEncoding", 0.0f}, {"NRPresentWhiteNits", 0.0f},
    {"NRPresentUICorrection", 1.0f}, {"NRPresentFrames", 0.0f}, {"NRPresentFgSource", 0.0f}, {"NRCodecMode", 2.0f},
    {"NRProxyAnchor", 4.0f}, {"NRSourceEncoding", 0.0f}, {"NRLinearUnitNits", 0.0f}, {"NRSourcePrimaries", 0.0f},
    {"NRPQCalibration", 1.0f}, {"NRDiffuseWhiteNits", 203.0f}, {"NRPaperWhiteScale", 2.5375f}, {"NRTransferStrength", 1.0f},
    {"NRColorStrength", 1.0f}, {"NRChromaClamp", 1.0f}, {"NRTransferMode", 0.0f}, {"NRStyleHighlightGuard", 0.0f},
    {"NRDisplayPedestal", 0.0f}, {"NRNeuralFloorGuard", 1.0f}, {"NRFeedMode", 0.0f}, {"NRNormGovernor", 2.0f},
    {"NRNormAttackStops", 4.0f}, {"NRNormReleaseStops", 0.5f}, {"NRNormCutAware", 1.0f}, {"NRNormSlewStops", 0.02f},
    {"NRDepthMode", 0.0f}, {"NRMVecScaleX", 1.0f}, {"NRMVecScaleY", 1.0f}, {"NRChainedHistory", 1.0f}};
inline constexpr PresetValue kPresetNatural[] = {{"NRStyle", 1.f}};
inline constexpr PresetValue kPresetPerformance[] = {{"NRResolutionScale", 0.5f}};

struct PanelPreset {
  std::string name;
  std::vector<std::pair<std::string, float>> values;
  bool built_in = false;
  // Default: the environment groups go to their defaults too.
  bool resets_environment = false;
};
inline std::vector<PanelPreset> panel_presets;
inline bool panel_presets_loaded = false;

inline std::filesystem::path PanelPresetPath() { return AddonDirectory() / "SWG-DLSS5-Presets.ini"; }

inline void LoadPanelPresets() {
  panel_presets_loaded = true;
  panel_presets.clear();
  const auto add_built_in = [](const char* name, std::span<const PresetValue> values, bool resets_environment) {
    PanelPreset preset{name, {}, true, resets_environment};
    for (const PresetValue& value : values) preset.values.emplace_back(value.key, value.value);
    panel_presets.push_back(std::move(preset));
  };
  add_built_in("Default", {}, true);
  add_built_in("Prock's Favourite", kPresetProcksFavourite, false);
  add_built_in("Prock's Cinematic", kPresetProcksCinematic, false);
  add_built_in("Natural", kPresetNatural, false);
  add_built_in("Performance", kPresetPerformance, false);
  const size_t built_in_count = panel_presets.size();

  std::ifstream file(PanelPresetPath());
  std::string line;
  bool reading = false;
  while (std::getline(file, line)) {
    while (!line.empty() && (line.back() == '\r' || line.back() == ' ')) line.pop_back();
    if (line.empty() || line.front() == ';') continue;
    if (line.front() == '[' && line.back() == ']') {
      std::string name = line.substr(1, line.size() - 2);
      reading = std::none_of(panel_presets.begin(), panel_presets.end(),
                             [&](const PanelPreset& preset) { return preset.name == name; });
      if (reading) panel_presets.push_back({std::move(name), {}, false});
      continue;
    }
    const size_t equals = line.find('=');
    if (!reading || equals == std::string::npos) continue;
    panel_presets.back().values.emplace_back(line.substr(0, equals),
                                             std::strtof(line.c_str() + equals + 1, nullptr));
  }
  Log(reshade::log::level::info, "simple panel: " + std::to_string(panel_presets.size() - built_in_count)
                                     + " own preset(s) loaded");
}

inline void SavePanelPresets() {
  std::ofstream file(PanelPresetPath(), std::ios::trunc);
  file << "; DLSS 5 for SWG Restoration - your presets, written by the in-game panel (Ctrl+Shift+D)\n";
  for (const PanelPreset& preset : panel_presets) {
    if (preset.built_in) continue;
    file << "\n[" << preset.name << "]\n";
    for (const auto& [key, value] : preset.values) file << key << '=' << value << '\n';
  }
}

// The value a preset gives a setting.  One it does not list: a built-in
// preset's look goes to the default, as does everything under Default;
// otherwise the setting keeps its value - which also lets presets saved
// before a group joined them apply without resetting that group.
inline float PresetTarget(const PanelPreset& preset, const Setting& setting, bool environment) {
  for (const auto& [key, value] : preset.values) {
    if (key == setting.key) return value;
  }
  if (preset.built_in && (!environment || preset.resets_environment)) return setting.fallback;
  return setting.Get();
}

// The first preset every preset setting matches, or -1 (the values are the
// player's own mix).
inline int MatchingPanelPreset() {
  for (int i = 0; i < static_cast<int>(panel_presets.size()); ++i) {
    bool matches = true;
    ForEachPresetSetting([&](const Setting& setting, bool environment) {
      const float target = PresetTarget(panel_presets[i], setting, environment);
      if (std::abs(setting.Get() - target) > 1e-3f * (std::max)(1.f, std::abs(target))) matches = false;
    });
    if (matches) return i;
  }
  return -1;
}

inline void ApplyPanelPreset(const PanelPreset& preset) {
  SettleSlider(true);
  SettingEffect effect = SettingEffect::kNone;
  ForEachPresetSetting([&](const Setting& setting, bool environment) {
    const float target = PresetTarget(preset, setting, environment);
    if (setting.Get() != target) {
      setting.Store(target);
      effect = (std::max)(effect, setting.effect);
    }
    setting.Persist();
    DropIniIssue(setting.key);
  });
  ApplySettingEffect(effect);
  int mode = 2;
  if (nr_follow_input_res.load()) {
    mode = 1;
  } else if (nr_resolution_scale.load() >= 0.999f) {
    mode = 0;
  }
  CommitResolutionMode(mode);
  Log(reshade::log::level::info, "simple panel: preset \"" + preset.name + "\" applied");
}

inline void SaveCurrentAsPanelPreset(std::string name) {
  PanelPreset preset{std::move(name), {}, false};
  ForEachPresetSetting(
      [&](const Setting& setting, bool /*environment*/) { preset.values.emplace_back(setting.key, setting.Get()); });
  const auto existing = std::find_if(panel_presets.begin(), panel_presets.end(),
                                     [&](const PanelPreset& other) { return other.name == preset.name; });
  if (existing == panel_presets.end()) {
    panel_presets.push_back(std::move(preset));
  } else {
    *existing = std::move(preset);
  }
  SavePanelPresets();
  Log(reshade::log::level::info, "simple panel: preset saved");
}

// ---- state ---------------------------------------------------------------------

inline bool simple_panel_config_loaded = false;
inline int simple_panel_skin = 0;
inline bool simple_panel_advanced = false;
// Home opens ReShade's overlay again (an expert switch in Advanced).
inline bool simple_panel_reshade_on_home = false;

inline void LoadSimplePanelConfig() {
  if (simple_panel_config_loaded) return;
  simple_panel_config_loaded = true;
  uint32_t skin = 0;
  reshade::get_config_value(nullptr, kSimplePanelSection, "Skin", skin);
  simple_panel_skin = static_cast<int>((std::min)(skin, static_cast<uint32_t>(std::size(kPanelSkins) - 1)));
  reshade::get_config_value(nullptr, kSimplePanelSection, "Advanced", simple_panel_advanced);
  reshade::get_config_value(nullptr, kSimplePanelSection, "ReShadeMenuOnHome", simple_panel_reshade_on_home);
  bool turbo = false;
  reshade::get_config_value(nullptr, kSimplePanelSection, "Turbo", turbo);
  swg_turbo = turbo;
  // The version whose notes the player closed; a fresh install writes its own.
  char seen[32] = "";
  size_t seen_size = sizeof(seen);
  reshade::get_config_value(nullptr, kSimplePanelSection, "PatchNotesSeen", seen, &seen_size);
  simple_panel_news = std::strcmp(seen, patch_notes::kReleases[0].version) != 0;
}

// Set by whatever opens the panel, for its first frame: focus the window and
// treat Ctrl+Shift+D as already down, so the press that opened the panel
// does not close it again.
inline std::atomic_bool simple_panel_just_opened{false};
// Ctrl+Shift+D as the panel last saw it (ReShade's input, overlay pass).
inline bool simple_panel_combo_down = false;
// After the panel closes, the gameplay poll ignores this many presents: the
// last block still reads every key as up for a frame, and the keys that
// closed the panel are usually still down - read as a fresh press, they
// reopened it at once.
inline std::atomic_int simple_panel_reopen_guard{0};
// Input is blocked only once every key and button held when the panel
// opened is up.  ReShade drops a blocked keyboard's buffered DirectInput
// events entirely (reshade source/windows/dinput8.cpp, GetDeviceData), key
// ups included, and SWG reads DirectInput: Ctrl and Shift of the shortcut,
// released under the block, stayed down for the game after the panel
// closed, and every key arrived as a Ctrl+Shift combination.
inline bool simple_panel_waiting_release = false;
inline double simple_panel_opened_at = 0.0;
// Hold to compare: NR is off (not saved) while the button is held.
inline bool simple_panel_comparing = false;
// A popup (preset list, save) was open last frame: Escape is the popup's.
inline bool simple_panel_popup_was_open = false;
// The body's content height, measured last frame, in design pixels.
inline float simple_panel_body_height = 640.f;
// The What's new card's height, measured last frame, in design pixels.
inline float simple_panel_news_height = 0.f;
// The main switch's knob, 0 (off) to 1 (on), eased toward the setting.
inline float simple_panel_knob = -1.f;
// Reset all needs a second click within this time.
inline double simple_panel_reset_armed_until = 0.0;
inline double simple_panel_delete_armed_until = 0.0;
// "Copied" shows on the copy button until then.
inline double simple_panel_copied_until = 0.0;
inline char simple_panel_save_name[40] = {};

inline bool SimplePanelDue() { return simple_panel_open.load(std::memory_order_relaxed); }

inline void OpenSimplePanel(const char* how) {
  simple_panel_just_opened.store(true, std::memory_order_relaxed);
  simple_panel_open.store(true, std::memory_order_relaxed);
  Log(reshade::log::level::info, std::string("simple panel opened via ") + how);
}

inline void CloseSimplePanel(const char* how) {
  SettleSlider(true);
  if (simple_panel_comparing) {
    simple_panel_comparing = false;
    enabled = true;
    RecreateFeatures();
  }
  simple_panel_open.store(false, std::memory_order_relaxed);
  simple_panel_reopen_guard.store(3, std::memory_order_relaxed);
  Log(reshade::log::level::info, std::string("simple panel closed (") + how + ")");
}

// Gameplay poll, once per present from PollHotkeys (GetAsyncKeyState, like
// the NR toggle).  Opens the panel only; while it is open ReShade blocks
// GetAsyncKeyState, so the panel reads its own close from ReShade's input.
inline void SimplePanelPoll(bool focused) {
  static bool was_down = false;
  // Open, or just closed: the keys read up under the block, which must not
  // count as a release.
  if (simple_panel_open.load(std::memory_order_relaxed)) {
    was_down = true;
    return;
  }
  if (const int guard = simple_panel_reopen_guard.load(std::memory_order_relaxed); guard > 0) {
    simple_panel_reopen_guard.store(guard - 1, std::memory_order_relaxed);
    was_down = true;
    return;
  }
  const bool down = focused
                    && !hud_overlay_open.load(std::memory_order_relaxed)
                    && (GetAsyncKeyState(VK_CONTROL) & 0x8000) != 0
                    && (GetAsyncKeyState(VK_SHIFT) & 0x8000) != 0
                    && (GetAsyncKeyState('D') & 0x8000) != 0;
  if (!down) {
    was_down = false;
    return;
  }
  if (was_down) return;
  was_down = true;
  OpenSimplePanel("Ctrl+Shift+D");
}

// ReShade's overlay key (Home) and gamepad shortcut open this panel instead
// of ReShade's overlay, unless the player switched that off.  Returns true
// to keep ReShade's overlay closed.  Requests from add-ons (source none) and
// closing it pass.
inline bool SimplePanelTakesOverlayKey(bool open, reshade::api::input_source source) {
  LoadSimplePanelConfig();
  if (!open || simple_panel_reshade_on_home || source == reshade::api::input_source::none) return false;
  if (simple_panel_open.load(std::memory_order_relaxed)) {
    CloseSimplePanel("Home");
  } else {
    OpenSimplePanel("Home");
  }
  return true;
}

// ---- drawing -------------------------------------------------------------------

// The drawing context of one window: its draw list, its origin and the
// design-pixel scale: `unit` in screen pixels, `font_unit` in the unscaled
// font size PushFont takes (ReShade's FontScaleMain applies on top).
// Colors go through GetColorU32, which applies the style alpha, so
// BeginDisabled greys drawn controls like ImGui's own.
struct PanelPainter {
  ImDrawList* draw;
  ImVec2 origin;
  float unit;
  float font_unit;

  ImVec2 At(float x, float y) const { return ImVec2(origin.x + x * unit, origin.y + y * unit); }
  static ImU32 Color(const ImVec4& color, float alpha = 1.f) {
    return ImGui::GetColorU32(ImVec4(color.x, color.y, color.z, color.w * alpha));
  }
  void Rect(float x, float y, float w, float h, float radius, const ImVec4& color, float alpha = 1.f) const {
    draw->AddRectFilled(At(x, y), At(x + w, y + h), Color(color, alpha), radius * unit);
  }
  void Outline(float x, float y, float w, float h, float radius, const ImVec4& color, float thickness,
               float alpha = 1.f) const {
    draw->AddRect(At(x, y), At(x + w, y + h), Color(color, alpha), radius * unit, 0, thickness * unit);
  }
  void Circle(float x, float y, float radius, const ImVec4& color, float alpha = 1.f) const {
    draw->AddCircleFilled(At(x, y), radius * unit, Color(color, alpha), 32);
  }
  void Ring(float x, float y, float radius, const ImVec4& color, float thickness, float alpha = 1.f) const {
    draw->AddCircle(At(x, y), radius * unit, Color(color, alpha), 48, thickness * unit);
  }
  // Text whose vertical center is at y; `align` 0 left, 0.5 centered, 1
  // right of x.  Bold is drawn twice a hair apart: the overlay has one font.
  // Returns the text's width in design pixels.
  float Text(float x, float y, float size, const ImVec4& color, const char* text, float align = 0.f,
             bool bold = false, float alpha = 1.f) const {
    ImGui::PushFont(nullptr, size * font_unit);
    const ImVec2 extent = ImGui::CalcTextSize(text);
    const ImVec2 at(origin.x + x * unit - extent.x * align, origin.y + y * unit - extent.y * 0.5f);
    const ImU32 color_u32 = Color(color, alpha);
    draw->AddText(ImGui::GetFont(), ImGui::GetFontSize(), at, color_u32, text);
    if (bold) {
      draw->AddText(ImGui::GetFont(), ImGui::GetFontSize(),
                    ImVec2(at.x + (std::max)(1.f, size * unit * 0.035f), at.y), color_u32, text);
    }
    ImGui::PopFont();
    return extent.x / unit;
  }
  // Wrapped text from the top-left (x, y) within `width`; returns its height
  // in design pixels.
  float Paragraph(float x, float y, float width, float size, const ImVec4& color, const char* text) const {
    ImGui::PushFont(nullptr, size * font_unit);
    const float height = ImGui::CalcTextSize(text, nullptr, false, width * unit).y;
    draw->AddText(ImGui::GetFont(), ImGui::GetFontSize(), At(x, y), Color(color), text, nullptr, width * unit);
    ImGui::PopFont();
    return height / unit;
  }
  // An invisible button over a design rectangle; true when clicked.
  bool Hit(const char* id, float x, float y, float w, float h) const {
    ImGui::SetCursorScreenPos(At(x, y));
    return ImGui::InvisibleButton(id, ImVec2(w * unit, h * unit));
  }
};

// The panel's tooltip over the last item: padded, wrapped and in the skin.
// SetItemTooltip inherited the window's zero padding and ran on one line.
inline void PanelTooltip(const PanelSkin& skin, float unit, const char* text) {
  if (!ImGui::IsItemHovered(ImGuiHoveredFlags_ForTooltip)) return;
  ui::StyleScope tip;
  tip.Var(ImGuiStyleVar_WindowPadding, ImVec2(12.f * unit, 9.f * unit))
      .Var(ImGuiStyleVar_WindowRounding, skin.radius * unit)
      .Var(ImGuiStyleVar_WindowBorderSize, 1.f)
      .Color(ImGuiCol_PopupBg, ImVec4(skin.card.x, skin.card.y, skin.card.z, 0.97f))
      .Color(ImGuiCol_Border, ImVec4(skin.accent.x, skin.accent.y, skin.accent.z, 0.45f))
      .Color(ImGuiCol_Text, skin.text);
  ImGui::BeginTooltip();
  ImGui::PushTextWrapPos(ImGui::GetFontSize() * 24.f);
  ImGui::TextUnformatted(text);
  ImGui::PopTextWrapPos();
  ImGui::EndTooltip();
}

inline constexpr float kPanelWidth = 640.f;
inline constexpr float kPanelLeft = 26.f;
inline constexpr float kPanelRight = kPanelWidth - 26.f;
inline constexpr float kPanelColumn = 150.f;
inline constexpr float kPanelRowGap = 12.f;

// The scrolling body: rows stacked from the top, in design pixels.
struct PanelFlow {
  const PanelPainter& paint;
  const PanelSkin& skin;
  float y = 16.f;

  // Claims a row of `height` and returns its vertical center.
  float Row(float height) {
    const float center = y + height * 0.5f;
    y += height + kPanelRowGap;
    return center;
  }
  // The row label, with its tooltip over it.
  void Label(const char* id, float center, const char* label, const char* tooltip) const {
    paint.Text(kPanelLeft, center, 15.f, skin.text_secondary, label);
    if (tooltip == nullptr) return;
    paint.Hit(id, kPanelLeft, center - 12.f, kPanelColumn - kPanelLeft - 8.f, 24.f);
    PanelTooltip(skin, paint.unit, tooltip);
  }
  void Section(const char* title) {
    y += 8.f;
    const float center = Row(18.f);
    const float width = paint.Text(kPanelLeft, center, 13.f, skin.accent, title, 0.f, true);
    paint.draw->AddLine(paint.At(kPanelLeft + width + 12.f, center), paint.At(kPanelRight, center),
                        PanelPainter::Color(skin.accent, 0.35f), paint.unit);
  }
  // A label and a plain value, for information.
  void Info(const char* label, const std::string& value) {
    const float center = Row(16.f);
    paint.Text(kPanelLeft, center, 14.f, skin.text_secondary, label);
    paint.Text(kPanelColumn, center, 14.f, skin.text, value.c_str());
  }
  void Note(const char* text, bool warning = false) {
    const ImVec4& color = (warning ? skin.warn : skin.text_secondary);
    y += paint.Paragraph(kPanelColumn, y - 6.f, kPanelRight - kPanelColumn, 12.f, color, text) - 2.f;
  }

  // A switch at the value column; true when clicked.
  bool Switch(const char* id, float center, bool on, float knob) const {
    paint.Rect(kPanelColumn, center - 13.f, 54.f, 26.f, 13.f, skin.control);
    paint.Rect(kPanelColumn, center - 13.f, 54.f, 26.f, 13.f, skin.accent, knob);
    if (!on) paint.Outline(kPanelColumn, center - 13.f, 54.f, 26.f, 13.f, skin.stroke, 1.f);
    paint.Circle(kPanelColumn + 13.f + 28.f * knob, center, 10.f, (on ? skin.on_accent : skin.text_secondary));
    paint.Text(kPanelColumn + 66.f, center, 15.f, skin.text, (on ? "On" : "Off"), 0.f, true);
    return paint.Hit(id, kPanelColumn, center - 14.f, 100.f, 28.f);
  }
  bool SwitchRow(const char* id, const char* label, bool on, const char* tooltip) {
    const float center = Row(28.f);
    ImGui::PushID(id);
    Label("##label", center, label, tooltip);
    const bool clicked = Switch("##switch", center, on, (on ? 1.f : 0.f));
    ImGui::PopID();
    return clicked;
  }
  void SettingSwitch(const char* label, const Setting& setting, const char* tooltip) {
    const bool on = setting.Get() != 0.f;
    if (SwitchRow(setting.key, label, on, tooltip)) setting.Commit(on ? 0.f : 1.f);
  }

  // Segments between x and x + width; returns the index clicked, or -1.
  int Segments(const char* id, float center, float x, float width, std::span<const char* const> labels,
               int current, const char* const* tooltips = nullptr) const {
    const float segment_width = width / static_cast<float>(labels.size());
    const float inner_radius = (std::max)(1.f, skin.radius - 2.f);
    paint.Rect(x, center - 17.f, width, 34.f, skin.radius, skin.control);
    int clicked = -1;
    ImGui::PushID(id);
    for (int i = 0; i < static_cast<int>(labels.size()); ++i) {
      const float segment_x = x + static_cast<float>(i) * segment_width;
      ImGui::PushID(i);
      if (paint.Hit("##segment", segment_x, center - 17.f, segment_width, 34.f) && i != current) clicked = i;
      const bool hovered = ImGui::IsItemHovered();
      if (tooltips != nullptr) PanelTooltip(skin, paint.unit, tooltips[i]);
      ImGui::PopID();
      const bool selected = (i == current);
      if (selected) {
        paint.Rect(segment_x + 3.f, center - 14.f, segment_width - 6.f, 28.f, inner_radius, skin.accent);
      } else if (hovered) {
        paint.Rect(segment_x + 3.f, center - 14.f, segment_width - 6.f, 28.f, inner_radius, skin.control_hover);
      }
      if (i > 0 && !selected && i - 1 != current) {
        paint.draw->AddLine(paint.At(segment_x, center - 9.f), paint.At(segment_x, center + 9.f),
                            PanelPainter::Color(skin.stroke), paint.unit);
      }
      paint.Text(segment_x + segment_width * 0.5f, center, 14.f, (selected ? skin.on_accent : skin.text), labels[i],
                 0.5f, selected);
    }
    ImGui::PopID();
    return clicked;
  }
  // A setting whose stored value is `first` plus the index of its choice.
  void SettingChoice(const char* label, const Setting& setting, std::span<const char* const> labels,
                     const char* tooltip, float first = 0.f) {
    const float center = Row(34.f);
    ImGui::PushID(setting.key);
    Label("##label", center, label, tooltip);
    const int current = static_cast<int>(std::lround(setting.Get() - first));
    const int clicked = Segments("##choice", center, kPanelColumn, kPanelRight - kPanelColumn, labels, current);
    ImGui::PopID();
    if (clicked >= 0) setting.Commit(first + static_cast<float>(clicked));
  }

  // A slider over [min, max] at the value column; true while it changes the
  // value this frame.  The value is shown times `shown_scale` in `format`.
  bool Slider(const char* id, float center, float* value, float min, float max, const char* format,
              float shown_scale) const {
    const float track_width = kPanelRight - kPanelColumn - 70.f;
    paint.Hit(id, kPanelColumn - 10.f, center - 14.f, track_width + 20.f, 28.f);
    bool changed = false;
    if (ImGui::IsItemActive()) {
      const float fraction = std::clamp(
          (ImGui::GetIO().MousePos.x - paint.At(kPanelColumn, 0.f).x) / (track_width * paint.unit), 0.f, 1.f);
      // Steps of one shown unit (1 %, 1 ms): a drag lands on round values.
      const float shown = std::round((min + fraction * (max - min)) * shown_scale);
      const float next = std::clamp(shown / shown_scale, min, max);
      changed = (next != *value);
      *value = next;
    }
    const float knob_x = kPanelColumn + track_width * std::clamp((*value - min) / (max - min), 0.f, 1.f);
    paint.Rect(kPanelColumn, center - 3.f, track_width, 6.f, 3.f, skin.control);
    paint.Rect(kPanelColumn, center - 3.f, knob_x - kPanelColumn, 6.f, 3.f, skin.accent);
    paint.Circle(knob_x, center, 10.f, skin.accent);
    paint.Ring(knob_x, center, 10.f, skin.window, 3.f);
    char shown[32];
    std::snprintf(shown, sizeof(shown), format, *value * shown_scale);
    paint.Text(kPanelRight, center, 15.f, skin.text, shown, 1.f, true);
    return changed;
  }
  // A Setting's slider row: live while dragged, saved and applied on release
  // (SettleSlider, as the full panel does).
  void SettingSlider(const char* label, const Setting& setting, float min, float max, const char* format,
                     float shown_scale, const char* tooltip) {
    const float center = Row(24.f);
    ImGui::PushID(setting.key);
    Label("##label", center, label, tooltip);
    float value = setting.Get();
    if (Slider("##slider", center, &value, min, max, format, shown_scale)) {
      if (slider_pending != &setting) SettleSlider(true);
      setting.Store(value);
      slider_pending = &setting;
    }
    ImGui::PopID();
  }
};

inline void OnSimplePanel(reshade::api::effect_runtime* runtime) {
  if (!simple_panel_open.load(std::memory_order_relaxed)) return;
  if (hud_overlay_open.load(std::memory_order_relaxed)) {
    // ReShade's overlay was opened over the panel (Home with the expert
    // switch on): it takes over.
    CloseSimplePanel("ReShade overlay opened");
    return;
  }
  LoadSimplePanelConfig();
  if (!panel_presets_loaded) LoadPanelPresets();
  if (!panel_info::fixed_read) panel_info::ReadStatic();
  panel_info::ReadLive(ImGui::GetTime());

  const bool first_frame = simple_panel_just_opened.exchange(false, std::memory_order_relaxed);
  if (first_frame) {
    simple_panel_waiting_release = true;
    simple_panel_opened_at = ImGui::GetTime();
  }
  if (simple_panel_waiting_release) {
    bool any_down = false;
    for (uint32_t key = 1; key < 0xFF && !any_down; ++key) any_down = runtime->is_key_down(key);
    // A key Windows never reports up must not leave the game unblocked.
    if (!any_down || ImGui::GetTime() > simple_panel_opened_at + 2.0) simple_panel_waiting_release = false;
  }
  if (!simple_panel_waiting_release) runtime->block_input_next_frame();
  ImGui::GetIO().MouseDrawCursor = true;

  const bool combo = runtime->is_key_down(VK_CONTROL) && runtime->is_key_down(VK_SHIFT)
                     && runtime->is_key_down('D');
  bool close = false;
  const char* close_how = "";
  if (first_frame) {
    simple_panel_combo_down = true;  // the press that opened the panel
  } else {
    if (combo && !simple_panel_combo_down) {
      close = true;
      close_how = "Ctrl+Shift+D";
    }
    simple_panel_combo_down = combo;
  }
  if (runtime->is_key_pressed(VK_ESCAPE) && !ImGui::IsAnyItemActive() && !simple_panel_popup_was_open) {
    close = true;
    close_how = "Escape";
  }

  const PanelSkin& skin = kPanelSkins[simple_panel_skin];
  const float radius = skin.radius;
  const float unit = ImGui::GetFontSize() / 13.f;
  const float font_unit = ui::BaseFontSize() / 13.f;
  constexpr float kHeaderHeight = 100.f;
  constexpr float kFooterHeight = 92.f;
  const ImVec2 display = ImGui::GetIO().DisplaySize;
  const float body_room = (std::max)(160.f, display.y * 0.92f / unit - kHeaderHeight - kFooterHeight);
  const float body_visible = (std::min)(simple_panel_body_height, body_room);
  const float height = kHeaderHeight + body_visible + kFooterHeight;

  ImGui::SetNextWindowPos(ImVec2(display.x * 0.5f, display.y * 0.5f), ImGuiCond_FirstUseEver, ImVec2(0.5f, 0.5f));
  ImGui::SetNextWindowSize(ImVec2(kPanelWidth * unit, height * unit), ImGuiCond_Always);
  if (first_frame) ImGui::SetNextWindowFocus();

  bool popup_open = false;
  {
    ui::StyleScope frame;
    frame.Var(ImGuiStyleVar_WindowPadding, ImVec2(0.f, 0.f))
        .Var(ImGuiStyleVar_WindowBorderSize, 0.f)
        .Var(ImGuiStyleVar_PopupRounding, radius * unit)
        .Var(ImGuiStyleVar_FrameRounding, (std::max)(1.f, radius - 2.f) * unit)
        .Var(ImGuiStyleVar_ScrollbarSize, 8.f * unit)
        .Color(ImGuiCol_PopupBg, skin.card)
        .Color(ImGuiCol_Border, skin.stroke)
        .Color(ImGuiCol_Text, skin.text)
        .Color(ImGuiCol_FrameBg, skin.control)
        .Color(ImGuiCol_FrameBgHovered, skin.control_hover)
        .Color(ImGuiCol_FrameBgActive, skin.control_hover)
        .Color(ImGuiCol_Header, skin.control_hover)
        .Color(ImGuiCol_HeaderHovered, skin.control_hover)
        .Color(ImGuiCol_Button, skin.control)
        .Color(ImGuiCol_ButtonHovered, skin.control_hover)
        .Color(ImGuiCol_ScrollbarBg, ImVec4(0.f, 0.f, 0.f, 0.f))
        .Color(ImGuiCol_ScrollbarGrab, skin.control_hover)
        .Color(ImGuiCol_ScrollbarGrabHovered, skin.stroke)
        .Color(ImGuiCol_ScrollbarGrabActive, skin.accent)
        .Color(ImGuiCol_PopupBg, skin.card);
    const bool visible = ImGui::Begin(
        "DLSS 5###swg_simple_panel", nullptr,
        ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoScrollbar
            | ImGuiWindowFlags_NoScrollWithMouse | ImGuiWindowFlags_NoCollapse | ImGuiWindowFlags_NoDocking
            | ImGuiWindowFlags_NoBackground);
    if (visible) {
      const PanelPainter paint{ImGui::GetWindowDrawList(), ImGui::GetWindowPos(), unit, font_unit};

      // Window, shadow or glow outside it (the clip rect is widened for them).
      paint.draw->PushClipRect(paint.At(-24.f, -24.f), paint.At(kPanelWidth + 24.f, height + 24.f), false);
      if (skin.deco == PanelDeco::kHologram) {
        for (int i = 7; i >= 1; --i) {
          const float grow = static_cast<float>(i);
          paint.Outline(-grow, -grow, kPanelWidth + 2.f * grow, height + 2.f * grow, radius + grow, skin.accent, 2.f,
                        (34.f - 4.f * grow) / 255.f);
        }
      } else {
        for (int i = 10; i >= 1; i -= 3) {
          const float grow = static_cast<float>(i);
          paint.Rect(-grow + 4.f, -grow + 8.f, kPanelWidth + 2.f * grow - 8.f, height + 2.f * grow - 8.f,
                     radius + grow, ImVec4(0.f, 0.f, 0.f, 22.f / 255.f));
        }
      }
      paint.draw->PopClipRect();
      paint.Rect(0.f, 0.f, kPanelWidth, height, radius, skin.window);
      if (skin.deco == PanelDeco::kHologram) {
        for (float y = 2.f; y < height; y += 3.f) {
          paint.draw->AddLine(paint.At(1.f, y), paint.At(kPanelWidth - 1.f, y),
                              PanelPainter::Color(skin.accent, 14.f / 255.f));
        }
        paint.Outline(0.f, 0.f, kPanelWidth, height, radius, skin.accent, 1.2f, 170.f / 255.f);
        const float corners[4][4] = {{0.f, 0.f, 1.f, 1.f}, {kPanelWidth, 0.f, -1.f, 1.f},
                                     {0.f, height, 1.f, -1.f}, {kPanelWidth, height, -1.f, -1.f}};
        for (const auto& corner : corners) {
          const ImU32 color = PanelPainter::Color(skin.accent);
          paint.draw->AddLine(paint.At(corner[0], corner[1]), paint.At(corner[0] + 22.f * corner[2], corner[1]),
                              color, 2.5f * unit);
          paint.draw->AddLine(paint.At(corner[0], corner[1]), paint.At(corner[0], corner[1] + 22.f * corner[3]),
                              color, 2.5f * unit);
        }
      } else {
        paint.Outline(0.f, 0.f, kPanelWidth, height, radius, skin.stroke, 1.f);
      }

      // ---- header: emblem, title, status; dragging it moves the window ----
      paint.Hit("##sp_header", 0.f, 0.f, kPanelWidth - 160.f, 90.f);
      if (ImGui::IsItemActive() && ImGui::IsMouseDragging(ImGuiMouseButton_Left, 0.f)) {
        const ImVec2 delta = ImGui::GetIO().MouseDelta;
        ImGui::SetWindowPos(ImVec2(paint.origin.x + delta.x, paint.origin.y + delta.y));
      }
      const float emblem_x = kPanelLeft + 30.f;
      paint.Circle(emblem_x, 48.f, 30.f, skin.card);
      if (skin.deco == PanelDeco::kHologram) paint.Ring(emblem_x, 48.f, 30.f, skin.accent, 7.f, 60.f / 255.f);
      paint.Ring(emblem_x, 48.f, 28.f, skin.accent, 3.4f);
      paint.Text(emblem_x, 38.f, 11.f, skin.accent, "DLSS", 0.5f, true);
      paint.Text(emblem_x, 54.f, 25.f, skin.accent, "5", 0.5f, true);
      const ImVec4& title_color = (skin.deco == PanelDeco::kClean ? skin.text : skin.accent);
      if (skin.deco == PanelDeco::kHologram) {
        paint.Text(kPanelLeft + 73.f, 37.f, 30.f, skin.accent, "DLSS 5", 0.f, true, 60.f / 255.f);
        paint.Text(kPanelLeft + 75.f, 39.f, 30.f, skin.accent, "DLSS 5", 0.f, true, 60.f / 255.f);
      }
      paint.Text(kPanelLeft + 74.f, 38.f, 30.f, title_color, "DLSS 5", 0.f, true);
      const char* subtitle_format = (skin.deco == PanelDeco::kHologram ? "NEURAL RENDERING  //  SWG RESTORATION  //  V%s"
                                                                        : "for SWG Restoration   |   v%s");
      char subtitle[80];
      std::snprintf(subtitle, sizeof(subtitle), subtitle_format, patch_notes::kReleases[0].version);
      paint.Text(kPanelLeft + 76.f, 66.f, 14.f, skin.text_secondary, subtitle);

      // Status badge: the verdict's card, the same answer the full panel gives.
      const NrVerdict verdict = ComputeNrVerdict(CollectFunnelInputs());
      const ui::StatusCard card = ui::ComputeStatusCard(CollectCardInputs(verdict, SteadyNowNs()));
      const bool nr_on = enabled.load() || simple_panel_comparing;
      ImVec4 status_color = skin.warn;
      const char* status_text = card.title;
      if (simple_panel_comparing) {
        status_color = skin.text_secondary;
        status_text = "COMPARING";
      } else if (!nr_on) {
        status_color = skin.text_secondary;
        status_text = "OFF";
      } else if (card.tone == ui::CardTone::kGood) {
        status_color = skin.good;
        status_text = "ACTIVE";
      } else if (card.tone == ui::CardTone::kBad) {
        status_color = skin.bad;
      }
      ImGui::PushFont(nullptr, 13.f * font_unit);
      const float status_width = ImGui::CalcTextSize(status_text).x / unit + 46.f;
      ImGui::PopFont();
      const float badge_x = kPanelRight - status_width;
      paint.Rect(badge_x, 34.f, status_width, 28.f, 14.f, status_color, 38.f / 255.f);
      paint.Outline(badge_x, 34.f, status_width, 28.f, 14.f, status_color, 1.f, 130.f / 255.f);
      paint.Circle(badge_x + 19.f, 48.f, 5.f, status_color);
      paint.Text(badge_x + 32.f, 48.f, 13.f, status_color, status_text, 0.f, true);
      paint.Hit("##sp_status", badge_x, 34.f, status_width, 28.f);
      PanelTooltip(skin, unit, card.body);

      if (skin.deco == PanelDeco::kGoldLine) {
        const float middle = (kPanelLeft + kPanelRight) * 0.5f;
        const ImU32 clear = PanelPainter::Color(skin.accent, 0.f);
        const ImU32 solid = PanelPainter::Color(skin.accent, 200.f / 255.f);
        paint.draw->AddRectFilledMultiColor(paint.At(kPanelLeft, 96.f), paint.At(middle, 98.f), clear, solid, solid,
                                            clear);
        paint.draw->AddRectFilledMultiColor(paint.At(middle, 96.f), paint.At(kPanelRight, 98.f), solid, clear, clear,
                                            solid);
      } else {
        const ImVec4& line = (skin.deco == PanelDeco::kHologram ? skin.accent : skin.stroke);
        const float line_alpha = (skin.deco == PanelDeco::kHologram ? 90.f / 255.f : 1.f);
        paint.draw->AddLine(paint.At(kPanelLeft, 96.f), paint.At(kPanelRight, 96.f),
                            PanelPainter::Color(line, line_alpha), unit);
      }

      // ---- body: scrolls when Advanced does not fit ----
      ImGui::SetCursorScreenPos(paint.At(0.f, kHeaderHeight));
      const bool scrolls = simple_panel_body_height > body_visible + 0.5f;
      if (ImGui::BeginChild("##sp_body", ImVec2(kPanelWidth * unit, body_visible * unit), ImGuiChildFlags_None,
                            ImGuiWindowFlags_NoBackground | (scrolls ? 0 : ImGuiWindowFlags_NoScrollbar))) {
        const PanelPainter body{ImGui::GetWindowDrawList(), ImGui::GetCursorScreenPos(), unit, font_unit};
        PanelFlow flow{body, skin};

        // A release's notes from flow.y: one bulleted paragraph per line.
        const auto patch_note_lines = [&](const char* notes) {
          for (std::string_view rest = notes; !rest.empty();) {
            const size_t end = rest.find('\n');
            const std::string line(rest.substr(0, end));
            rest = (end == std::string_view::npos ? std::string_view() : rest.substr(end + 1));
            body.Circle(kPanelLeft + 22.f, flow.y + 8.f, 2.5f, skin.accent);
            flow.y += body.Paragraph(kPanelLeft + 32.f, flow.y, kPanelRight - kPanelLeft - 50.f, 13.f, skin.text,
                                     line.c_str())
                      + 4.f;
          }
        };

        // What's new: once after an update, until the player closes it.
        if (simple_panel_news.load(std::memory_order_relaxed)) {
          const patch_notes::Release& release = patch_notes::kReleases[0];
          const float news_top = flow.y;
          // Under its text at last frame's height: the text's height is known
          // only once it is drawn, and ReShade's ImGui table has no channel
          // splitter to draw the card afterwards underneath.
          body.Rect(kPanelLeft, news_top, kPanelRight - kPanelLeft, simple_panel_news_height, radius, skin.card);
          body.Outline(kPanelLeft, news_top, kPanelRight - kPanelLeft, simple_panel_news_height, radius, skin.accent,
                       1.2f, 150.f / 255.f);
          char title[48];
          std::snprintf(title, sizeof(title), "What's new in %s", release.version);
          body.Text(kPanelLeft + 18.f, news_top + 24.f, 16.f, skin.accent, title, 0.f, true);
          flow.y = news_top + 44.f;
          patch_note_lines(release.notes);
          const float button_y = flow.y + 4.f;
          const float button_x = kPanelRight - 18.f - 120.f;
          const bool got_it = body.Hit("##sp_news_ok", button_x, button_y, 120.f, 30.f);
          body.Rect(button_x, button_y, 120.f, 30.f, radius, skin.accent, (ImGui::IsItemHovered() ? 1.f : 0.85f));
          body.Text(button_x + 60.f, button_y + 15.f, 14.f, skin.on_accent, "Got it", 0.5f, true);
          body.Text(kPanelLeft + 18.f, button_y + 15.f, 12.f, skin.text_secondary,
                    "All patch notes: Advanced > Patch notes");
          flow.y = button_y + 30.f + 14.f;
          simple_panel_news_height = flow.y - news_top;
          flow.y += kPanelRowGap;
          if (got_it) {
            reshade::set_config_value(nullptr, kSimplePanelSection, "PatchNotesSeen", release.version);
            simple_panel_news = false;
            Log(reshade::log::level::info, std::string("simple panel: patch notes ") + release.version + " read");
          }
        }

        // DLSS 5 switch, and Hold to compare beside it.
        float center = flow.Row(28.f);
        flow.Label("##sp_nr_label", center, "DLSS 5", "Turns DLSS 5 on or off (saved).");
        const float knob_target = (nr_on ? 1.f : 0.f);
        if (simple_panel_knob < 0.f) simple_panel_knob = knob_target;
        simple_panel_knob += (knob_target - simple_panel_knob) * (std::min)(1.f, ImGui::GetIO().DeltaTime * 14.f);
        if (flow.Switch("##sp_switch", center, nr_on, simple_panel_knob) && !simple_panel_comparing) {
          SetNrEnabledFromUi(!nr_on);
          Log(reshade::log::level::info, std::string("simple panel: NR ") + (nr_on ? "OFF" : "ON"));
        }
        ImGui::BeginDisabled(!nr_on);
        const float compare_x = kPanelRight - 170.f;
        body.Hit("##sp_compare", compare_x, center - 15.f, 170.f, 30.f);
        PanelTooltip(skin, unit, "Hold to see the picture without DLSS 5.");
        const bool compare_held = ImGui::IsItemActive();
        body.Rect(compare_x, center - 15.f, 170.f, 30.f, radius,
                  (compare_held || ImGui::IsItemHovered() ? skin.control_hover : skin.control));
        body.Text(compare_x + 85.f, center, 14.f, (compare_held ? skin.accent : skin.text),
                  (compare_held ? "Without DLSS 5" : "Hold to compare"), 0.5f);
        ImGui::EndDisabled();
        if (compare_held && !simple_panel_comparing && enabled.load()) {
          simple_panel_comparing = true;
          enabled = false;  // not saved: released, it comes back
        } else if (!compare_held && simple_panel_comparing) {
          simple_panel_comparing = false;
          enabled = true;
          RecreateFeatures();
        }

        ImGui::BeginDisabled(!nr_on || simple_panel_comparing);

        // Look tiles.
        const float look_top = flow.y;
        center = flow.Row(66.f);
        flow.Label("##sp_look_label", center, "Look", "The style DLSS 5 gives the picture.");
        const int look = static_cast<int>(kSetStyle.Get());
        const float tile_width = (kPanelRight - kPanelColumn - 20.f) / 3.f;
        for (int i = 0; i < static_cast<int>(std::size(kSimpleLooks)); ++i) {
          const float tile_x = kPanelColumn + static_cast<float>(i) * (tile_width + 10.f);
          ImGui::PushID(i);
          const bool clicked = body.Hit("##sp_look", tile_x, look_top, tile_width, 66.f);
          const bool hovered = ImGui::IsItemHovered();
          ImGui::PopID();
          const bool selected = (i == look);
          if (selected) {
            body.Rect(tile_x, look_top, tile_width, 66.f, radius, skin.accent, 36.f / 255.f);
            body.Outline(tile_x, look_top, tile_width, 66.f, radius, skin.accent, 2.f);
          } else {
            body.Rect(tile_x, look_top, tile_width, 66.f, radius, (hovered ? skin.control_hover : skin.control));
            body.Outline(tile_x, look_top, tile_width, 66.f, radius, skin.stroke, 1.f);
          }
          body.Text(tile_x + 12.f, look_top + 22.f, 16.f, (selected ? skin.accent : skin.text), kSimpleLooks[i][0],
                    0.f, true);
          body.Text(tile_x + 12.f, look_top + 46.f, 12.f, skin.text_secondary, kSimpleLooks[i][1]);
          if (clicked && !selected) kSetStyle.Commit(static_cast<float>(i));
        }

        flow.SettingSlider("Strength", kSetIntensity, 0.f, 2.f, "%.0f %%", 100.f,
                           "How strongly DLSS 5 changes the picture. 100 % is the default.");
        flow.SettingSlider("Detail", kSetLocalStructure, 0.f, 2.f, "%.0f %%", 100.f,
                           "How strongly DLSS 5 redraws surfaces and fine structure. 100 % is the default.");
        flow.SettingSlider("Light", kSetLocalTone, 0.f, 2.f, "%.0f %%", 100.f,
                           "Light & contrast: how strongly DLSS 5 reshapes brightness area by area."
                           " 100 % is the default.");
        // Colour: Adjust look's colour gain, which counts only with the look
        // on - off, the model's colours pass whole and the row shows 100 %,
        // and moving the slider switches it on.  0 % keeps SWG's own
        // saturation (2026-10-29: a player found DLSS 5 washed the colours
        // out and turned Strength down instead, losing light and detail).
        center = flow.Row(24.f);
        flow.Label("##sp_colour_label", center, "Colour",
                   "How much DLSS 5 changes the colours' saturation: 0 % keeps SWG's own colours, 100 % is the"
                   " default. Unlike Strength, light and detail stay.");
        float colour_value = kSetLookMode.Get() != 0.f ? kSetLookColour.Get() : 1.f;
        if (flow.Slider("##sp_colour", center, &colour_value, 0.f, 2.f, "%.0f %%", 100.f)) {
          if (kSetLookMode.Get() == 0.f) kSetLookMode.Commit(1.f);
          if (slider_pending != &kSetLookColour) SettleSlider(true);
          kSetLookColour.Store(colour_value);
          slider_pending = &kSetLookColour;
        }

        // Speed: the working resolution presets.
        center = flow.Row(34.f);
        flow.Label("##sp_speed_label", center, "Speed", "Lower working resolutions cost less GPU time.");
        const bool follow = nr_follow_input_res.load();
        const float scale = nr_resolution_scale.load();
        int speed = -1;
        for (int i = 0; i < static_cast<int>(std::size(kSimpleSpeeds)); ++i) {
          if (!follow && std::abs(scale - kResolutionPresets[i].scale) < 0.005f) speed = i;
        }
        const auto apply_speed = [](int index) {
          const ResolutionPreset& chosen = kResolutionPresets[index];
          nr_follow_input_res = chosen.follow;
          nr_resolution_scale = chosen.scale;
          CommitResolutionMode(chosen.mode);
        };
        if (const int clicked = flow.Segments("##sp_speed", center, kPanelColumn, kPanelRight - kPanelColumn,
                                              kSimpleSpeeds, speed, kSimpleSpeedTips);
            clicked >= 0) {
          apply_speed(clicked);
        }
        if (speed < 0) {
          char custom[96];
          if (follow) {
            std::snprintf(custom, sizeof(custom), "Follows the game's resolution (set in Advanced)");
          } else {
            std::snprintf(custom, sizeof(custom), "Custom resolution %.0f %% (set in Advanced)", scale * 100.f);
          }
          flow.Note(custom);
        }

        // Turbo: ProcessInline does the work; it needs the Upscaled or
        // Present hook point (Render runs its own path) and Detail
        // stability's history.
        if (flow.SwitchRow("##sp_turbo", "Turbo", swg_turbo.load(),
                           "Experimental. DLSS 5 runs on every second frame and carries its result over to the"
                           " frames between: up to about 1.5 to 2 times the FPS.")) {
          swg_turbo = !swg_turbo.load();
          reshade::set_config_value(nullptr, kSimplePanelSection, "Turbo", swg_turbo.load());
          Log(reshade::log::level::info, std::string("simple panel: Turbo ") + (swg_turbo.load() ? "on" : "off"));
        }
        if (swg_turbo.load() && kSetHookPoint.Get() == 1.f) {
          flow.Note("Turbo does not work on Render: pick Upscaled or Present (Advanced > Runs on).", true);
        } else if (swg_turbo.load() && kSetDetailStability.Get() == 1.f) {
          flow.Note("Turbo needs Stability on Auto or Always (Advanced).", true);
        } else if (swg_turbo.load()) {
          flow.Note("Experimental: a faint ghost can show around moving characters.");
        }

        ImGui::EndDisabled();

        // Presets: pick, save, delete.
        center = flow.Row(34.f);
        flow.Label("##sp_preset_label", center, "Preset",
                   "Saved looks. Built-in: Default, Prock's Favourite, Prock's Cinematic, Natural, Performance."
                   " Prock's Favourite runs two passes at full resolution: the most demanding one.");
        const int matched = MatchingPanelPreset();
        const float picker_width = kPanelRight - kPanelColumn - 2.f * 92.f - 2.f * 8.f;
        if (body.Hit("##sp_preset_pick", kPanelColumn, center - 17.f, picker_width, 34.f)) {
          ImGui::OpenPopup("##sp_preset_list");
        }
        body.Rect(kPanelColumn, center - 17.f, picker_width, 34.f, radius,
                  (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
        body.Text(kPanelColumn + 12.f, center, 14.f, (matched >= 0 ? skin.text : skin.text_secondary),
                  (matched >= 0 ? panel_presets[matched].name.c_str() : "Your own mix (not saved)"));
        const float arrow_x = kPanelColumn + picker_width - 18.f;
        body.draw->AddTriangleFilled(body.At(arrow_x - 5.f, center - 3.f), body.At(arrow_x + 5.f, center - 3.f),
                                     body.At(arrow_x, center + 3.f), PanelPainter::Color(skin.text_secondary));
        {
          // Popups take their padding at Begin: the window's is zero.
          ui::StyleScope popup;
          popup.Var(ImGuiStyleVar_WindowPadding, ImVec2(10.f * unit, 8.f * unit))
              .Var(ImGuiStyleVar_ItemSpacing, ImVec2(8.f * unit, 6.f * unit))
              .Var(ImGuiStyleVar_FramePadding, ImVec2(8.f * unit, 5.f * unit));
          if (ImGui::BeginPopup("##sp_preset_list")) {
            popup_open = true;
            for (int i = 0; i < static_cast<int>(panel_presets.size()); ++i) {
              ImGui::PushID(i);
              if (ImGui::Selectable(panel_presets[i].name.c_str(), i == matched)) ApplyPanelPreset(panel_presets[i]);
              ImGui::PopID();
            }
            ImGui::EndPopup();
          }
        }
        const float save_x = kPanelColumn + picker_width + 8.f;
        if (body.Hit("##sp_preset_save", save_x, center - 17.f, 92.f, 34.f)) {
          const auto own_presets = std::count_if(panel_presets.begin(), panel_presets.end(),
                                                 [](const PanelPreset& preset) { return !preset.built_in; });
          std::snprintf(simple_panel_save_name, sizeof(simple_panel_save_name), "My look %d",
                        static_cast<int>(own_presets) + 1);
          ImGui::OpenPopup("##sp_preset_save_popup");
        }
        body.Rect(save_x, center - 17.f, 92.f, 34.f, radius, (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
        body.Text(save_x + 46.f, center, 14.f, skin.text, "Save", 0.5f);
        {
          ui::StyleScope popup;
          popup.Var(ImGuiStyleVar_WindowPadding, ImVec2(14.f * unit, 12.f * unit))
              .Var(ImGuiStyleVar_ItemSpacing, ImVec2(8.f * unit, 8.f * unit))
              .Var(ImGuiStyleVar_FramePadding, ImVec2(8.f * unit, 5.f * unit));
          if (ImGui::BeginPopup("##sp_preset_save_popup")) {
            popup_open = true;
            ImGui::TextUnformatted("Save the current settings as:");
            if (ImGui::IsWindowAppearing()) ImGui::SetKeyboardFocusHere();
            const bool entered = ImGui::InputText("##sp_save_name", simple_panel_save_name,
                                                  sizeof(simple_panel_save_name),
                                                  ImGuiInputTextFlags_EnterReturnsTrue);
            std::string name = simple_panel_save_name;
            name.erase(std::remove_if(name.begin(), name.end(), [](char c) { return c == '[' || c == ']'; }),
                       name.end());
            const bool built_in_name = std::any_of(panel_presets.begin(), panel_presets.end(), [&](const PanelPreset& p) {
              return p.built_in && p.name == name;
            });
            ImGui::BeginDisabled(name.empty() || built_in_name);
            if (ImGui::Button("Save") || (entered && !name.empty() && !built_in_name)) {
              SaveCurrentAsPanelPreset(name);
              ImGui::CloseCurrentPopup();
            }
            ImGui::EndDisabled();
            ImGui::SameLine();
            if (ImGui::Button("Cancel")) ImGui::CloseCurrentPopup();
            if (built_in_name) ImGui::TextDisabled("That name belongs to a built-in preset.");
            ImGui::EndPopup();
          }
        }
        const float delete_x = save_x + 92.f + 8.f;
        const bool deletable = matched >= 0 && !panel_presets[matched].built_in;
        const bool delete_armed = ImGui::GetTime() < simple_panel_delete_armed_until;
        ImGui::BeginDisabled(!deletable);
        if (body.Hit("##sp_preset_delete", delete_x, center - 17.f, 92.f, 34.f)) {
          if (delete_armed) {
            Log(reshade::log::level::info, "simple panel: preset \"" + panel_presets[matched].name + "\" deleted");
            panel_presets.erase(panel_presets.begin() + matched);
            SavePanelPresets();
            simple_panel_delete_armed_until = 0.0;
          } else {
            simple_panel_delete_armed_until = ImGui::GetTime() + 3.0;
          }
        }
        PanelTooltip(skin, unit,
                     (deletable ? "Deletes your preset. Click twice to confirm." : "Built-in presets cannot be deleted."));
        body.Rect(delete_x, center - 17.f, 92.f, 34.f, radius,
                  (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
        body.Text(delete_x + 46.f, center, 14.f, (delete_armed && deletable ? skin.bad : skin.text),
                  (delete_armed && deletable ? "Sure?" : "Delete"), 0.5f);
        ImGui::EndDisabled();

        // Performance card.
        const float card_y = flow.y + 4.f;
        flow.Row(96.f);
        body.Rect(kPanelLeft, card_y, kPanelRight - kPanelLeft, 92.f, radius, skin.card);
        if (skin.deco == PanelDeco::kHologram) {
          body.Outline(kPanelLeft, card_y, kPanelRight - kPanelLeft, 92.f, radius, skin.accent, 1.f, 70.f / 255.f);
        }
        const float gpu_ms = nr_cost_gpu_ms.load(std::memory_order_relaxed);
        const float frame_ms = nr_cost_frame_ms.load(std::memory_order_relaxed);
        char fps[16] = "--";
        if (frame_ms > 0.f) std::snprintf(fps, sizeof(fps), "%.0f", 1000.f / frame_ms);
        const float fps_width = body.Text(kPanelLeft + 18.f, card_y + 42.f, 44.f, skin.text, fps, 0.f, true);
        body.Text(kPanelLeft + 26.f + fps_width, card_y + 52.f, 15.f, skin.text_secondary, "FPS", 0.f, true);
        const float bar_x = kPanelLeft + 160.f;
        const float bar_width = kPanelRight - bar_x - 18.f;
        body.Text(bar_x, card_y + 26.f, 13.f, skin.text_secondary, "DLSS 5 cost");
        body.Rect(bar_x, card_y + 46.f, bar_width, 10.f, 5.f, skin.control);
        char cost[48];
        char note[64];
        if (!enabled.load()) {
          std::snprintf(cost, sizeof(cost), "off");
          std::snprintf(note, sizeof(note), "DLSS 5 is turned off");
        } else if (gpu_ms > 0.f && frame_ms > 0.f) {
          const float share = std::clamp(gpu_ms / frame_ms, 0.f, 1.f);
          const ImVec4& bar_color = (share < 0.45f ? skin.good : (share < 0.7f ? skin.warn : skin.bad));
          body.Rect(bar_x, card_y + 46.f, (std::max)(10.f, bar_width * share), 10.f, 5.f, bar_color);
          std::snprintf(cost, sizeof(cost), "%.1f ms per frame", gpu_ms);
          std::snprintf(note, sizeof(note), "%.0f %% of the frame time", share * 100.f);
        } else if (kSetCostMeter.Get() == 0.f) {
          std::snprintf(cost, sizeof(cost), "not measured");
          std::snprintf(note, sizeof(note), "Turn on the cost meter in Advanced");
        } else {
          std::snprintf(cost, sizeof(cost), "measuring...");
          std::snprintf(note, sizeof(note), "The first figure arrives within a second");
        }
        body.Text(kPanelRight - 18.f, card_y + 26.f, 13.f, skin.text, cost, 1.f, true);
        body.Text(bar_x, card_y + 72.f, 12.f, skin.text_secondary, note);
        if (panel_info::live.gpu_load >= 0) {
          char gpu_now[48];
          std::snprintf(gpu_now, sizeof(gpu_now), "GPU %d %%   |   %d \xC2\xB0" "C", panel_info::live.gpu_load,
                        panel_info::live.gpu_temperature);
          body.Text(kPanelRight - 18.f, card_y + 72.f, 12.f, skin.text_secondary, gpu_now, 1.f);
        }

        // Make it faster: the step that pays most, while DLSS 5 takes a large
        // share of the frame.  Measured 2026-10-26 (RTX 4090, 2560x1600,
        // Present): every pass costs the same (11.7 ms for two, 5.8 for one),
        // and each has about 2.4 ms that no resolution removes, so the working
        // resolution pays down to 67 % (3.7 ms) and little below (50 %: 3.0,
        // 33 %: 2.7).
        if (enabled.load() && gpu_ms > 0.f && frame_ms > 0.f && gpu_ms / frame_ms >= 0.45f) {
          const int passes = static_cast<int>(std::lround(kSetStackPasses.Get()));
          constexpr const char* kPassShares[] = {"", "", "half", "a third", "a quarter"};
          char tip[96] = "";
          if (passes > 1 && passes < static_cast<int>(std::size(kPassShares))) {
            std::snprintf(tip, sizeof(tip), "1 pass instead of %d: DLSS 5 costs about %s as much", passes,
                          kPassShares[passes]);
          } else if (!nr_follow_input_res.load() && nr_resolution_scale.load() > kResolutionPresets[1].scale + 0.005f) {
            std::snprintf(tip, sizeof(tip), "Speed Quality (67 %%): DLSS 5 costs about a third less");
          } else if (!swg_turbo.load() && kSetHookPoint.Get() != 1.f && kSetDetailStability.Get() != 1.f) {
            std::snprintf(tip, sizeof(tip), "Turbo: DLSS 5 on every second frame, up to twice the FPS");
          }
          if (tip[0] != '\0') {
            const float tip_center = flow.Row(34.f);
            body.Text(kPanelLeft, tip_center, 13.f, skin.text_secondary, tip);
            const float faster_x = kPanelRight - 170.f;
            if (body.Hit("##sp_faster", faster_x, tip_center - 17.f, 170.f, 34.f)) {
              if (passes > 1) {
                kSetStackPasses.Commit(1.f);
              } else if (nr_resolution_scale.load() > kResolutionPresets[1].scale + 0.005f) {
                apply_speed(1);
              } else {
                swg_turbo = true;
                reshade::set_config_value(nullptr, kSimplePanelSection, "Turbo", true);
              }
              Log(reshade::log::level::info, std::string("simple panel: make it faster (") + tip + ")");
            }
            body.Rect(faster_x, tip_center - 17.f, 170.f, 34.f, radius, skin.accent,
                      (ImGui::IsItemHovered() ? 1.f : 0.85f));
            body.Text(faster_x + 85.f, tip_center, 14.f, skin.on_accent, "Make it faster", 0.5f, true);
          }
        }

        // Credit where it is due, in both views.
        center = flow.Row(14.f);
        body.Text((kPanelLeft + kPanelRight) * 0.5f, center, 12.f, skin.text_secondary,
                  "Powered by ReShade by crosire   |   RenoDX   |   NVIDIA DLSS", 0.5f);
        body.Hit("##sp_powered", kPanelLeft + 120.f, center - 8.f, kPanelRight - kPanelLeft - 240.f, 16.f);
        PanelTooltip(skin, unit,
                     "This panel and DLSS 5 run inside ReShade, the free post-processing injector by crosire"
                     " (reshade.me). Thank you! Credits: Advanced > Credits.");

        if (simple_panel_advanced) {
          // ---- Advanced: the expert controls ----
          flow.Section("MODEL");
          constexpr const char* kDetailStabilityModes[] = {"Auto", "Off", "Always"};
          flow.SettingChoice("Stability", kSetDetailStability, kDetailStabilityModes,
                             "Detail stability: keeps fine detail from boiling. Auto is recommended.");
          flow.SettingSwitch("Character", kSetAutoMask,
                             "Character mask: lets the model find people, so Skin applies to their skin."
                             " It also shifts brightness by about 2 percent.");
          ImGui::BeginDisabled(kSetAutoMask.Get() == 0.f);
          center = flow.Row(24.f);
          flow.Label("##sp_skin_label", center, "Skin",
                     "How much the model reworks skin (needs Character): 0 % is the least, 100 % is stock.");
          float skin_value = kSetSkinStructure.Get();
          if (skin_value < 0.f) skin_value = 1.f;  // stored "stock" acts as 1
          if (flow.Slider("##sp_skin", center, &skin_value, 0.f, 1.f, "%.0f %%", 100.f)) {
            if (slider_pending != &kSetSkinStructure) SettleSlider(true);
            kSetSkinStructure.Store(skin_value);
            slider_pending = &kSetSkinStructure;
          }
          ImGui::EndDisabled();
          flow.SettingSwitch("HUD fix", kSetUiCorrection,
                             "The model's UI correction. Leave it off unless the HUD looks wrong with DLSS 5.");

          flow.Section("PERFORMANCE");
          constexpr const char* kHookPoints[] = {"Upscaled", "Render", "Present"};
          flow.SettingChoice("Runs on", kSetHookPoint, kHookPoints,
                             "Where DLSS 5 runs. Upscaled (recommended): on the game's DLSS output, before SWG"
                             " draws the HUD. Render: on the image before DLSS upscales it. Present: on the"
                             " finished frame, HUD included.");
          // Measured 2026-10-26 (RTX 4090, 2560x1600): SWG evaluates DLSS
          // twice per frame into alternating outputs, so Render ran NR twice -
          // 22.4 ms and 37 fps against Present's 11.7 ms and 61 fps.
          if (kSetHookPoint.Get() == 1.f) {
            flow.Note("SWG runs DLSS twice per frame, so Render can cost twice as much as Upscaled or Present.",
                      true);
          }
          if (flow.SwitchRow("##sp_follow", "Match game", nr_follow_input_res.load(),
                             "Works at the game's own render resolution instead of a share of the output.")) {
            nr_follow_input_res = !nr_follow_input_res.load();
            CommitResolutionMode(nr_follow_input_res.load() ? 1 : 2);
          }
          ImGui::BeginDisabled(nr_follow_input_res.load());
          center = flow.Row(24.f);
          flow.Label("##sp_res_label", center, "Resolution", "DLSS 5's working resolution, as a share of the full one.");
          float resolution = nr_resolution_scale.load();
          // Written live: the present path's contract debounce settles a drag
          // into one rebuild, as in the full panel.
          if (flow.Slider("##sp_resolution", center, &resolution, 0.33f, 1.f, "%.0f %%", 100.f)) {
            nr_resolution_scale = resolution;
            kSetResolutionScale.Persist();
          }
          ImGui::EndDisabled();
          constexpr const char* kPassCounts[] = {"1", "2", "3", "4"};
          flow.SettingChoice("Passes", kSetStackPasses, kPassCounts,
                             "How many times DLSS 5 runs on each frame. Every extra pass costs a full pass.", 1.f);
          flow.SettingSwitch("Cost meter", kSetCostMeter, "Measures what DLSS 5 costs (the bar above).");


          flow.Section("COLOUR & TONE");
          flow.SettingSwitch("Adjust look", kSetLookMode,
                             "Reshapes what DLSS 5 returned, live. The sliders below need it.");
          ImGui::BeginDisabled(kSetLookMode.Get() == 0.f);
          flow.SettingSlider("Edit strength", kSetLookStrength, 0.f, 2.f, "%.0f %%", 100.f,
                             "Scales the whole change DLSS 5 made.");
          flow.SettingSlider("Brighten", kSetLookBrighten, 0.f, 2.f, "%.0f %%", 100.f,
                             "How much of the model's brightening is kept.");
          flow.SettingSlider("Darken", kSetLookDarken, 0.f, 2.f, "%.0f %%", 100.f,
                             "How much of the model's darkening is kept.");
          flow.SettingSlider("Colour", kSetLookColour, 0.f, 2.f, "%.0f %%", 100.f,
                             "How far the model moves colours towards or away from grey.");
          flow.SettingSlider("Hue shift", kSetLookHue, 0.f, 2.f, "%.0f %%", 100.f,
                             "How far the model turns hues (its tint).");
          flow.SettingSlider("Shadows", kSetLookShadows, 0.f, 2.f, "%.0f %%", 100.f,
                             "Scales the change where the picture is dark.");
          flow.SettingSlider("Midtones", kSetLookMidtones, 0.f, 2.f, "%.0f %%", 100.f,
                             "Scales the change in the midtones.");
          flow.SettingSlider("Highlights", kSetLookHighlights, 0.f, 2.f, "%.0f %%", 100.f,
                             "Scales the change where the picture is bright.");
          flow.SettingSlider("Broad tone", kSetLookTone, 0.f, 2.f, "%.0f %%", 100.f,
                             "Scales the model's broad lighting change.");
          flow.SettingSlider("Fine detail", kSetLookDetail, 0.f, 2.f, "%.0f %%", 100.f,
                             "Scales the model's small-scale change.");
          flow.SettingSlider("Halo fix", kSetLookHalo, 0.f, 1.f, "%.0f %%", 100.f,
                             "Reduces the dark halos DLSS 5 can leave next to bright areas.");
          constexpr const char* kStabilizeModes[] = {"Off", "Static", "Motion"};
          flow.SettingChoice("Smoothing", kSetLookStabilize, kStabilizeModes,
                             "Smooths the model's broad change over time.");
          ImGui::BeginDisabled(kSetLookStabilize.Get() == 0.f);
          flow.SettingSlider("Smooth time", kSetLookStabilizeMs, 10.f, 250.f, "%.0f ms", 1.f,
                             "How long the smoothing remembers: longer is steadier and slower.");
          ImGui::EndDisabled();
          ImGui::EndDisabled();

          flow.Section("PC & GAME");
          {
            const panel_info::Static& fixed = panel_info::fixed;
            const panel_info::Live& live = panel_info::live;
            char text[160];
            const auto gb = [&text](const char* format, double first, double second = 0.0) {
              std::snprintf(text, sizeof(text), format, first, second);
              return std::string(text);
            };
            std::string gpu = fixed.gpu;
            if (live.vram_total_gb > 0.0) gpu += gb(" (%.0f GB)", live.vram_total_gb);
            flow.Info("Graphics", gpu);
            flow.Info("Driver", fixed.driver);
            if (live.gpu_load >= 0) {
              std::snprintf(text, sizeof(text), "%d \xC2\xB0" "C   |   %d %% load   |   %.0f W   |   %d MHz",
                            live.gpu_temperature, live.gpu_load, live.gpu_watts, live.gpu_clock);
              flow.Info("GPU now", text);
              flow.Info("Video memory", gb("%.1f of %.1f GB in use", live.vram_used_gb, live.vram_total_gb));
            }
            flow.Info("Processor", fixed.cpu);
            std::snprintf(text, sizeof(text), "%u cores, %u threads   |   %.0f %% load", fixed.cores, fixed.threads,
                          (std::max)(0.f, live.cpu_load));
            flow.Info("Cores", text);
            std::snprintf(text, sizeof(text), "%.1f of %.0f GB in use   |   SWG %.1f GB", live.ram_used_gb,
                          fixed.ram_gb, live.game_gb);
            flow.Info("Memory", text);
            flow.Info("Windows", fixed.windows);
            const ImVec2 output = ImGui::GetIO().DisplaySize;
            std::snprintf(text, sizeof(text), "%.0f x %.0f   |   DLSS 5 works at %u x %u", output.x, output.y,
                          last_input_width.load(), last_input_height.load());
            flow.Info("Picture", text);
            flow.Info("Versions", "DLSS " + fixed.dlss + "   |   ReShade " + fixed.reshade);

            // One click for a support post: everything above as text.
            const float copy_center = flow.Row(34.f);
            const bool copied_recently = ImGui::GetTime() < simple_panel_copied_until;
            if (body.Hit("##sp_copy_info", kPanelLeft, copy_center - 17.f, 260.f, 34.f)) {
              std::snprintf(text, sizeof(text), "%.0f x %.0f, DLSS 5 at %u x %u", output.x, output.y,
                            last_input_width.load(), last_input_height.load());
              const std::string report =
                  "DLSS 5 for SWG Restoration " + std::string(patch_notes::kReleases[0].version) + " (engine "
                  + kAddonVersion + ")\n"
                  + "Graphics: " + gpu + ", driver " + fixed.driver + "\n"
                  + "Processor: " + fixed.cpu + " (" + std::to_string(fixed.cores) + " cores, "
                  + std::to_string(fixed.threads) + " threads)\n"
                  + "Memory: " + gb("%.0f GB", fixed.ram_gb) + "\n"
                  + "Windows: " + fixed.windows + "\n"
                  + "Picture: " + text + "\n"
                  + "DLSS " + fixed.dlss + ", NR runtime " + NrRuntimeVersionText() + ", ReShade " + fixed.reshade
                  + "\n" + "Status: " + card.title + "\n";
              ImGui::SetClipboardText(report.c_str());
              simple_panel_copied_until = ImGui::GetTime() + 2.0;
            }
            body.Rect(kPanelLeft, copy_center - 17.f, 260.f, 34.f, radius,
                      (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
            body.Text(kPanelLeft + 130.f, copy_center, 14.f, (copied_recently ? skin.good : skin.text),
                      (copied_recently ? "Copied" : "Copy to clipboard"), 0.5f);
          }

          flow.Section("SYSTEM");
          if (flow.SwitchRow("##sp_home", "Home key", simple_panel_reshade_on_home,
                             "On: Home opens ReShade's own menu again. Off: Home opens this panel.")) {
            simple_panel_reshade_on_home = !simple_panel_reshade_on_home;
            reshade::set_config_value(nullptr, kSimplePanelSection, "ReShadeMenuOnHome", simple_panel_reshade_on_home);
          }
          flow.Note(simple_panel_reshade_on_home ? "Home opens ReShade's menu" : "Home opens this panel");
          char keys[96];
          std::snprintf(keys, sizeof(keys), "DLSS 5 on / off anywhere in the game: %s",
                        VirtualKeyName(toggle_hotkey.load()).c_str());
          center = flow.Row(16.f);
          body.Text(kPanelLeft, center, 13.f, skin.text_secondary, keys);
          center = flow.Row(34.f);
          const bool reset_armed = ImGui::GetTime() < simple_panel_reset_armed_until;
          if (body.Hit("##sp_reset", kPanelLeft, center - 17.f, 260.f, 34.f)) {
            if (reset_armed) {
              ResetToDefaults(runtime);
              simple_panel_reset_armed_until = 0.0;
            } else {
              simple_panel_reset_armed_until = ImGui::GetTime() + 3.0;
            }
          }
          body.Rect(kPanelLeft, center - 17.f, 260.f, 34.f, radius,
                    (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
          body.Text(kPanelLeft + 130.f, center, 14.f, (reset_armed ? skin.bad : skin.text),
                    (reset_armed ? "Click again to reset everything" : "Reset all settings"), 0.5f);
          center = flow.Row(16.f);
          body.Text(kPanelLeft, center, 13.f, skin.text, card.title, 0.f, true);
          flow.y += body.Paragraph(kPanelLeft, flow.y - 4.f, kPanelRight - kPanelLeft, 12.f, skin.text_secondary,
                                   card.body);
          char versions[128];
          std::snprintf(versions, sizeof(versions), "SWG edition %s (engine %s)   |   NR runtime %s",
                        patch_notes::kReleases[0].version, kAddonVersion, NrRuntimeVersionText());
          center = flow.Row(16.f);
          body.Text(kPanelLeft, center, 12.f, skin.text_secondary, versions);

          flow.Section("PATCH NOTES");
          for (const patch_notes::Release& release : patch_notes::kReleases) {
            const float title_center = flow.Row(18.f);
            const float version_width = body.Text(kPanelLeft, title_center, 16.f, skin.accent, release.version, 0.f, true);
            body.Text(kPanelLeft + version_width + 10.f, title_center, 13.f, skin.text_secondary, release.date);
            flow.y -= 4.f;
            patch_note_lines(release.notes);
            flow.y += 8.f;
          }

          flow.Section("CREDITS");
          const auto credit = [&](const char* name, const char* by, const char* text) {
            const float title_center = flow.Row(18.f);
            const float name_width = body.Text(kPanelLeft, title_center, 16.f, skin.accent, name, 0.f, true);
            body.Text(kPanelLeft + name_width + 10.f, title_center, 13.f, skin.text_secondary, by);
            flow.y += body.Paragraph(kPanelLeft, flow.y - 6.f, kPanelRight - kPanelLeft, 13.f, skin.text, text);
          };
          credit("ReShade", "by crosire",
                 "Everything here runs inside ReShade, the free post-processing injector by crosire: it hooks the"
                 " game, carries the DLSS 5 add-on, draws this very window and keeps it all stable. Years of work"
                 " that the whole modding community builds on. Without ReShade none of this would exist - thank"
                 " you, crosire!");
          center = flow.Row(34.f);
          if (body.Hit("##sp_reshade_site", kPanelLeft, center - 17.f, 260.f, 34.f)) {
            ShellExecuteW(nullptr, L"open", L"https://reshade.me", nullptr, nullptr, SW_SHOWNORMAL);
          }
          PanelTooltip(skin, unit, "Opens reshade.me in your browser.");
          body.Rect(kPanelLeft, center - 17.f, 260.f, 34.f, radius,
                    (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
          body.Text(kPanelLeft + 130.f, center, 14.f, skin.accent, "Visit reshade.me", 0.5f, true);
          credit("RenoDX DLSS 5 add-on", "open source (MIT License)",
                 "The engine that drives DLSS 5 in this game, built on RenoDX by Carlos Lopez. The SWG edition"
                 " adds this panel on top of it.");
          credit("NVIDIA", "DLSS",
                 "The DLSS 5 Neural Rendering model and the DLSS the game already uses.");
          credit("SWG Restoration", "the team",
                 "For keeping Star Wars Galaxies alive - and for adding DLSS to it.");
          credit("This panel", "Prock",
                 "Made with love by Prock, a SWG Restoration fan, for the community. Fan-made and unofficial.");
        }
        SettleSlider(false);

        simple_panel_body_height = flow.y + 4.f;
        // The drawn rows as the child's content, so it scrolls over them.
        ImGui::SetCursorScreenPos(body.origin);
        ImGui::Dummy(ImVec2(kPanelWidth * unit, simple_panel_body_height * unit));
      }
      ImGui::EndChild();

      // ---- footer: Advanced / Close, hotkey, skins, credit ----
      const float button_y = kHeaderHeight + body_visible + 12.f;
      const float button_width = (kPanelRight - kPanelLeft - 12.f) / 2.f;
      if (paint.Hit("##sp_advanced", kPanelLeft, button_y, button_width, 36.f)) {
        simple_panel_advanced = !simple_panel_advanced;
        reshade::set_config_value(nullptr, kSimplePanelSection, "Advanced", simple_panel_advanced);
      }
      if (ImGui::IsItemHovered()) {
        paint.Rect(kPanelLeft, button_y, button_width, 36.f, radius, skin.accent, 25.f / 255.f);
      }
      paint.Outline(kPanelLeft, button_y, button_width, 36.f, radius, skin.accent, 1.4f, 190.f / 255.f);
      paint.Text(kPanelLeft + button_width * 0.5f, button_y + 18.f, 15.f, skin.accent,
                 (simple_panel_advanced ? "Simple view" : "Advanced..."), 0.5f, true);
      const float close_x = kPanelLeft + button_width + 12.f;
      if (paint.Hit("##sp_close", close_x, button_y, button_width, 36.f)) {
        close = true;
        close_how = "Close button";
      }
      paint.Rect(close_x, button_y, button_width, 36.f, radius,
                 (ImGui::IsItemHovered() ? skin.control_hover : skin.control));
      paint.Text(close_x + button_width * 0.5f, button_y + 18.f, 15.f, skin.text, "Close", 0.5f);

      const float footer_y = button_y + 36.f + 25.f;
      paint.Text(kPanelLeft, footer_y, 12.f, skin.text_secondary, "Home  or  Ctrl+Shift+D  opens and closes this");
      const float credit_width = paint.Text(kPanelRight, footer_y, 12.f, skin.text_secondary, "made by Prock", 1.f);
      paint.Hit("##sp_made_by", kPanelRight - credit_width, footer_y - 8.f, credit_width, 16.f);
      PanelTooltip(skin, unit,
                   "Made by Prock, a SWG Restoration fan. Powered by ReShade by crosire and the RenoDX DLSS 5"
                   " add-on.");
      const float dots_right = kPanelRight - credit_width - 24.f;
      for (int i = 0; i < static_cast<int>(std::size(kPanelSkins)); ++i) {
        const int slot = static_cast<int>(std::size(kPanelSkins)) - 1 - i;
        const float dot_x = dots_right - 7.f - static_cast<float>(i) * 22.f;
        ImGui::PushID(slot);
        if (paint.Hit("##sp_skin", dot_x - 9.f, footer_y - 9.f, 18.f, 18.f) && slot != simple_panel_skin) {
          simple_panel_skin = slot;
          reshade::set_config_value(nullptr, kSimplePanelSection, "Skin", static_cast<uint32_t>(slot));
          Log(reshade::log::level::info, std::string("simple panel skin: ") + kPanelSkins[slot].name);
        }
        const std::string skin_tip = std::string("Skin: ") + kPanelSkins[slot].name;
        PanelTooltip(skin, unit, skin_tip.c_str());
        ImGui::PopID();
        paint.Circle(dot_x, footer_y, 6.f, kPanelSkins[slot].accent);
        if (slot == simple_panel_skin) paint.Ring(dot_x, footer_y, 9.f, skin.text, 1.5f);
      }
      paint.Text(dots_right - 3.f * 22.f + 4.f, footer_y, 12.f, skin.text_secondary, "Skin", 1.f);
    }
    ImGui::End();
  }
  simple_panel_popup_was_open = popup_open;

  if (close) CloseSimplePanel(close_how);
}
