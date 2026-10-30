#include "finish_common.hlsli"

// The wake, one thread per half-resolution cell: a height field on the water
// that whatever stands or moves in it disturbs and the wave equation
// spreads.  The field travels with the scene - the previous frame's, fetched
// where the motion vectors say the surface was - so rings stay where they
// were made as the camera moves, and the shore (no water) absorbs them.
//
// Something stands in the water where the scene's depth meets the water's,
// on a surface that stands across the water - legs, bodies, reeds; the shore
// lies along it and does not count.  Only what moves through the water
// pushes it: contact where, along the motion vectors, nothing stood for a
// while (SWG's own character carries the camera's vectors, so walking makes
// it new where it steps).  Each cell remembers its contact for a moment, so
// a reed's flickering edges and swaying blades stay one standing thing, and
// water just come into view has no past to be new against.  Standing
// things leave the water calm: reeds and plants stirred it everywhere and
// rang it as the camera turned (2026-10-30, Naboo).

// Speeds in view units (the near plane is 1) per second.
static const float kWakeSpeed = 2.0;
static const float kWakeDamping = 1.2;   // per second
// 0.08 left no wake a swimmer could see (2026-10-30, Naboo).
static const float kWakePush = 0.25;     // per 60th of a second, in cell sizes
// Seconds a cell remembers what stood in it: a cattail's stem sways in and
// out of its cells for longer than half a second, and rang the water as it
// stood (2026-10-30, Naboo); something moving still finds fresh water ahead.
static const float kContactMemory = 3.0;
// A wake is a near thing: past about 12 m to 24 m nothing pushes, where a
// reed's swaying blades are a cell wide and flicker in and out of it.
static const float kWakeNearEnd = 40.0;   // view units, about a third of a metre each
static const float kWakeFarEnd = 80.0;

// The view-space normal of the water (from its depth) or of the scene at a
// picture position, facing the camera.
float3 FacingNormal(float2 position, float step, bool water) {
  const float depth = water ? SampleWaterDepth(position) : SampleViewDepth(position);
  const float right = water ? SampleWaterDepth(position + float2(step, 0.0)) : SampleViewDepth(position + float2(step, 0.0));
  const float down = water ? SampleWaterDepth(position + float2(0.0, step)) : SampleViewDepth(position + float2(0.0, step));
  const float3 centre = ViewPosition(position, depth);
  float3 normal = normalize(cross(ViewPosition(position + float2(0.0, step), down) - centre,
                                  ViewPosition(position + float2(step, 0.0), right) - centre));
  if (dot(normal, centre) > 0.0) normal = -normal;
  return normal;
}

[numthreads(8, 8, 1)]
void main(uint3 dispatch_id : SV_DispatchThreadID) {
  const uint2 cell = dispatch_id.xy;
  if (any(cell >= Size)) return;
  const float2 scale = float2(FullSize) / float2(HalfSize);
  const float2 position = (float2(cell) + 0.5) * scale;
  const float surface = SampleWaterDepth(position);
  const float scene = SampleViewDepth(position);
  if (surface <= 0.0) {
    Wake[cell] = float4(0.0, 0.0, 0.0, scene);
    return;
  }

  float contact = 0.0;
  if (scene > 0.0 && abs(scene - surface) < 0.04 * surface) {
    const float facing = abs(dot(FacingNormal(position, scale.x, true), FacingNormal(position, scale.x, false)));
    // Only what lies flat along the water is ground: the shore and the
    // shallows' bed.  A swimmer's body lies along it too, but rounded
    // (0.35 to 0.7 left no contact for a swimmer at all).
    contact = 1.0 - smoothstep(0.9, 0.98, facing);
  }

  // DLSS motion vectors point to the PREVIOUS position (Programming Guide 3.6).
  float2 previous = position;
  if ((Flags & kFlagMotion) != 0u) {
    const uint2 texel = MotionBase + min(uint2(position * float2(MotionGrid) / float2(FullSize)), MotionGrid - 1u);
    previous += Motion.Load(int3(texel, 0)) * MotionScale;
  }
  const float2 previous_cell = previous / scale - 0.5;
  float4 history = 0.0;
  float neighbours = 0.0;
  const bool tracked = (Flags & kFlagWakeHistory) != 0u && all(previous_cell >= -0.5)
      && all(previous_cell <= float2(HalfSize) - 0.5);
  if (tracked) {
    history = WakeBetween(WakePrevious, previous_cell);
    neighbours = WakeBetween(WakePrevious, previous_cell + float2(1.0, 0.0)).r
        + WakeBetween(WakePrevious, previous_cell - float2(1.0, 0.0)).r
        + WakeBetween(WakePrevious, previous_cell + float2(0.0, 1.0)).r
        + WakeBetween(WakePrevious, previous_cell - float2(0.0, 1.0)).r;
  } else {
    neighbours = 4.0 * history.r;
  }

  // The wave step, one a frame of a fixed length (a 60th of a second): the
  // scheme assumes every step as long as the last, and the frame's own
  // length - Turbo alternates it - grew a band of water at one distance into
  // rings out of nothing (2026-10-30, Naboo).  A fixed speed on the water is
  // fewer cells per step far off; well below the scheme's limit (0.7 of a
  // cell) the nearest water runs a little slow, and no wave is let grow past
  // a few cells high.
  const float step_seconds = 1.0 / 60.0;
  const float cell_size = 2.0 * TanHalfFovY * surface / float(HalfSize.y);
  const float courant = min(kWakeSpeed * step_seconds / cell_size, 0.5);
  float height = (2.0 * history.r - history.g + courant * courant * (neighbours - 4.0 * history.r))
      * exp(-kWakeDamping * step_seconds);
  const float remembered = history.b * exp(-FrameSeconds / kContactMemory);
  if (tracked && contact > 0.5 && remembered < 0.2) {
    height -= contact * (1.0 - smoothstep(kWakeNearEnd, kWakeFarEnd, surface)) * kWakePush * cell_size;
  }
  height = isfinite(height) ? clamp(height, -3.0 * cell_size, 3.0 * cell_size) : 0.0;
  Wake[cell] = float4(height, history.r, tracked ? max(contact, remembered) : contact, scene);
}
