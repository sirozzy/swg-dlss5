#include "finish_common.hlsli"

// Where the lake is under the camera, one group for the whole picture: the
// ripples' anchor.  The ripples are noise on the water's plane, in the
// plane's coordinates relative to the camera (finish_composite); this pass
// follows the camera's turns and steps across the plane from frame to frame
// and keeps their sum (Anchor), which carries those coordinates into the
// world's - the ripples hold still on the lake as the camera turns and walks
// (2026-10-29: they turned and travelled along).  SWG does not hand DLSS
// its camera, so the motion is the scene's own:
//
// The plane is fit to SWG's water depth over a grid of the picture: the
// normal (up, facing the camera) and the camera's height above it.  Every
// grid point of the lake's bed seen through the water stands still and keeps
// its height below the water; its motion vector says where the last frame saw it, and the last
// frame's plane at that height places it there in the last frame's
// coordinates.  The turn and step that best carry this frame's coordinates
// onto the last's (Procrustes, reweighted three times so what moves on its
// own - a creature, the player - drops out) is this frame's motion.  Pitch
// and the camera's height do not move a point's place on the plane, so
// looking down or a step up the bank does not slide the ripples.  Water far
// off is too little of the picture for its bed to bear the motion: then the
// rest of the scene bears it, its ground and buildings past what sways or
// walks close to the camera (2026-10-31: riding toward a far lake, the
// ripples rode along until it came close).
//
// All of it rests on SWG's field of view, which SWG does not hand over
// either: at a wrong one no turn and step fit, and the ripples turned a
// little along with the camera, the most far out (2026-10-29, at Camera FOV
// 84).  So the anchor keeps its own estimate, starting at Camera FOV: each
// frame it fits the motion at the estimate and a step either side, and
// while the camera turns - a step does not tell fields of view apart -
// moves a tenth of the way toward where the motion vectors are missed
// least.

static const uint kThreads = 256;  // 16x16
static const uint kGrid = 32;      // 32x32 grid points, four per thread
static const uint kPoints = 4;
static const float kFovStep = 0.05;    // the candidates either side, in log tangent
static const float kFovGain = 0.1;
static const float kTurning = 0.0015;  // radians a frame: about 5 degrees a second at 60 fps
static const float kSupport = 24.0;    // the grid points a motion needs
// View depth (near plane 1) the rest of the scene counts from: about three
// times the third-person camera's distance to the player, past the player,
// their mount and the grass and reeds swaying around them.
static const float kGroundNear = 30.0;
// Seconds the far view the water mirrors takes to follow a turn: the water's
// colour drifts with the camera instead of flickering.
static const float kHorizonEase = 0.4;

groupshared float4 g_first[kThreads];
groupshared float4 g_second[kThreads];

// The group's sums of `first` and `second`, in every thread.
void GroupSum(uint index, float4 first, float4 second, out float4 first_sum, out float4 second_sum) {
  g_first[index] = first;
  g_second[index] = second;
  [unroll]
  for (uint stride = kThreads / 2u; stride > 0u; stride >>= 1u) {
    GroupMemoryBarrierWithGroupSync();
    if (index < stride) {
      g_first[index] += g_first[index + stride];
      g_second[index] += g_second[index + stride];
    }
  }
  GroupMemoryBarrierWithGroupSync();
  first_sum = g_first[0];
  second_sum = g_second[0];
  GroupMemoryBarrierWithGroupSync();
}

float2 Rotate(float2 value, float angle) {
  const float c = cos(angle);
  const float s = sin(angle);
  return float2(c * value.x - s * value.y, s * value.x + c * value.y);
}

// ViewPosition at a field of view's `tangent` (TanHalfFovY's).
float3 ViewAt(float2 position, float view_depth, float tangent) {
  const float2 ndc = position / float2(FullSize) * 2.0 - 1.0;
  return float3(ndc.x * tangent * Aspect, -ndc.y * tangent, 1.0) * view_depth;
}

// A plane (up, the camera's height above it) seen at one field of view's
// tangent, at another's: view x and y scale with the tangent.
float4 PlaneAt(float4 plane, float from_tangent, float to_tangent) {
  const float3 up = float3(plane.xy * (from_tangent / to_tangent), plane.z);
  const float scale = length(up);
  return float4(up / scale, plane.w / scale);
}

// The plane's axes, as finish_composite's: the camera's right laid on the
// plane, and toward the camera along it.
void PlaneAxes(float3 up, out float3 across, out float3 along) {
  across = normalize(float3(1.0, 0.0, 0.0) - up * up.x);
  along = cross(up, across);
}

// The water's normal at a picture position, facing the camera, from the
// water on all four sides of it; 0 where it does not reach them.
float3 WaterNormal(float2 position, float3 centre, float tangent) {
  const float reach = 4.0;
  const float right = SampleWaterDepth(position + float2(reach, 0.0));
  const float left = SampleWaterDepth(position - float2(reach, 0.0));
  const float down = SampleWaterDepth(position + float2(0.0, reach));
  const float up = SampleWaterDepth(position - float2(0.0, reach));
  float3 normal = 0.0;
  if (min(min(right, left), min(down, up)) > 0.0) {
    const float3 along_x = ViewAt(position + float2(reach, 0.0), right, tangent)
        - ViewAt(position - float2(reach, 0.0), left, tangent);
    const float3 along_y = ViewAt(position + float2(0.0, reach), down, tangent)
        - ViewAt(position - float2(0.0, reach), up, tangent);
    normal = normalize(cross(along_y, along_x));
    if (dot(normal, centre) > 0.0) normal = -normal;
  }
  return normal;
}

// This frame's motion over the plane at a field of view's `tangent`: the
// turn and step that carry this frame's plane coordinates onto the last
// frame's, the points that bore it, and how far the motion vectors miss the
// fit in picture pixels (the mean of log(1 + (miss / 1.5 px)^2)) - least at
// the field of view SWG draws with.
void FitMotion(uint index, float tangent, float4 plane, float4 last_plane, bool follows,
               float2 positions[kPoints], float depths[kPoints], float2 previous[kPoints],
               out float turn, out float2 shift, out float support, out float cost) {
  float3 across;
  float3 along;
  PlaneAxes(plane.xyz, across, along);
  float3 last_across;
  float3 last_along;
  PlaneAxes(last_plane.xyz, last_across, last_along);
  float2 now[kPoints];
  float2 before[kPoints];
  float rise[kPoints];     // a point's height above the water
  float spread[kPoints];   // its expected misfit, in view units
  float weights[kPoints];
  [unroll]
  for (uint c = 0; c < kPoints; ++c) {
    now[c] = 0.0;
    before[c] = 0.0;
    rise[c] = 0.0;
    spread[c] = 1.0;
    weights[c] = 0.0;
    if (follows && depths[c] > 0.0) {
      const float3 scene_point = ViewAt(positions[c], depths[c], tangent);
      const float reach = length(scene_point);
      // How steeply the camera looks down on it: a point near the camera's
      // own height meets its height plane at a glance, too unsure to count.
      const float steepness = -dot(scene_point, plane.xyz) / reach;
      const float3 ray = ViewAt(previous[c], 1.0, tangent);
      const float lean = dot(ray, last_plane.xyz) / length(ray);
      rise[c] = dot(plane.xyz, scene_point) + plane.w;
      const float along_ray = (rise[c] - last_plane.w) / dot(ray, last_plane.xyz);
      if (steepness > 0.05 && lean < -0.02 && along_ray > 0.0) {
        const float3 last_point = ray * along_ray;
        now[c] = float2(dot(scene_point, across), dot(scene_point, along));
        before[c] = float2(dot(last_point, last_across), dot(last_point, last_along));
        // About two picture pixels of the motion vectors' error, longer at a glance.
        spread[c] = 4.0 * tangent / float(FullSize.y) * reach / steepness;
        weights[c] = 1.0 / (spread[c] * spread[c]);
      }
    }
  }

  turn = 0.0;
  shift = 0.0;
  support = 0.0;
  float4 first;
  float4 second;
  float4 unused;
  [unroll]
  for (uint refit = 0; refit < 3; ++refit) {
    float4 centre_sum;
    float4 count_sum;
    first = 0.0;
    second = 0.0;
    [unroll]
    for (uint d = 0; d < kPoints; ++d) {
      first += weights[d] * float4(now[d], before[d]);
      second += float4(weights[d], weights[d] > 0.0 ? 1.0 : 0.0, 0.0, 0.0);
    }
    GroupSum(index, first, second, centre_sum, count_sum);
    const float total = max(count_sum.x, 1e-30);
    const float2 now_centre = centre_sum.xy / total;
    const float2 before_centre = centre_sum.zw / total;
    float4 turn_sum;
    first = 0.0;
    [unroll]
    for (uint e = 0; e < kPoints; ++e) {
      const float2 from = now[e] - now_centre;
      const float2 to = before[e] - before_centre;
      first += weights[e] * float4(dot(from, to), from.x * to.y - from.y * to.x, 0.0, 0.0);
    }
    GroupSum(index, first, 0.0, turn_sum, unused);
    turn = atan2(turn_sum.y, turn_sum.x);
    shift = before_centre - Rotate(now_centre, turn);
    support = count_sum.y;
    // Cauchy weights: a point that misses by its expected misfit counts half.
    [unroll]
    for (uint f = 0; f < kPoints; ++f) {
      if (weights[f] > 0.0) {
        const float miss = length(Rotate(now[f], turn) + shift - before[f]) / spread[f];
        weights[f] = 1.0 / (spread[f] * spread[f] * (1.0 + miss * miss));
      }
    }
  }

  // Where the fit puts each point in the last frame's picture, against
  // where its motion vector does.
  first = 0.0;
  [unroll]
  for (uint g = 0; g < kPoints; ++g) {
    const float2 carried = Rotate(now[g], turn) + shift;
    const float3 predicted =
        last_across * carried.x + last_along * carried.y + last_plane.xyz * (rise[g] - last_plane.w);
    if (weights[g] > 0.0 && predicted.z > 0.0) {
      const float miss =
          length(PicturePosition(predicted, float2(tangent * Aspect, tangent)) - previous[g]) / 1.5;
      first += float4(log(1.0 + miss * miss), 1.0, 0.0, 0.0);
    }
  }
  float4 cost_sum;
  GroupSum(index, first, 0.0, cost_sum, unused);
  cost = cost_sum.x / max(cost_sum.y, 1.0);
}

[numthreads(16, 16, 1)]
void main(uint3 thread_id : SV_GroupThreadID, uint index : SV_GroupIndex) {
  // The last frame's plane (up, the camera's height above it; 0 for none)
  // at the field of view's estimate then, the sum so far (turn, step, 1
  // once set) and the estimate (its tangent, 1 once set, the Camera FOV
  // tangent it started from), read before anything writes them.
  const float4 last_plane = Anchor[uint2(0, 0)];
  const float4 last_sum = Anchor[uint2(1, 0)];
  const float4 last_view = Anchor[uint2(2, 0)];
  const float4 last_horizon = Anchor[uint2(3, 0)];
  // A new Camera FOV starts the estimate again from there.
  const bool estimated = last_view.y > 0.5 && last_view.z == TanHalfFovY;
  const float tangent = estimated ? last_view.x : TanHalfFovY;

  float2 positions[kPoints];
  float depths[kPoints];
  float grounds[kPoints];  // the rest of the scene's depths too, for when the bed is too little
  float2 previous[kPoints];
  float3 normals[kPoints];
  float3 surfaces[kPoints];
  [unroll]
  for (uint point_index = 0; point_index < kPoints; ++point_index) {
    const uint2 grid = thread_id.xy + 16u * uint2(point_index & 1u, point_index >> 1u);
    positions[point_index] = (float2(grid) + 0.5) / float(kGrid) * float2(FullSize);
    depths[point_index] = SampleViewDepth(positions[point_index]);
    const uint2 texel = MotionBase
        + min(uint2(positions[point_index] * float2(MotionGrid) / float2(FullSize)), MotionGrid - 1u);
    // DLSS motion vectors point to the PREVIOUS position (Programming Guide 3.6).
    previous[point_index] = positions[point_index] + Motion.Load(int3(texel, 0)) * MotionScale;
    const float surface = SampleWaterDepth(positions[point_index]);
    surfaces[point_index] = 0.0;
    normals[point_index] = 0.0;
    if (surface > 0.0 && (depths[point_index] <= 0.0 || surface <= depths[point_index] * 1.001)) {
      surfaces[point_index] = ViewAt(positions[point_index], surface, tangent);
      normals[point_index] = WaterNormal(positions[point_index], surfaces[point_index], tangent);
    }
    // The motion counts only the lake's bed, seen through the water: what
    // stands in front of it moves on its own - reeds and grass swaying
    // close to the camera, the player swimming - and with reeds filling the
    // picture the fit spun the ripples into a whirlpool (2026-10-30).
    if (!(surface > 0.0 && depths[point_index] > 0.0 && surface <= depths[point_index] * 1.001)) {
      grounds[point_index] = depths[point_index] > kGroundNear ? depths[point_index] : 0.0;
      depths[point_index] = 0.0;
    } else {
      grounds[point_index] = depths[point_index];
    }
  }

  // The plane: the mean normal, then again over the normals that agree with
  // it (a second lake, a slope of the shore), and the camera's height above
  // the mean point.
  float4 normal_sum;
  float4 point_sum;
  float4 first = 0.0;
  float4 second = 0.0;
  [unroll]
  for (uint a = 0; a < kPoints; ++a) {
    if (dot(normals[a], normals[a]) > 0.5) {
      first += float4(normals[a], 1.0);
      second += float4(surfaces[a], 0.0);
    }
  }
  GroupSum(index, first, second, normal_sum, point_sum);
  const float3 rough_up = normal_sum.w > 0.0 ? normalize(normal_sum.xyz) : float3(0.0, 1.0, 0.0);
  first = 0.0;
  second = 0.0;
  [unroll]
  for (uint b = 0; b < kPoints; ++b) {
    if (dot(normals[b], normals[b]) > 0.5 && dot(normals[b], rough_up) > 0.995) {
      first += float4(normals[b], 1.0);
      second += float4(surfaces[b], 0.0);
    }
  }
  GroupSum(index, first, second, normal_sum, point_sum);
  const bool plane_found = normal_sum.w >= 8.0;
  const float3 up = plane_found ? normalize(normal_sum.xyz) : float3(0.0, 1.0, 0.0);
  const float4 plane = float4(up, plane_found ? max(-dot(up, point_sum.xyz / normal_sum.w), 1e-3) : 0.0);

  const bool follows = plane_found && estimated && dot(last_plane.xyz, last_plane.xyz) > 0.5
      && (Flags & kFlagAnchorHistory) != 0u && (Flags & kFlagMotion) != 0u;
  // The motion at the estimate (1) and a step either side of it (0, 2).
  float turns[3];
  float2 shifts[3];
  float supports[3];
  float costs[3];
  [unroll]
  for (uint candidate = 0; candidate < 3; ++candidate) {
    const float candidate_tangent = tangent * exp((float(candidate) - 1.0) * kFovStep);
    FitMotion(index, candidate_tangent, PlaneAt(plane, tangent, candidate_tangent),
              follows ? PlaneAt(last_plane, tangent, candidate_tangent) : plane, follows, positions, depths,
              previous, turns[candidate], shifts[candidate], supports[candidate], costs[candidate]);
  }
  // The rest of the scene's, at the estimate only, for when the bed is too
  // little (fit every frame: FXC keeps its group syncs out of branches).
  float ground_turn;
  float2 ground_shift;
  float ground_support;
  float ground_cost;
  FitMotion(index, tangent, plane, follows ? last_plane : plane, follows, positions, grounds, previous, ground_turn,
            ground_shift, ground_support, ground_cost);
  const bool bed_bears = supports[1] >= kSupport;
  const float motion_turn = bed_bears ? turns[1] : ground_turn;

  // The far view the water mirrors where its ray finds nothing: sixteen
  // points across the picture's top, one a thread.
  float4 horizon_sum;
  float4 horizon_unused;
  GroupSum(index, (index < 16u ? HorizonTap(index) : 0.0), 0.0, horizon_sum, horizon_unused);

  // Every thread read Anchor before one of them writes it.
  AllMemoryBarrierWithGroupSync();
  if (index == 0u) {
    float angle = last_sum.w > 0.5 ? last_sum.x : 0.0;
    float2 offset = last_sum.w > 0.5 ? last_sum.yz : 0.0;
    float estimate = tangent;
    // Twenty degrees in a frame is a cut, not a turn.
    if (follows && (bed_bears || ground_support >= kSupport) && abs(motion_turn) < 0.35) {
      // This frame's coordinates turned and stepped onto the last frame's,
      // then through the last frame's sum into the world's.
      offset += Rotate(bed_bears ? shifts[1] : ground_shift, angle);
      angle += motion_turn;
      if (abs(angle) > kPi) angle -= 2.0 * kPi * sign(angle);
      // Toward the least miss of a parabola through the three.
      const float curvature = costs[0] + costs[2] - 2.0 * costs[1];
      if (bed_bears && abs(turns[1]) > kTurning && min(supports[0], supports[2]) >= kSupport
          && curvature > 1e-5) {
        const float toward = clamp(0.5 * (costs[0] - costs[2]) / curvature, -1.0, 1.0);
        // Camera FOV's range: 20 to 120 degrees.
        estimate = clamp(tangent * exp(toward * kFovStep * kFovGain), 0.1763, 1.7321);
      }
    }
    // Far from where the sum began the noise's coordinates lose precision:
    // start again where the water just came into view, or past all use.
    const float far = dot(offset, offset);
    if (((Flags & kFlagAnchorHistory) == 0u && far > 1024.0 * 1024.0) || far > 8192.0 * 8192.0) {
      angle = 0.0;
      offset = 0.0;
    }
    Anchor[uint2(0, 0)] = plane_found ? PlaneAt(plane, tangent, estimate) : 0.0;
    Anchor[uint2(1, 0)] = float4(angle, offset, 1.0);
    Anchor[uint2(2, 0)] = float4(estimate, 1.0, TanHalfFovY, 0.0);
    const float3 horizon = horizon_sum.rgb / max(horizon_sum.a, 1e-4);
    const bool eased = (Flags & kFlagAnchorHistory) != 0u && last_horizon.w > 0.5;
    Anchor[uint2(3, 0)] = float4(
        (eased ? lerp(last_horizon.rgb, horizon, 1.0 - exp(-FrameSeconds / kHorizonEase)) : horizon), 1.0);
  }
}
