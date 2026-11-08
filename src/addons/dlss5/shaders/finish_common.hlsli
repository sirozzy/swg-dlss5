// Finish stage (SWG edition 1.2, finish_stage.hpp): what the picture gets
// after DLSS 5 and before the copy back - at Upscaled, before SWG draws its
// HUD.  Bounce light and contact shadows (finish_trace, finish_temporal), a
// blur chain that carries the bloom and Clarity's local mean (finish_bloom),
// all mixed into the picture with vibrance by finish_composite.  The trace
// follows Therrien, Levesque and Gilet 2023, "Screen Space Indirect Lighting
// with Visibility Bitmask".
//
// The depth is the game's projection with an unknown near plane, so view
// space is known up to scale: every length below is relative to the view
// depth or to the picture height, never absolute.

#include "codec_math.hlsli"
#include "vk_binding.hlsli"

// Root parameter 0: the stage's surfaces, all resting in UNORDERED_ACCESS.
// Two tables swap the ping-pong halves of the light's pairs.
RWTexture2D<float4> Raw : register(u0);          // half res: this frame's trace, rgb light, a visibility
RWTexture2D<float> ViewDepth : register(u1);     // half res: this frame's linear view depth
RWTexture2D<float> PreviousDepth : register(u2);
RWTexture2D<float4> Accumulated : register(u3);  // half res: this frame's filtered light
RWTexture2D<float4> History : register(u4);      // and the previous frame's
// u5..u10 in the table are the blur chain's levels (half res and five
// halvings: rgb bloom, a luminance), which no shader indexes: FXC merged the
// branches' stores into one store to level 0 (2026-10-29, a 1280x800 ghost
// of the coarser levels in the picture's top-left quarter).  Each pass binds
// the two it needs instead, root parameters 3 and 4.
RWTexture2D<float4> ChainSource : register(u16);  // the level a pass reads
RWTexture2D<float4> ChainTarget : register(u17);  // the level a pass writes
// u11/u12 in the table: the wake (finish_wake), half res - water height,
// the height a frame before, the memory of something standing in the water
// (0..1), and the scene's view depth there - this frame's and the previous
// frame's.
RWTexture2D<float4> Wake : register(u11);
RWTexture2D<float4> WakePrevious : register(u12);
// u13 in the table: the water's anchor (finish_anchor), 4x1 - the water's
// plane at the last frame it ran (up, the camera's height above it; 0 for
// none), the turn and step that carry the plane's coordinates into the
// world's (turn, step, 1 once set), its estimate of SWG's field of view
// (tangent, 1 once set, the Camera FOV tangent it started from), and the far
// view the water mirrors where its ray finds nothing, eased over time (rgb,
// 1 once set).  One surface, in both tables.
RWTexture2D<float4> Anchor : register(u13);
// Root parameter 1: the finished picture (sRGB-encoded SDR), which every
// pass may read and the composite rewrites in place.
RWTexture2D<float4> Picture : register(u14);
// Root parameter 2: a copy of it taken before the stage, which the
// composite's sharpening reads around each pixel while the picture is being
// rewritten - or, without sharpening, the picture itself.
RWTexture2D<float4> Source : register(u15);
// Root parameters 5 and 6: the game's DLSS depth and motion vectors (a null
// view where the frame has none).
Texture2D<float> Depth : register(t0);
Texture2D<float2> Motion : register(t1);
// Root parameter 7: this frame's copy of SWG's water depth - its water
// surface's device depth, in the same projection as Depth, 0 where there is
// no water (dlssnr.hpp, WaterCapture).
Texture2D<float> WaterDepth : register(t2);
// And of SWG's translucent depth: what SWG draws after the water without
// writing the scene's depth - plants above all - in the same projection, 0
// where there is none.  The water's effects stay off what stands in front
// of it (2026-10-30: they lay over a fern and the reeds).
Texture2D<float> TranslucentDepth : register(t3);
// The picture as it was before DLSS 5, encoded as Picture is: Protect sky's
// (finish_sky), a null view where it does not run.
Texture2D<float4> Original : register(t4);

// 46 root constants; finish::Constants in finish_stage.hpp mirrors it.
PUSH_CONSTANTS(FinishConstants) {
  uint2 Size;          // this dispatch's grid
  uint2 FullSize;      // the picture
  uint2 HalfSize;      // the light's surfaces and the chain's first level
  uint2 DepthBase;     // the depth's subrect on the render grid
  uint2 DepthSize;
  uint2 MotionBase;
  uint2 MotionGrid;
  float2 MotionScale;  // motion texel -> picture pixels toward the previous position
  uint Flags;          // kFlag* below
  uint FrameIndex;     // turns the trace's sampling pattern every frame
  float TanHalfFovY;
  float Aspect;
  float Radius;        // the trace's reach, a fraction of the picture height
  float Thickness;     // the assumed depth of every surface, a fraction of its view depth
  float Bounce;        // indirect light strength
  float Occlusion;     // ambient occlusion exponent, 0 = off
  float BounceSaturation;  // the bounce light's colour, 1 = as gathered
  float Alpha;         // the blend toward this frame where the light's history holds
  uint View;           // kView* below
  uint Level;          // the chain level finish_bloom writes
  float BloomStrength;
  float Clarity;       // local contrast exponent, 0 = off
  float Vibrance;      // 1 = the colours as they are
  uint Mode;           // finish_bloom's kMode*
  float Sharpen;       // 0 = off
  float Vignette;      // darkening at the corners, 0 = off
  uint2 WaterSize;
  float WaterReflections;  // 0 = off
  float WaterRipples;      // 0 = off
  float WaterBlur;         // the reflections' blur, 0 = a mirror
  float Time;              // seconds, wrapping hourly: the ripples' animation
  float WaterTint;         // deep water near the camera (kWaterAbsorption), 0 = SWG's own water
  float WaterWake;         // the waves of what moves in the water, 0 = off
  float FrameSeconds;      // this frame's length: the wake's step
  float Brightness;        // the whole picture in linear light, 1 = as it is
  float Warmth;            // -1 moonlight blue .. +1 lamplight amber, 0 = as it is
  float WaterMurk;         // milky water, 0 = SWG's clear water
};

static const uint kFlagHistory = 1u << 0;
static const uint kFlagMotion = 1u << 1;
static const uint kFlagDepthInverted = 1u << 2;
static const uint kFlagBounce = 1u << 3;  // trace and filter ran: mix the light in
static const uint kFlagChain = 1u << 4;   // the chain ran: bloom and Clarity
static const uint kFlagWater = 1u << 5;   // WaterDepth holds this frame's water
static const uint kFlagWake = 1u << 6;    // the wake ran this frame
static const uint kFlagWakeHistory = 1u << 7;  // WakePrevious holds the last frame's
static const uint kFlagSky = 1u << 11;          // finish_sky runs: Original is bound
static const uint kFlagTranslucent = 1u << 10;  // TranslucentDepth holds this frame's
static const uint kFlagAnchor = 1u << 8;         // the anchor ran this frame
static const uint kFlagAnchorHistory = 1u << 9;  // and it ran the last frame too

static const uint kViewFinal = 0u;
static const uint kViewLight = 1u;
static const uint kViewOcclusion = 2u;
// Diagnostics: what the game's depth holds - whether a surface is in it at
// all (SWG's water, for reflections) and how flat it is.
static const uint kViewDepth = 3u;
static const uint kViewNormals = 4u;
// What the wake sees: where something stands in the water (red, fading as
// it is remembered) and the waves it made (green up, blue down).
static const uint kViewWake = 5u;

static const uint kChainLevels = 6;
// Clarity's mean gathers chain levels 1 to 3 (about 8 to 32 picture pixels):
// the structure of a surface, not the light of the scene.  Level 0, the
// pixel's own 2x2, made a third of the mean the pixel itself, and Clarity
// barely showed (2026-10-29).
static const uint kClarityFirst = 1;
static const uint kClarityLast = 3;
static const uint kClarityLevels = kClarityLast - kClarityFirst + 1;

static const float kPi = 3.14159265;

// Linear view depth with the near plane at 1, for reverse-Z and standard
// projections with a distant far plane; 0 is the sky (infinitely far).
float LinearDepth(float device_depth) {
  const float d = (Flags & kFlagDepthInverted) != 0u ? device_depth : 1.0 - device_depth;
  return d > 1e-7 ? 1.0 / d : 0.0;
}

// The depth texel under a picture position (pixels, continuous), on the
// depth's grid.
uint2 DepthTexel(float2 picture_position) {
  return min(uint2(picture_position * float2(DepthSize) / float2(FullSize)), DepthSize - 1u);
}

// The view depth under a picture position.
float SampleViewDepth(float2 picture_position) {
  return LinearDepth(Depth.Load(int3(DepthBase + DepthTexel(picture_position), 0)));
}

// The water surface's view depth under a picture position, 0 for none.
float SampleWaterDepth(float2 picture_position) {
  const uint2 texel = min(uint2(picture_position * float2(WaterSize) / float2(FullSize)), WaterSize - 1u);
  return LinearDepth(WaterDepth.Load(int3(texel, 0)));
}

// What translucent stands under a picture position: its view depth, 0 for
// none.  Its copy is the water's size.
float SampleTranslucentDepth(float2 picture_position) {
  const uint2 texel = min(uint2(picture_position * float2(WaterSize) / float2(FullSize)), WaterSize - 1u);
  return LinearDepth(TranslucentDepth.Load(int3(texel, 0)));
}

// View space: x right, y up, z into the screen.
float3 ViewPosition(float2 picture_position, float view_depth) {
  const float2 ndc = picture_position / float2(FullSize) * 2.0 - 1.0;
  return float3(ndc.x * TanHalfFovY * Aspect, -ndc.y * TanHalfFovY, 1.0) * view_depth;
}

// The scene's point under a picture position: its depth texel's, at the
// texel's own centre (0 for the sky).  A ray through the position itself
// met that depth up to a texel off - on a surface slanting right or down
// every sample stood out of it, and a sample in the centre's own texel lay
// across the screen: ceilings and roof undersides shaded themselves to half
// (2026-10-29).
float3 ScenePoint(float2 picture_position) {
  const uint2 texel = DepthTexel(picture_position);
  return ViewPosition((float2(texel) + 0.5) * float2(FullSize) / float2(DepthSize),
                      LinearDepth(Depth.Load(int3(DepthBase + texel, 0))));
}

// The light's half-resolution cells (finish_trace, finish_temporal): a
// cell's sample is the picture pixel right and below its 2x2 block's
// middle, so at the picture's resolution its depth texel's centre.
float2 CellCentre(uint2 cell) {
  return (float2(cell) + 0.75) * float2(FullSize) / float2(HalfSize);
}

// CellCentre's inverse: where a picture position lies between the cells'
// samples (each at an integer).
float2 CellAt(float2 picture_position) {
  return picture_position * float2(HalfSize) / float2(FullSize) - 0.75;
}

// ViewPosition's inverse: where a view-space point (or a direction, for its
// vanishing point) lands in the picture, in pixels.  `tangent_scale` is
// (TanHalfFovY * Aspect, TanHalfFovY).
float2 PicturePosition(float3 view_position, float2 tangent_scale) {
  return (float2(view_position.x, -view_position.y) / (view_position.z * tangent_scale) * 0.5 + 0.5)
      * float2(FullSize);
}

// One of sixteen points across the picture's top - the far view the water
// mirrors where its ray finds nothing (finish_composite, finish_anchor) - its
// colour weighted down where bright (Karis), so a lamp or a lit building
// passing one does not brighten all the water, and that weight.
float4 HorizonTap(uint column) {
  const float2 at = float2((float(column) + 0.5) / 16.0 * float(FullSize.x),
                           (column % 2u == 0u ? 0.05 : 0.12) * float(FullSize.y));
  const float3 tap = SrgbDecode(Source[uint2(at)].rgb);
  const float weight = 1.0 / (1.0 + 4.0 * Luminance(tap));
  return float4(tap * weight, weight);
}

// A wake field between its cells (centres at integer positions).
float4 WakeBetween(RWTexture2D<float4> field, float2 cell_position) {
  const float2 corner = floor(cell_position);
  const int2 base = int2(corner);
  const float2 f = cell_position - corner;
  const int2 last = int2(HalfSize) - 1;
  const float4 top = lerp(field[clamp(base, 0, last)], field[clamp(base + int2(1, 0), 0, last)], f.x);
  const float4 bottom =
      lerp(field[clamp(base + int2(0, 1), 0, last)], field[clamp(base + int2(1, 1), 0, last)], f.x);
  return lerp(top, bottom, f.y);
}

// Jimenez 2014's interleaved gradient noise, 0..1.
float GradientNoise(float2 pixel) {
  return frac(52.9829189 * frac(dot(pixel, float2(0.06711056, 0.00583715))));
}

uint2 ChainSize(uint level) {
  return max((HalfSize + (1u << level) - 1u) >> level, 1u);
}

// Bilinear between ChainSource's texels (chain level `level`), at a position
// in its texels (centres at +0.5).
float4 ChainSourceAt(uint level, float2 position) {
  const float2 corner = position - 0.5;
  const int2 base = int2(floor(corner));
  const float2 f = corner - float2(base);
  const int2 last = int2(ChainSize(level)) - 1;
  const float4 top = lerp(ChainSource[clamp(base, 0, last)], ChainSource[clamp(base + int2(1, 0), 0, last)], f.x);
  const float4 bottom =
      lerp(ChainSource[clamp(base + int2(0, 1), 0, last)], ChainSource[clamp(base + int2(1, 1), 0, last)], f.x);
  return lerp(top, bottom, f.y);
}
