#include "finish_common.hlsli"

// The finish composite, one thread per picture pixel, in this order:
// sharpening (on the encoded picture, as the eye judges edges), then in
// linear light the bounce light and contact shadows, Clarity, the bloom,
// vibrance and the vignette.
//
// The bounce light is gathered from the 4x4 half-resolution cells around the
// pixel, weighted by distance and by how closely each cell's depth matches
// the pixel's, so it does not bleed across silhouettes.  The picture's own
// colour is all that is known of the surface: its hue at a mid reflectance
// stands in for the albedo the light lands on.

// The ripples: gradient noise with its derivatives (Quilez's quintic form),
// four octaves, each drifting its own way.  Wave trains summed into a
// regular, geometric interference (2026-10-29); noise has no period.
float2 RippleGradient(float2 cell) {
  const float2 hashed = frac(sin(float2(dot(cell, float2(127.1, 311.7)), dot(cell, float2(269.5, 183.3))))
                             * 43758.5453);
  return hashed * 2.0 - 1.0;
}

// The noise at `p` and its gradient, (value, d/dx, d/dy).
float3 RippleNoise(float2 p) {
  const float2 cell = floor(p);
  const float2 f = p - cell;
  const float2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  const float2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
  const float2 ga = RippleGradient(cell);
  const float2 gb = RippleGradient(cell + float2(1.0, 0.0));
  const float2 gc = RippleGradient(cell + float2(0.0, 1.0));
  const float2 gd = RippleGradient(cell + float2(1.0, 1.0));
  const float va = dot(ga, f);
  const float vb = dot(gb, f - float2(1.0, 0.0));
  const float vc = dot(gc, f - float2(0.0, 1.0));
  const float vd = dot(gd, f - float2(1.0, 1.0));
  const float k = va - vb - vc + vd;
  const float value = va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * k;
  const float2 gradient = ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd)
      + du * (u.yx * k + float2(vb, vc) - va);
  return float3(value, gradient);
}

// Far off SWG's haze lies over the scene, light the air adds, which no
// shadow darkens: shadow and bounce light fade out from about 30 m to 120 m
// (view units are about a third of a metre, finish_trace).
static const float kNearLightEnd = 100.0;
static const float kFarLightStart = 400.0;

// Deep water's colour at unit luminance: the teal of a clear lake.
static const float3 kDeepWaterHue = float3(0.50, 1.12, 1.29);
// Water murk's own colour at unit luminance: the dark blue-teal of a deep
// lake (half the luminance of what is around it).
static const float3 kWaterBody = float3(0.16, 0.57, 0.81);
// Water tint 100 %: the absorption per view unit of water depth.
static const float kWaterAbsorption = 0.05;

// Per octave: drift direction and speed in view units per second (xy),
// frequency in cycles per view unit (z; the near plane is 1), and slope (w).
// The first four are the fine ripples; the last two are broad waves that
// carry the water further out, where the fine ones fade (2026-10-29: the
// lake lay flat from the middle distance on).  Near the camera the broad
// ones run gently beneath the fine ones.
static const uint kRippleOctaves = 6;
static const uint kFineRippleOctaves = 4;
static const float kFineRippleSlope = 0.07 + 0.05 + 0.035 + 0.022;
static const float4 kRippleOctave[kRippleOctaves] = {
    float4(0.35, 0.12, 0.7, 0.07),
    float4(-0.22, 0.4, 1.6, 0.05),
    float4(0.5, -0.3, 3.7, 0.035),
    float4(-0.6, -0.45, 8.3, 0.022),
    float4(-0.45, 0.4, 0.3, 0.06),
    float4(0.6, 0.25, 0.13, 0.05)};

// The picture before the stage around a position, in linear light, over a
// disk of `radius` pixels - a glossy reflection's blur, wider for what lies
// further from the water, and the brightness around for the water's own
// colour.  A small radius takes nine tent-weighted taps; a wide one a
// golden-angle spiral of 24, turned per pixel: nine taps far apart showed
// whatever bright stood near - a player in the water - nine times over, as
// ghosts on the water (2026-10-30).
float3 BlurredSource(float2 position, float radius) {
  const float2 last = float2(FullSize) - 1.0;
  float3 sum = 0.0;
  float total = 0.0;
  if (radius <= 4.0) {
    for (int y = -1; y <= 1; ++y) {
      for (int x = -1; x <= 1; ++x) {
        const float weight = (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0);
        sum += weight * SrgbDecode(Source[uint2(clamp(position + float2(x, y) * radius, 0.0, last))].rgb);
        total += weight;
      }
    }
  } else {
    const float turn = GradientNoise(position) * 2.0 * kPi;
    for (uint tap = 0; tap < 24; ++tap) {
      const float along = sqrt((float(tap) + 0.5) / 24.0);
      const float angle = float(tap) * 2.39996 + turn;
      const float weight = 1.0 - 0.5 * along;
      sum += weight
          * SrgbDecode(Source[uint2(clamp(position + float2(cos(angle), sin(angle)) * along * radius, 0.0, last))].rgb);
      total += weight;
    }
  }
  return sum / total;
}

[numthreads(16, 16, 1)]
void main(uint3 dispatch_id : SV_DispatchThreadID) {
  const uint2 pixel = dispatch_id.xy;
  if (any(pixel >= Size)) return;
  const float4 picture = Source[pixel];
  float3 encoded = picture.rgb;
  if (Sharpen > 0.0) {
    // Contrast-adaptive: the pixel pushed away from its four neighbours'
    // mean, strongly where the neighbourhood has room toward black and white,
    // gently where it is already near either, so edges get no hard halo.
    // Clamped to the neighbourhood's range it barely showed (2026-10-29).
    const int2 last = int2(FullSize) - 1;
    const float3 north = Source[clamp(int2(pixel) + int2(0, -1), 0, last)].rgb;
    const float3 south = Source[clamp(int2(pixel) + int2(0, 1), 0, last)].rgb;
    const float3 west = Source[clamp(int2(pixel) + int2(-1, 0), 0, last)].rgb;
    const float3 east = Source[clamp(int2(pixel) + int2(1, 0), 0, last)].rgb;
    const float3 lowest = min(encoded, min(min(north, south), min(west, east)));
    const float3 highest = max(encoded, max(max(north, south), max(west, east)));
    const float3 headroom = sqrt(saturate(min(lowest, 1.0 - highest) / max(highest, 1e-4)));
    const float3 detail = encoded - 0.25 * (north + south + west + east);
    encoded = saturate(encoded + detail * Sharpen * 3.0 * headroom);
  }
  const float3 colour = SrgbDecode(encoded);
  float3 result = colour;

  // Water reflections: where SWG drew water in front of the scene, the
  // surface from SWG's own water depth, a ray along its mirror direction
  // through the scene's depth, and what the ray meets - bank, tree or sky -
  // mixed in by the Fresnel term, so a glancing view mirrors the most.  The
  // scene's depth there is the lake bed, so the bounce light below skips it.
  bool water = false;
  if ((Flags & kFlagWater) != 0u) {
    const float2 position = float2(pixel) + 0.5;
    const float surface = SampleWaterDepth(position);
    const float scene = SampleViewDepth(position);
    const float front = (Flags & kFlagTranslucent) != 0u ? SampleTranslucentDepth(position) : 0.0;
    if (surface > 0.0 && (scene <= 0.0 || surface <= scene * 1.001) && (front <= 0.0 || front >= surface * 0.97)) {
      water = true;
      // The normal from the water depth around the pixel, each axis from
      // the side that is water too (a flat lake is one plane).
      const float3 centre = ViewPosition(position, surface);
      const float right = SampleWaterDepth(position + float2(2.0, 0.0));
      const float left = SampleWaterDepth(position - float2(2.0, 0.0));
      const float down = SampleWaterDepth(position + float2(0.0, 2.0));
      const float up = SampleWaterDepth(position - float2(0.0, 2.0));
      const float3 along_x = right > 0.0 ? ViewPosition(position + float2(2.0, 0.0), right) - centre
                                         : centre - ViewPosition(position - float2(2.0, 0.0), left);
      const float3 along_y = down > 0.0 ? ViewPosition(position + float2(0.0, 2.0), down) - centre
                                        : centre - ViewPosition(position - float2(0.0, 2.0), up);
      float3 normal = normalize(cross(along_y, along_x));
      const float3 view = normalize(centre);
      if (dot(normal, view) > 0.0) normal = -normal;
      // Ripples and the wake tilt the normal, and the lake bed seen through
      // the water wavers with the tilt.  The ripples are noise on the plane,
      // drifting; their coordinates are the point's place on the plane
      // relative to the camera's foot on it, along the camera's right,
      // carried into the world's by the anchor's turn and step
      // (finish_anchor), so the ripples hold still on the lake as the camera
      // turns and walks.  The wake (finish_wake) travels with the scene.
      const bool wake = (Flags & kFlagWake) != 0u && WaterWake > 0.0;
      if (WaterRipples > 0.0 || wake) {
        const float3 across = normalize(float3(1.0, 0.0, 0.0) - normal * normal.x);
        // Toward the camera on the plane: down the picture.
        const float3 along = cross(normal, across);
        // One picture pixel on the surface, longer at a glancing view: an
        // octave finer than two of them would shimmer, so it fades out from
        // four on (from eight on, the lake lay flat too soon).
        const float footprint = 2.0 * TanHalfFovY * surface / float(FullSize.y)
            / max(saturate(dot(-view, normal)), 0.05);
        float2 slope = 0.0;
        if (WaterRipples > 0.0) {
          // At the anchor's own estimate of SWG's field of view, as its
          // turn and step are: view x and y scale with the tangent.
          const float4 view_estimate = (Flags & kFlagAnchor) != 0u ? Anchor[uint2(2, 0)] : 0.0;
          const float scale = view_estimate.y > 0.5 ? view_estimate.x / TanHalfFovY : 1.0;
          const float3 seen = float3(centre.xy * scale, centre.z);
          const float3 seen_up = normalize(float3(normal.xy / scale, normal.z));
          const float3 seen_across = normalize(float3(1.0, 0.0, 0.0) - seen_up * seen_up.x);
          float2 plane = float2(dot(seen, seen_across), dot(seen, cross(seen_up, seen_across)));
          const float4 anchor = (Flags & kFlagAnchor) != 0u ? Anchor[uint2(1, 0)] : 0.0;
          const float2 turned = anchor.w > 0.5 ? float2(cos(anchor.x), sin(anchor.x)) : float2(1.0, 0.0);
          plane = float2(turned.x * plane.x - turned.y * plane.y, turned.y * plane.x + turned.x * plane.y)
              + (anchor.w > 0.5 ? anchor.yz : 0.0);
          float2 noise_slope = 0.0;
          float fine_kept = 0.0;  // the fine octaves' slope still shown
          for (uint octave = 0; octave < kRippleOctaves; ++octave) {
            const float4 layer = kRippleOctave[octave];
            const float3 noise = RippleNoise((plane + layer.xy * Time) * layer.z + float(octave) * 17.31);
            float shown = saturate(1.0 / layer.z / (2.0 * footprint) - 1.0);
            if (octave < kFineRippleOctaves) {
              fine_kept += shown * layer.w;
            } else {
              shown *= lerp(1.0, 0.4, fine_kept / kFineRippleSlope);
            }
            noise_slope += noise.yz * layer.w * shown;
          }
          // The slope is the world's; back onto the camera's axes.
          noise_slope = float2(turned.x * noise_slope.x + turned.y * noise_slope.y,
                               turned.x * noise_slope.y - turned.y * noise_slope.x);
          slope += noise_slope * WaterRipples;
        }
        if (wake) {
          // The height's slope across the cells around the pixel, per view
          // unit on the water (cells are half the picture's resolution).
          const float2 cell_position = position * float2(HalfSize) / float2(FullSize) - 0.5;
          const float cell_size = 2.0 * TanHalfFovY * surface / float(HalfSize.y);
          const float2 gradient = float2(
              WakeBetween(Wake, cell_position + float2(1.0, 0.0)).r - WakeBetween(Wake, cell_position - float2(1.0, 0.0)).r,
              WakeBetween(Wake, cell_position + float2(0.0, 1.0)).r - WakeBetween(Wake, cell_position - float2(0.0, 1.0)).r)
              / (2.0 * cell_size);
          slope += gradient * WaterWake;
        }
        // Far off, where a pixel spans metres of water at a glance, the
        // tilt from row to row swung the mirror between bank and sky, in
        // stripes along the far shore (2026-10-30): there the water calms
        // into one mirror, as distant water looks.
        slope *= 1.0 - smoothstep(0.5, 3.0, footprint);
        normal = normalize(normal - across * slope.x - along * slope.y);
        // The lake bed through the moving surface, from the copy taken
        // before the stage (the composite rewrites the picture meanwhile):
        // a shift of a fixed size on the water, so fewer pixels far off, at
        // most 4, and none where it would reach past the shore.
        const float2 shift = clamp(float2(slope.x, -slope.y) * 0.15 / footprint, -4.0, 4.0);
        const float2 refracted = position + shift;
        if (all(refracted >= 0.0) && all(refracted < float2(FullSize))
            && SampleWaterDepth(position + 2.0 * shift) > 0.0) {
          result = SrgbDecode(Source[uint2(refracted)].rgb);
        }
      }
      // Deep water, near the camera only: the bottom fades into water of its
      // own blue-green by the water's depth below the surface (Beer-Lambert),
      // so shallows stay clear, and the fade gives way as the view glances -
      // far off the water stays as SWG and the reflections make it.  Along
      // the whole ray it saturated far off and from 4 % on (2026-10-29).  Its
      // brightness is the picture's around the pixel, blurred past the
      // bottom's detail, so it never glows at night.
      // The water's depth below the surface here, view units: down to the
      // bed, the deepest scene around the pixel - a reed or a blade of
      // seagrass reaching up near the surface hides no water below it.  The
      // search reaches about half a metre on the water whatever the
      // distance: in pixels, close up a blade covered every tap
      // (2026-10-30).
      float column = scene > 0.0 ? max(dot(centre - ViewPosition(position, scene), normal), 0.0) : 1e3;
      if (scene > 0.0) {
        const float pixel = 2.0 * TanHalfFovY * surface / float(FullSize.y);
        const float reach = clamp(1.5 / pixel, 8.0, 160.0);
        for (uint tap = 0; tap < 12; ++tap) {
          const float angle = float(tap) * (kPi / 6.0) + 0.3;
          const float2 around = clamp(position + float2(cos(angle), sin(angle)) * reach * (tap < 6 ? 0.5 : 1.0),
                                      0.5, float2(FullSize) - 0.5);
          const float around_scene = SampleViewDepth(around);
          if (around_scene > 0.0) column = max(column, dot(centre - ViewPosition(around, around_scene), normal));
        }
      }
      const float facing = saturate(dot(-view, normal));
      // Water murk: water swallows light, red first and blue last - so the
      // bottom shows turquoise in the shallows and fades into deep blue-teal
      // within a few metres, as a real lake (a reference photograph,
      // 2026-10-30); a milky veil looked like fog on the water.  The way is
      // down to the bed and back up to the eye.  What the water swallows,
      // its own colour replaces: the deep water's hue at the brightness of
      // the shore around, so it is dark at night.
      if (WaterMurk > 0.0) {
        const float way = column * (1.0 + 1.0 / max(facing, 0.15));
        const float3 through = exp(-WaterMurk * float3(0.9, 0.35, 0.22) * way);
        // The brightness around, wide enough to pass over the bed's patches.
        const float3 body = kWaterBody * Luminance(BlurredSource(position, 96.0 * float(FullSize.y) / 1440.0));
        result = result * through + body * (1.0 - through);
      }
      if (WaterTint > 0.0) {
        const float near = smoothstep(0.2, 0.7, facing);
        const float3 murk = kDeepWaterHue * Luminance(BlurredSource(position, 12.0));
        result = lerp(result, murk, (1.0 - exp(-kWaterAbsorption * WaterTint * column)) * near);
      }
      if (WaterReflections > 0.0) {
        const float3 mirror = reflect(view, normal);
        const float2 tangent_scale = float2(TanHalfFovY * Aspect, TanHalfFovY);
        const float edge = 0.06 * float(FullSize.y);
        float3 reflected = 0.0;
        float found = 0.0;
        float travel = 0.01 * surface;
        float before = 0.0;  // the last distance the ray was still in front of the scene
        for (uint march = 0; march < 64; ++march) {
          const float3 probe = centre + mirror * travel;
          if (probe.z <= 0.0) break;
          const float2 at = PicturePosition(probe, tangent_scale);
          if (any(at < 0.0) || any(at >= float2(FullSize))) break;
          const float hit = SampleViewDepth(at);
          if (hit > 0.0 && hit < probe.z && probe.z - hit < max(0.3 * (travel - before), 0.03 * probe.z)) {
            // Halve the step eight times onto the surface it went behind: four
            // left the far steps' size in the mirror image, as stairs across
            // a building's reflection (2026-10-30, Naboo).
            float near = before;
            float far = travel;
            for (uint refine = 0; refine < 8; ++refine) {
              const float middle = 0.5 * (near + far);
              const float3 between = centre + mirror * middle;
              const float between_depth = SampleViewDepth(PicturePosition(between, tangent_scale));
              if (between_depth > 0.0 && between_depth < between.z) {
                far = middle;
              } else {
                near = middle;
              }
            }
            // Met, or only went behind something far in front of it: there
            // the ray stays far behind even once refined.  Taken as met, a
            // castle on the shore streaked down the near water, which mirrors
            // the sky above (2026-10-30, Naboo); the ray marches on instead.
            const float3 landed_point = centre + mirror * far;
            const float2 landed = PicturePosition(landed_point, tangent_scale);
            if (landed_point.z - SampleViewDepth(landed) < 0.03 * landed_point.z + 4.0 * (far - near)) {
              reflected = BlurredSource(landed, WaterBlur * (2.0 + 0.06 * length(landed - position)));
              found = saturate(min(min(landed.x, float(FullSize.x) - landed.x), min(landed.y, float(FullSize.y) - landed.y))
                               / edge);
              break;
            }
          }
          before = travel;
          // Out to some twenty-five times the water's own distance in fine
          // steps: forty steps of 1.13 gave up at a little more than it, and
          // the mountains across a lake never showed; steps of 1.2 reached
          // them, but row by row a step landed in front of a slope or behind
          // it, in stripes along the far shore (2026-10-30).
          travel *= 1.13;
        }
        // Nothing in the way: the sky in the mirror direction, where that
        // direction meets the picture - only where the picture shows sky
        // there.  Anything else at that spot is near, not far: taken as the
        // far view, it was mirrored at the wrong size and slid as the camera
        // tilted.
        if (found <= 0.0 && mirror.z > 0.0) {
          const float2 far = PicturePosition(mirror, tangent_scale);
          // The sky, or something far beyond the water (mountains across a
          // lake): its place in the picture barely moves with the camera.
          const float far_depth = SampleViewDepth(far);
          if (all(far >= 0.0) && all(far < float2(FullSize)) && (far_depth <= 0.0 || far_depth > 2.5 * surface)) {
            reflected = BlurredSource(far, WaterBlur * 12.0);
            found = saturate(min(min(far.x, float(FullSize.x) - far.x), min(far.y, float(FullSize.y) - far.y)) / edge);
          }
        }
        // Where the ray found nothing in the picture - above all looking
        // down, the sky behind the picture's top - the water mirrors what
        // the picture's top shows, sky or mountains: without it the near
        // water had no reflection, and its ripples showed nothing to
        // move (2026-10-30, against a reference photograph).
        // Sixteen points across the picture's top (HorizonTap), eased over
        // time by the anchor: taken fresh each frame, the water's brightness
        // jumped with whatever crossed the picture's top - sky, mountain, a
        // lit building - as the camera turned, and the water flickered
        // (2026-10-30, measured on a recording).  Without the anchor this
        // frame they are taken here.
        if (found < 1.0) {
          float3 above;
          const float4 eased = (Flags & kFlagAnchor) != 0u ? Anchor[uint2(3, 0)] : 0.0;
          if (eased.w > 0.5) {
            above = eased.rgb;
          } else {
            float4 sum = 0.0;
            for (uint column = 0; column < 16; ++column) sum += HorizonTap(column);
            above = sum.rgb / max(sum.a, 1e-4);
          }
          // Toward the picture's edge the ray's own find gives way slowly.
          reflected = lerp(above, reflected, smoothstep(0.0, 1.0, found));
          found = 1.0;
        }
        // Fresnel, Schlick's: about 2 % looking straight down, all of it at
        // a glance.  Above 100 % the reflections also reach steeper views -
        // the falloff softens and the floor rises - so the water does not
        // turn matt the moment the view steepens (2026-10-30).
        const float boost = saturate(WaterReflections - 1.0);
        const float fresnel = (0.02 + 0.08 * boost)
            + (0.98 - 0.08 * boost) * pow(1.0 - saturate(dot(-view, normal)), 5.0 - 3.0 * boost);
        // And brighter: a lake mirrors the bright sky brighter than the
        // picture's own top, which DLSS 5 and the haze darken.
        result = lerp(result, reflected * (1.0 + 0.8 * boost), saturate(fresnel * WaterReflections * found));
      }
    }
  }

  float3 bounce = 0.0;
  float occlusion = 1.0;
  if ((Flags & kFlagBounce) != 0u && !water) {
    const float depth = SampleViewDepth(float2(pixel) + 0.5);
    if (depth > 0.0) {  // the sky gets no bounce light and no shadow
      const float2 cell_position = CellAt(float2(pixel) + 0.5);
      const int2 base = int2(floor(cell_position));
      float4 gathered = 0.0;
      float weight = 0.0;
      for (int y = -1; y <= 2; ++y) {
        for (int x = -1; x <= 2; ++x) {
          const int2 cell = clamp(base + int2(x, y), 0, int2(HalfSize) - 1);
          const float2 offset = float2(cell) - cell_position;
          const float cell_weight = exp(-0.5 * dot(offset, offset))
              * exp(-abs(ViewDepth[cell] - depth) / max(0.02 * depth, 1e-4));
          gathered += Accumulated[cell] * cell_weight;
          weight += cell_weight;
        }
      }
      const float4 light = weight > 1e-4 ? gathered / weight : float4(0.0, 0.0, 0.0, 1.0);
      // pow(0, 0) is NaN on the GPU (exp(0 * log 0)): black pixels in
      // closed crevices at Contact shadow 0 %.
      const float near = 1.0 - smoothstep(kNearLightEnd, kFarLightStart, depth);
      occlusion = lerp(1.0, Occlusion > 0.0 ? pow(max(light.a, 1e-4), Occlusion) : 1.0, near);
      bounce = max(lerp(Luminance(light.rgb).xxx, light.rgb, BounceSaturation), 0.0) * Bounce * near;
      // Near black the hue is noise: a grey albedo there.
      const float3 hue = min(colour / max(Luminance(colour), 1e-4), 2.0);
      const float3 albedo = 0.5 * lerp(1.0.xxx, hue, saturate(Luminance(colour) * 20.0));
      result = colour * occlusion + bounce * albedo;
    }
  }

  if ((Flags & kFlagChain) != 0u) {
    const float4 chain = ChainSourceAt(0u, (float2(pixel) + 0.5) * float2(HalfSize) / float2(FullSize));
    if (Clarity > 0.0) {
      // The pixel against the mean of the structure around it, as a ratio:
      // contrast grows the same in shadow and in light.  Bounded so a lamp
      // against the dark does not ring.
      // The picture's own pixel, as the mean is the picture's: the
      // result's, shaded already, took the contact shadow twice.
      const float ratio = (Luminance(colour) + 0.01) / (chain.a / float(kClarityLevels) + 0.01);
      result *= pow(clamp(ratio, 0.5, 2.0), Clarity);
    }
    // Level 0 holds the sum of the six levels' blurs; a third of it, not a
    // sixth, so the glow shows beyond the lamp itself.
    result += BloomStrength * chain.rgb / 3.0;
  }

  if (Vibrance != 1.0) {
    // Above 1 the muted colours gain the most, the vivid ones little; below
    // 1 everything moves toward grey.
    const float peak = max(result.r, max(result.g, result.b));
    const float trough = min(result.r, min(result.g, result.b));
    const float saturation = peak > 1e-4 ? (peak - trough) / peak : 0.0;
    const float gain = Vibrance > 1.0 ? 1.0 + (Vibrance - 1.0) * (1.0 - saturation) : Vibrance;
    const float luminance = Luminance(result);
    result = max(luminance + (result - luminance) * gain, 0.0);
  }

  // A white balance at the same luminance, then the exposure: what a night
  // needed and no slider gave - SWG paints Tatooine's nights bright and
  // yellow (2026-10-29).
  if (Warmth != 0.0) {
    const float3 tint = Warmth > 0.0 ? lerp(1.0.xxx, float3(1.18, 1.0, 0.78), Warmth)
                                     : lerp(1.0.xxx, float3(0.82, 0.95, 1.22), -Warmth);
    result *= tint / Luminance(tint);
  }
  result *= Brightness;

  if (Vignette > 0.0) {
    const float2 centred = (float2(pixel) + 0.5) / float2(FullSize) * 2.0 - 1.0;
    const float reach = dot(centred * float2(Aspect, 1.0), centred * float2(Aspect, 1.0))
        / (Aspect * Aspect + 1.0);
    result *= 1.0 - Vignette * smoothstep(0.2, 1.0, reach);
  }

  if (View == kViewLight) {
    result = bounce;
  } else if (View == kViewOcclusion) {
    result = occlusion.xxx;
  } else if (View == kViewDepth) {
    // Near white, far dark on a log scale; the sky black.
    const float depth = SampleViewDepth(float2(pixel) + 0.5);
    result = (depth > 0.0 ? saturate(1.0 - log2(max(depth, 1.0)) / 14.0) : 0.0).xxx;
  } else if (View == kViewWake) {
    const float2 position = float2(pixel) + 0.5;
    const float surface = SampleWaterDepth(position);
    result = 0.25 * result;
    if ((Flags & kFlagWake) != 0u && surface > 0.0) {
      const float4 wake = WakeBetween(Wake, position * float2(HalfSize) / float2(FullSize) - 0.5);
      const float wave = wake.r / (2.0 * TanHalfFovY * surface / float(HalfSize.y));
      result = float3(wake.b, saturate(wave * 2.0), saturate(-wave * 2.0)) + 0.25 * result;
    }
  } else if (View == kViewNormals) {
    // The view-space normal from the depth, as colour: one flat surface is
    // one flat colour, a rippled one is mottled.
    const float2 position = float2(pixel) + 0.5;
    const float depth = SampleViewDepth(position);
    result = 0.0;
    if (depth > 0.0) {
      const float3 centre = ViewPosition(position, depth);
      const float3 along_x = ViewPosition(position + float2(1.0, 0.0), SampleViewDepth(position + float2(1.0, 0.0)))
          - centre;
      const float3 along_y = ViewPosition(position + float2(0.0, 1.0), SampleViewDepth(position + float2(0.0, 1.0)))
          - centre;
      float3 normal = normalize(cross(along_y, along_x));
      if (dot(normal, -centre) < 0.0) normal = -normal;
      result = SrgbDecode(normal * 0.5 + 0.5);
    }
  }
  Picture[pixel] = float4(SrgbEncode(result), picture.a);
}
