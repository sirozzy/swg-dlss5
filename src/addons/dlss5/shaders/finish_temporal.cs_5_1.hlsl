#include "finish_common.hlsli"

// The light's temporal filter, one thread per half-resolution cell: the
// previous frame's filtered light, fetched where the motion vectors say this
// surface was, clipped to this frame's local spread and blended toward this
// frame's trace.  A history tap whose depth does not match is a surface that
// was not there (a disocclusion): it is left out, and with no tap left the
// cell starts over from this frame.

[numthreads(8, 8, 1)]
void main(uint3 dispatch_id : SV_DispatchThreadID) {
  const uint2 cell = dispatch_id.xy;
  if (any(cell >= Size)) return;
  const float4 current = Raw[cell];
  const float depth = ViewDepth[cell];

  float4 mean = 0.0;
  float4 square = 0.0;
  for (int y = -1; y <= 1; ++y) {
    for (int x = -1; x <= 1; ++x) {
      const float4 value = Raw[clamp(int2(cell) + int2(x, y), 0, int2(HalfSize) - 1)];
      mean += value;
      square += value * value;
    }
  }
  mean /= 9.0;
  const float4 spread = 1.5 * sqrt(max(square / 9.0 - mean * mean, 0.0));

  float4 result = current;
  if ((Flags & kFlagHistory) != 0u && depth > 0.0) {
    // DLSS motion vectors point to the PREVIOUS position: previous =
    // current + MV (DLSS Programming Guide, section 3.6).
    const float2 center = CellCentre(cell);
    float2 previous = center;
    if ((Flags & kFlagMotion) != 0u) {
      const uint2 texel = MotionBase
          + min(uint2(center * float2(MotionGrid) / float2(FullSize)), MotionGrid - 1u);
      previous += Motion.Load(int3(texel, 0)) * MotionScale;
    }
    const float2 previous_cell = CellAt(previous);
    const int2 base = int2(floor(previous_cell));
    const float2 f = previous_cell - float2(base);
    float4 history = 0.0;
    float weight = 0.0;
    for (int tap_y = 0; tap_y <= 1; ++tap_y) {
      for (int tap_x = 0; tap_x <= 1; ++tap_x) {
        const int2 tap = base + int2(tap_x, tap_y);
        if (any(tap < 0) || any(tap >= int2(HalfSize))) continue;
        const float tap_depth = PreviousDepth[tap];
        if (abs(tap_depth - depth) > 0.1 * depth) continue;
        const float tap_weight = (tap_x != 0 ? f.x : 1.0 - f.x) * (tap_y != 0 ? f.y : 1.0 - f.y);
        history += History[tap] * tap_weight;
        weight += tap_weight;
      }
    }
    if (weight > 0.05) {
      history = clamp(history / weight, mean - spread, mean + spread);
      result = lerp(history, current, Alpha);
    }
  }
  Accumulated[cell] = result;
}
