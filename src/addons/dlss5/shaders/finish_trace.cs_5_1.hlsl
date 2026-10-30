#include "finish_common.hlsli"

// The light trace, one thread per half-resolution cell: the visibility
// bitmask of Therrien et al. 2023.  Each slice through the view direction
// splits the hemisphere around the normal into 32 sectors; a sample covers
// the sectors between its front face and its back face (the front pushed
// Thickness away from the camera), and the sectors it is the first to cover
// receive its colour as light.  What no sample covers is open sky: the
// visibility.  Few samples a frame, turned every frame: gi_temporal sums them.

static const uint kSlices = 2;
static const uint kSteps = 8;  // per side of a slice
// SWG's view unit is about a third of a metre (2026-10-29: Prock's
// character, 666 pixels tall at view depth 9.5 under 60 degrees).  Contact
// shadows and bounce light are near things: the reach on the surface stops
// at about 1.3 m and a sample's assumed depth at about 0.6 m, so far off the
// trace narrows to a few pixels - a share of the picture height reached
// metres there, and a distant canopy shaded itself whole (Kachirho's haze
// at 77 %).
static const float kMaxReach = 4.0;      // view units
static const float kMaxThickness = 2.0;  // view units

// The sectors between two horizons, both 0..1 across the hemisphere.  A
// sector counts once a quarter of it is covered: a sample in the surface's
// own plane, a rounding inside its edge, took the edge sector whole (6 % of
// a flat ground's sky).
uint SectorBits(float lower, float upper) {
  const uint first = min(uint(saturate(lower) * 32.0), 31u);
  const uint count = min(uint(ceil(saturate(upper - lower) * 32.0 - 0.25)), 32u - first);
  const uint run = count >= 32u ? 0xFFFFFFFFu : (1u << count) - 1u;  // 0 for no sector
  return run << first;
}

[numthreads(8, 8, 1)]
void main(uint3 dispatch_id : SV_DispatchThreadID) {
  const uint2 cell = dispatch_id.xy;
  if (any(cell >= Size)) return;
  const float2 scale = float2(FullSize) / float2(HalfSize);
  const float2 center = CellCentre(cell);
  // Every point at its depth texel's centre (ScenePoint).
  const float3 position = ScenePoint(center);
  const float depth = position.z;
  ViewDepth[cell] = depth;
  if (depth <= 0.0) {
    Raw[cell] = float4(0.0, 0.0, 0.0, 1.0);
    return;
  }
  const float3 view = normalize(-position);

  // The normal from the depth: on each axis the neighbour nearer in depth,
  // so a silhouette takes its own side's slope, not the jump behind it.
  const float3 right = ScenePoint(center + float2(scale.x, 0.0));
  const float3 left = ScenePoint(center - float2(scale.x, 0.0));
  const float3 down = ScenePoint(center + float2(0.0, scale.y));
  const float3 up = ScenePoint(center - float2(0.0, scale.y));
  const float3 along_x = abs(right.z - position.z) < abs(position.z - left.z) ? right - position : position - left;
  const float3 along_y = abs(down.z - position.z) < abs(position.z - up.z) ? down - position : position - up;
  float3 normal = normalize(cross(along_y, along_x));
  if (dot(normal, view) < 0.0) normal = -normal;

  const float rotation = GradientNoise(float2(cell) + float(FrameIndex % 64u) * float2(47.0, 17.0));
  const float jitter = GradientNoise(float2(cell.yx) + float(FrameIndex % 64u) * float2(13.0, 31.0));
  // One picture pixel at this depth, in view units: what bounds the reach in
  // view space, so a distant foreground object does not shadow the surface.
  const float pixel_size = 2.0 * TanHalfFovY * depth / float(FullSize.y);
  const float reach = max(min(Radius * float(FullSize.y), kMaxReach / pixel_size), 4.0);
  const float max_distance = 2.0 * reach * pixel_size;
  const float thickness = min(Thickness * depth, kMaxThickness);

  float3 light = 0.0;
  float visibility = 0.0;
  for (uint slice = 0; slice < kSlices; ++slice) {
    const float angle = (float(slice) + rotation) * kPi / float(kSlices);
    const float2 direction = float2(cos(angle), sin(angle));  // picture pixels, y down
    const float3 direction_view = float3(direction.x, -direction.y, 0.0);
    const float3 ortho = direction_view - dot(direction_view, view) * view;
    const float3 axis = normalize(cross(direction_view, view));
    const float3 projected = normal - axis * dot(normal, axis);
    const float projected_length = max(length(projected), 1e-4);
    const float normal_sign = dot(ortho, projected) < 0.0 ? -1.0 : 1.0;
    const float normal_angle = normal_sign * acos(saturate(dot(projected, view) / projected_length));

    uint occluded = 0u;
    for (int side = -1; side <= 1; side += 2) {
      for (uint tap = 0; tap < kSteps; ++tap) {
        float t = (float(tap) + jitter) / float(kSteps);
        t *= t;
        // At least a cell apart: nearer, a sample sat inside the normal's
        // own two-pixel span, above the chord of a branch or trunk.
        const float2 sample_position =
            center + direction * float(side) * max(t * reach, scale.x * float(tap + 1));
        if (any(sample_position < 0.0) || any(sample_position >= float2(FullSize))) break;
        const float3 sample_point = ScenePoint(sample_position);
        if (sample_point.z <= 0.0) continue;  // the sky neither lights nor occludes
        const float3 delta = sample_point - position;
        const float gap = length(delta);
        if (gap < 1e-5 || gap > max_distance) continue;
        // Front and back horizon as angles from the view, signed toward the
        // side (normal_angle's sign), then across the hemisphere around the
        // normal: its edges (0 and 1) are the surface's own plane.  Signed
        // against the side, a tilted surface mirrored about the view: what
        // lay below the ground covered the sky, what stood beyond went
        // uncounted, and every slanted surface darkened (2026-10-29: the
        // whole of Kachirho at 44 % with Contact shadow 150 %).
        float2 horizons = float2(dot(delta / gap, view), dot(normalize(delta - view * thickness), view));
        horizons = acos(clamp(horizons, -1.0, 1.0));
        horizons = saturate((float(side) * horizons - normal_angle + 0.5 * kPi) / kPi);
        horizons = side > 0 ? horizons.xy : horizons.yx;
        const uint covered = SectorBits(horizons.x, horizons.y);
        const uint first_covered = covered & ~occluded;
        occluded |= covered;
        if (first_covered != 0u) {
          const float3 sample_light = SrgbDecode(Source[uint2(sample_position)].rgb);
          light += float(countbits(first_covered)) / 32.0 * saturate(dot(normal, delta / gap))
              * sample_light;
        }
      }
    }
    visibility += 1.0 - float(countbits(occluded)) / 32.0;
  }
  Raw[cell] = float4(light / float(kSlices), visibility / float(kSlices));
}
