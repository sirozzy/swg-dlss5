/*
 * Copyright (C) 2026
 * SPDX-License-Identifier: MIT
 */

// Finish stage (SWG edition 1.2): what the finished SDR picture gets after
// DLSS 5 and before the copy back - bounce light and contact shadows from the
// game's DLSS depth and motion vectors, bloom, Clarity, sharpening, vibrance
// and a vignette (shaders/finish_common.hlsli has the methods).  At the
// Upscaled hook point that is before SWG draws its HUD, which stays as it is.
//
// This header is the stage's API boundary, as look_stage.hpp is the look's:
// the root signature, the constants the shaders read, and the dispatch
// recording.  Resources, their states and the descriptor heap belong to the
// caller (dlssnr.hpp's workset).

#pragma once

#include <d3d12.h>

#include <algorithm>
#include <cmath>
#include <cstdint>

namespace renodx::addons::dlss5::finish {

// Constants.Flags bits; equal to finish_common.hlsli.
constexpr uint32_t kFlagHistory = 1u << 0;
constexpr uint32_t kFlagMotion = 1u << 1;
constexpr uint32_t kFlagDepthInverted = 1u << 2;
constexpr uint32_t kFlagBounce = 1u << 3;
constexpr uint32_t kFlagChain = 1u << 4;
constexpr uint32_t kFlagWater = 1u << 5;
constexpr uint32_t kFlagWake = 1u << 6;         // the wake runs this frame
constexpr uint32_t kFlagWakeHistory = 1u << 7;  // and continues the last frame's
constexpr uint32_t kFlagAnchor = 1u << 8;         // the water's anchor runs this frame
constexpr uint32_t kFlagAnchorHistory = 1u << 9;  // and ran the last frame too
constexpr uint32_t kFlagTranslucent = 1u << 10;   // t3 holds this frame's translucent depth
constexpr uint32_t kFlagSky = 1u << 11;           // Protect sky runs: t4 holds the picture before DLSS 5

// Constants.View; equal to finish_common.hlsli.
constexpr uint32_t kViewFinal = 0;
constexpr uint32_t kViewLight = 1;
constexpr uint32_t kViewOcclusion = 2;
constexpr uint32_t kViewDepth = 3;
constexpr uint32_t kViewNormals = 4;
constexpr uint32_t kViewWake = 5;  // the wake's contact and waves: needs Water wake, not Bounce light

// finish_bloom's Constants.Mode; equal to finish_bloom.cs_5_1.hlsl.
constexpr uint32_t kModePrefilter = 0;
constexpr uint32_t kModeDown = 1;
constexpr uint32_t kModeUp = 2;

constexpr uint32_t kChainLevels = 6;

// Root parameters.
enum : uint32_t {
  kRootSurfaces = 0,     // u0..u13: kUav* below
  kRootPicture = 1,      // u14: the finished picture, rewritten in place
  kRootSource = 2,       // u15: what the composite reads around a pixel
  kRootChainSource = 3,  // u16: the chain level a pass reads
  kRootChainTarget = 4,  // u17: the chain level a pass writes
  kRootDepth = 5,        // t0: one view of the depth ring, or a null view
  kRootMotion = 6,       // t1: one view of the motion ring, or a null view
  kRootWater = 7,        // t2, t3: this frame's copies of SWG's water and translucent depth, or a null view
  kRootOriginal = 8,     // t4: the picture before DLSS 5 (Protect sky), or a null view
  kRootConstants = 9,    // b0: Constants
  kRootParameterCount = 10,
};

// A surfaces table, relative to its base.  The workset writes two, with the
// ping-pong halves swapped, so a frame binds the one whose kUavViewDepth,
// kUavAccumulated and kUavWake it writes.  The chain's levels are in it
// only to be bound one at a time (kRootChainSource, kRootChainTarget): FXC
// merges the stores of an indexed UAV array into a store to its first
// element.
enum : uint32_t {
  kUavRaw = 0,            // half res, RGBA16F: rgb light, a visibility
  kUavViewDepth = 1,      // half res, R32F: this frame's linear view depth
  kUavPreviousDepth = 2,  // the other half of that pair
  kUavAccumulated = 3,    // half res, RGBA16F: this frame's filtered light
  kUavHistory = 4,        // the other half of that pair
  kUavChain = 5,          // kChainLevels levels, RGBA16F: rgb bloom, a luminance
  // half res, RGBA16F: the wake's water height, the height a frame before,
  // the memory of something standing in the water, and the scene's view
  // depth there
  kUavWake = kUavChain + kChainLevels,
  kUavWakePrevious,       // the other half of that pair
  // 4x1, RGBA32F, the same surface in both tables: the water's anchor
  // (finish_anchor), the water's plane, the turn and step into the world, the
  // anchor's estimate of SWG's field of view and the far view, eased
  kUavAnchor,
  kUavCount,
};

// cbuffer FinishConstants, dword for dword.
struct Constants {
  uint32_t size[2];
  uint32_t full_size[2];
  uint32_t half_size[2];
  uint32_t depth_base[2];
  uint32_t depth_size[2];
  uint32_t motion_base[2];
  uint32_t motion_grid[2];
  float motion_scale[2];
  uint32_t flags;
  uint32_t frame_index;
  float tan_half_fov_y;
  float aspect;
  float radius;
  float thickness;
  float bounce;
  float occlusion;
  float bounce_saturation;
  float alpha;
  uint32_t view;
  uint32_t level;
  float bloom;
  float clarity;
  float vibrance;
  uint32_t mode;
  float sharpen;
  float vignette;
  uint32_t water_size[2];
  float water_reflections;
  float water_ripples;
  float water_blur;
  float time;
  float water_tint;
  float water_wake;
  float frame_seconds;
  float brightness;
  float warmth;
  float water_murk;
};
static_assert(
    sizeof(Constants) == 46 * sizeof(uint32_t),
    "the finish root signature declares exactly 46 32-bit constants");

// The player's values (the simple panel's rows).  Every default leaves the
// picture as DLSS 5 made it.
struct Settings {
  bool bounce_light = false;
  float bounce = 1.f;
  float occlusion = 1.f;
  float radius = 0.06f;       // of the picture height
  float thickness = 0.05f;    // of the view depth
  float bounce_saturation = 1.f;
  float fov_y_degrees = 60.f;  // SWG does not hand DLSS its camera
  uint32_t view = kViewFinal;
  float bloom = 0.f;
  float clarity = 0.f;
  float sharpen = 0.f;
  float vibrance = 1.f;
  float vignette = 0.f;
  float brightness = 1.f;  // the whole picture, in linear light
  float warmth = 0.f;      // -1 moonlight blue .. +1 lamplight amber
  float water_reflections = 0.f;
  float water_ripples = 0.f;
  float water_blur = 0.6f;  // reflections only: it shows nothing alone
  float water_tint = 0.f;
  float water_wake = 0.f;
  float water_murk = 0.f;  // milky water: how much of the bottom it hides
  // 1.4.2: the sky as SWG drew it, without DLSS 5 (on unless the player turns it off).
  float protect_sky = 1.f;
};

// Anything to do on the water: reflections, ripples or tint read SWG's water depth.
inline bool WaterWanted(const Settings& s) {
  return s.water_reflections > 0.f || s.water_ripples > 0.f || s.water_tint > 0.f || s.water_wake > 0.f
      || s.water_murk > 0.f;
}

inline bool ChainWanted(const Settings& s) { return s.bloom > 0.f || s.clarity > 0.f; }

// Anything to do at all: otherwise the stage records nothing.
inline bool Wanted(const Settings& s) {
  return s.bounce_light || ChainWanted(s) || s.sharpen > 0.f || s.vibrance != 1.f || s.vignette > 0.f
      || s.brightness != 1.f || s.warmth != 0.f || WaterWanted(s);
}

// Per-frame inputs the settings cannot know.
struct Frame {
  uint32_t width = 0;
  uint32_t height = 0;
  bool depth = false;  // the game's depth is bound: bounce light can run
  uint32_t depth_base[2] = {0, 0};
  uint32_t depth_size[2] = {1, 1};
  bool depth_inverted = false;
  bool history_valid = false;
  bool motion = false;
  float motion_scale[2] = {0.f, 0.f};  // motion texel -> picture pixels
  uint32_t motion_base[2] = {0, 0};
  uint32_t motion_grid[2] = {1, 1};
  uint32_t frame_index = 0;
  // This frame's copy of SWG's water depth is bound (WaterCapture), at this size.
  bool water = false;
  uint32_t water_size[2] = {1, 1};
  // The translucent depth beside it was copied this frame too.
  bool translucent = false;
  float time_seconds = 0.f;
  // The wake: this frame's length, and whether its surfaces hold the last
  // frame's water.
  float frame_seconds = 1.f / 60.f;
  bool wake_history = false;
  // The ripples' anchor ran the last frame: it follows the camera from there.
  bool anchor_history = false;
  // The picture before DLSS 5 is bound (t4): Protect sky can run.  Never
  // without DLSS 5, where there is nothing to undo.
  bool original = false;
};

// The blend toward a frame's trace where the history holds: about ten frames
// of samples, each frame's pattern turned (finish_trace's FrameIndex).
constexpr float kAlpha = 0.1f;

inline uint32_t HalfExtent(uint32_t extent) { return (extent + 1) / 2; }

inline uint32_t ChainExtent(uint32_t half_extent, uint32_t level) {
  return std::max((half_extent + (1u << level) - 1) >> level, 1u);
}

inline Constants MakeConstants(const Settings& s, const Frame& f) {
  constexpr float kDegrees = 3.14159265f / 180.f;
  const bool bounce = s.bounce_light && f.depth;
  return {
      .size = {f.width, f.height},
      .full_size = {f.width, f.height},
      .half_size = {HalfExtent(f.width), HalfExtent(f.height)},
      .depth_base = {f.depth_base[0], f.depth_base[1]},
      .depth_size = {std::max(f.depth_size[0], 1u), std::max(f.depth_size[1], 1u)},
      .motion_base = {f.motion_base[0], f.motion_base[1]},
      .motion_grid = {std::max(f.motion_grid[0], 1u), std::max(f.motion_grid[1], 1u)},
      .motion_scale = {f.motion_scale[0], f.motion_scale[1]},
      .flags = (bounce && f.history_valid ? kFlagHistory : 0u) | (f.motion ? kFlagMotion : 0u)
               | (f.depth_inverted ? kFlagDepthInverted : 0u) | (bounce ? kFlagBounce : 0u)
               | (ChainWanted(s) ? kFlagChain : 0u)
               | (WaterWanted(s) && f.water && f.depth ? kFlagWater : 0u)
               | (s.water_wake > 0.f && f.water && f.depth ? kFlagWake : 0u)
               | (s.water_wake > 0.f && f.water && f.depth && f.wake_history ? kFlagWakeHistory : 0u)
               | (WaterWanted(s) && f.water && f.depth && f.translucent ? kFlagTranslucent : 0u)
               | (WaterWanted(s) && f.water && f.depth ? kFlagAnchor : 0u)
               | (WaterWanted(s) && f.water && f.depth && f.anchor_history ? kFlagAnchorHistory : 0u)
               | (s.protect_sky > 0.f && f.original && f.depth ? kFlagSky : 0u),
      .frame_index = f.frame_index,
      .tan_half_fov_y = std::tan(std::clamp(s.fov_y_degrees, 20.f, 120.f) * 0.5f * kDegrees),
      .aspect = static_cast<float>(f.width) / static_cast<float>(std::max(f.height, 1u)),
      .radius = s.radius,
      .thickness = s.thickness,
      .bounce = s.bounce,
      .occlusion = s.occlusion,
      .bounce_saturation = s.bounce_saturation,
      .alpha = kAlpha,
      .view = (bounce || s.view == kViewWake) ? s.view : kViewFinal,
      .level = 0,
      .bloom = s.bloom,
      .clarity = s.clarity,
      .vibrance = s.vibrance,
      .mode = kModePrefilter,
      .sharpen = s.sharpen,
      .vignette = s.vignette,
      .water_size = {std::max(f.water_size[0], 1u), std::max(f.water_size[1], 1u)},
      .water_reflections = s.water_reflections,
      .water_ripples = s.water_ripples,
      .water_blur = s.water_blur,
      .time = f.time_seconds,
      .water_tint = s.water_tint,
      .water_wake = s.water_wake,
      .frame_seconds = f.frame_seconds,
      .brightness = s.brightness,
      .warmth = s.warmth,
      .water_murk = s.water_murk,
  };
}

// Builds and serializes the finish root signature.  `serialize` is the
// caller's D3D12SerializeRootSignature (the addon resolves it at runtime).
inline HRESULT SerializeRootSignature(
    PFN_D3D12_SERIALIZE_ROOT_SIGNATURE serialize,
    ID3DBlob** blob,
    ID3DBlob** errors) {
  D3D12_DESCRIPTOR_RANGE ranges[kRootConstants]{};
  ranges[kRootSurfaces] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_UAV, .NumDescriptors = kUavCount,
                           .BaseShaderRegister = 0};
  ranges[kRootPicture] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_UAV, .NumDescriptors = 1,
                          .BaseShaderRegister = kUavCount};
  ranges[kRootSource] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_UAV, .NumDescriptors = 1,
                         .BaseShaderRegister = kUavCount + 1};
  ranges[kRootChainSource] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_UAV, .NumDescriptors = 1,
                              .BaseShaderRegister = kUavCount + 2};
  ranges[kRootChainTarget] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_UAV, .NumDescriptors = 1,
                              .BaseShaderRegister = kUavCount + 3};
  ranges[kRootDepth] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_SRV, .NumDescriptors = 1,
                        .BaseShaderRegister = 0};
  ranges[kRootMotion] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_SRV, .NumDescriptors = 1,
                         .BaseShaderRegister = 1};
  ranges[kRootWater] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_SRV, .NumDescriptors = 2,
                        .BaseShaderRegister = 2};
  ranges[kRootOriginal] = {.RangeType = D3D12_DESCRIPTOR_RANGE_TYPE_SRV, .NumDescriptors = 1,
                           .BaseShaderRegister = 4};
  D3D12_ROOT_PARAMETER parameters[kRootParameterCount]{};
  for (uint32_t table = 0; table < kRootConstants; ++table) {
    parameters[table].ParameterType = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE;
    parameters[table].DescriptorTable.NumDescriptorRanges = 1;
    parameters[table].DescriptorTable.pDescriptorRanges = &ranges[table];
  }
  parameters[kRootConstants].ParameterType = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;
  parameters[kRootConstants].Constants.Num32BitValues = sizeof(Constants) / 4;
  parameters[kRootConstants].Constants.ShaderRegister = 0;
  D3D12_ROOT_SIGNATURE_DESC desc{};
  desc.NumParameters = kRootParameterCount;
  desc.pParameters = parameters;
  return serialize(&desc, D3D_ROOT_SIGNATURE_VERSION_1, blob, errors);
}

struct Pipeline {
  ID3D12RootSignature* root_signature = nullptr;
  ID3D12PipelineState* trace = nullptr;
  ID3D12PipelineState* temporal = nullptr;
  ID3D12PipelineState* bloom = nullptr;
  ID3D12PipelineState* wake = nullptr;
  ID3D12PipelineState* anchor = nullptr;
  ID3D12PipelineState* composite = nullptr;
  ID3D12PipelineState* sky = nullptr;
};

// Everything the finish dispatches bind; every table must be valid.
struct Bindings {
  ID3D12DescriptorHeap* heap = nullptr;
  uint32_t descriptor_size = 0;            // the heap's increment: a chain level's view
  D3D12_GPU_DESCRIPTOR_HANDLE surfaces{};  // this frame's kUav* table
  D3D12_GPU_DESCRIPTOR_HANDLE picture{};
  D3D12_GPU_DESCRIPTOR_HANDLE source{};    // a copy of the picture, or the picture itself
  D3D12_GPU_DESCRIPTOR_HANDLE depth{};
  D3D12_GPU_DESCRIPTOR_HANDLE motion{};
  D3D12_GPU_DESCRIPTOR_HANDLE water{};
  D3D12_GPU_DESCRIPTOR_HANDLE original{};  // the picture before DLSS 5, or a null view
};

// Every finish pass reads what the previous one wrote through UAVs only, so
// a global UAV barrier orders them, and the first orders them after the
// codec's writes to the picture (and the caller's copy of it).
inline void UavBarrierAll(ID3D12GraphicsCommandList* list) {
  D3D12_RESOURCE_BARRIER barrier{};
  barrier.Type = D3D12_RESOURCE_BARRIER_TYPE_UAV;
  list->ResourceBarrier(1, &barrier);
}

// Protect sky first, then the light's trace and filter, the chain down and
// back up, the wake and the ripples' anchor, then the composite at the
// picture's resolution, which rewrites the picture in place (it stays in UAV
// state).  Without `effects` (Protect sky alone) the composite has nothing
// to do and is left out.
inline void Record(
    ID3D12GraphicsCommandList* list, const Pipeline& pipeline,
    const Bindings& bindings, Constants constants, bool effects) {
  UavBarrierAll(list);
  ID3D12DescriptorHeap* heaps[] = {bindings.heap};
  list->SetDescriptorHeaps(1, heaps);
  list->SetComputeRootSignature(pipeline.root_signature);
  list->SetComputeRootDescriptorTable(kRootSurfaces, bindings.surfaces);
  list->SetComputeRootDescriptorTable(kRootPicture, bindings.picture);
  list->SetComputeRootDescriptorTable(kRootSource, bindings.source);
  list->SetComputeRootDescriptorTable(kRootDepth, bindings.depth);
  list->SetComputeRootDescriptorTable(kRootMotion, bindings.motion);
  list->SetComputeRootDescriptorTable(kRootWater, bindings.water);
  list->SetComputeRootDescriptorTable(kRootOriginal, bindings.original);
  const auto chain_level = [&](uint32_t level) {
    D3D12_GPU_DESCRIPTOR_HANDLE view = bindings.surfaces;
    view.ptr += static_cast<uint64_t>(bindings.descriptor_size) * (kUavChain + level);
    return view;
  };
  // Valid in every pass; the composite reads level 0.
  const auto bind_chain = [&](uint32_t source_level, uint32_t target_level) {
    list->SetComputeRootDescriptorTable(kRootChainSource, chain_level(source_level));
    list->SetComputeRootDescriptorTable(kRootChainTarget, chain_level(target_level));
  };
  bind_chain(0, 0);
  const auto dispatch = [&](ID3D12PipelineState* program, uint32_t width, uint32_t height,
                            uint32_t group) {
    constants.size[0] = width;
    constants.size[1] = height;
    list->SetComputeRoot32BitConstants(kRootConstants, sizeof(Constants) / 4, &constants, 0);
    list->SetPipelineState(program);
    list->Dispatch((width + group - 1) / group, (height + group - 1) / group, 1);
    UavBarrierAll(list);
  };
  const uint32_t half_width = constants.half_size[0];
  const uint32_t half_height = constants.half_size[1];
  if ((constants.flags & kFlagSky) != 0u) {
    dispatch(pipeline.sky, constants.full_size[0], constants.full_size[1], 8);
  }
  if ((constants.flags & kFlagBounce) != 0u) {
    dispatch(pipeline.trace, half_width, half_height, 8);
    dispatch(pipeline.temporal, half_width, half_height, 8);
  }
  if ((constants.flags & kFlagChain) != 0u) {
    for (uint32_t level = 0; level < kChainLevels; ++level) {
      constants.level = level;
      constants.mode = (level == 0 ? kModePrefilter : kModeDown);
      bind_chain(level == 0 ? 0 : level - 1, level);
      dispatch(pipeline.bloom, ChainExtent(half_width, level), ChainExtent(half_height, level), 8);
    }
    for (uint32_t level = kChainLevels - 1; level-- > 0;) {
      constants.level = level;
      constants.mode = kModeUp;
      bind_chain(level + 1, level);
      dispatch(pipeline.bloom, ChainExtent(half_width, level), ChainExtent(half_height, level), 8);
    }
    bind_chain(0, 0);
  }
  if ((constants.flags & kFlagWake) != 0u) {
    dispatch(pipeline.wake, half_width, half_height, 8);
  }
  if ((constants.flags & kFlagAnchor) != 0u) {
    dispatch(pipeline.anchor, 1, 1, 1);  // one group samples the whole picture
  }
  if (effects) {
    dispatch(pipeline.composite, constants.full_size[0], constants.full_size[1], 16);
  }
}

}  // namespace renodx::addons::dlss5::finish
