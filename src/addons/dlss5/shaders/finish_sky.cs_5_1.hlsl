#include "finish_common.hlsli"

// Protect sky (1.4.2), the first finish pass: where the game's depth holds no
// surface - the sky, and in space the whole backdrop of nebulae and stars -
// the picture as it was before DLSS 5 (Original).  On a starfield the model
// invented a maze of blotches, at one pass faint, at four glaring (2026-11-08,
// Prock's screenshots over Dantooine); ships, stations, asteroids and the land
// keep DLSS 5.  The same value goes into Source, so sharpening, the bloom and
// the light read the protected sky as the composite does.

[numthreads(8, 8, 1)]
void main(uint3 dispatch_id : SV_DispatchThreadID) {
  const uint2 pixel = dispatch_id.xy;
  if (any(pixel >= FullSize)) return;
  // The sky's share of the depth texels around the pixel, half a render
  // texel each way: the edge one render texel soft, so a render grid coarser
  // than the picture leaves no stairs.
  const float2 centre = float2(pixel) + 0.5;
  const float2 reach = 0.5 * float2(FullSize) / float2(DepthSize);
  float sky = 0.0;
  [unroll]
  for (uint corner = 0; corner < 4; ++corner) {
    const float2 offset = float2((corner & 1u) != 0u ? reach.x : -reach.x, (corner & 2u) != 0u ? reach.y : -reach.y);
    sky += SampleViewDepth(clamp(centre + offset, 0.0, float2(FullSize) - 0.5)) > 0.0 ? 0.0 : 0.25;
  }
  if (sky <= 0.0) return;
  const float4 picture = Picture[pixel];
  const float4 protected_value = float4(lerp(picture.rgb, Original[pixel].rgb, sky), picture.a);
  Picture[pixel] = protected_value;
  Source[pixel] = protected_value;
}
