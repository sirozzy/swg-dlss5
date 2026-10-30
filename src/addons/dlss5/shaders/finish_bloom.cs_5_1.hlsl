#include "finish_common.hlsli"

// The blur chain, half the picture resolution and five halvings below, one
// thread per texel of the level it writes.  Mode 0 fills level 0 from the
// picture: its bright part as rgb (a soft threshold on the brightest
// channel) for the bloom, its luminance as alpha for Clarity's local mean.
// Mode 1 halves level Level-1 into Level with a 4x4 tent; Mode 2, on the way
// back up, adds level Level+1 upsampled with a 3x3 tent into Level, so level
// 0 ends as the sum of every level's blur.  Alpha carries up only Clarity's
// levels (kClarityFirst to kClarityLast), so level 0 ends with their sum.

static const uint kModePrefilter = 0u;
static const uint kModeDown = 1u;
static const uint kModeUp = 2u;
// Linear, of the brightest channel (about 190 of 255 encoded): lamps, fire,
// bright sky and sunlit surfaces.  0.7 left only the lamps' cores, and the
// glow barely showed (2026-10-29).
static const float kBloomThreshold = 0.5;

[numthreads(8, 8, 1)]
void main(uint3 dispatch_id : SV_DispatchThreadID) {
  const uint2 cell = dispatch_id.xy;
  if (any(cell >= Size)) return;
  if (Mode == kModePrefilter) {
    // Karis-weighted 2x2 mean, so a lone bright pixel cannot flash the bloom.
    float3 colour = 0.0;
    float weight = 0.0;
    float luminance = 0.0;
    for (uint y = 0; y < 2; ++y) {
      for (uint x = 0; x < 2; ++x) {
        const float3 value = SrgbDecode(Source[min(cell * 2u + uint2(x, y), FullSize - 1u)].rgb);
        const float value_weight = 1.0 / (1.0 + Luminance(value));
        colour += value * value_weight;
        weight += value_weight;
        luminance += Luminance(value);
      }
    }
    colour /= weight;
    const float peak = max(colour.r, max(colour.g, colour.b));
    const float knee = 0.5 * kBloomThreshold;
    float soft = clamp(peak - kBloomThreshold + knee, 0.0, 2.0 * knee);
    soft = soft * soft / (4.0 * knee + 1e-5);
    const float kept = max(soft, peak - kBloomThreshold) / max(peak, 1e-5);
    ChainTarget[cell] = float4(colour * kept, 0.25 * luminance);
  } else if (Mode == kModeDown) {
    const int2 last = int2(ChainSize(Level - 1u)) - 1;
    const float tent[4] = {1.0, 3.0, 3.0, 1.0};
    float4 sum = 0.0;
    for (int y = 0; y < 4; ++y) {
      for (int x = 0; x < 4; ++x) {
        sum += tent[x] * tent[y] * ChainSource[clamp(int2(cell) * 2 + int2(x, y) - 1, 0, last)];
      }
    }
    ChainTarget[cell] = sum / 64.0;
  } else {
    // Level+1's texels are twice this level's.
    const float2 coarse = (float2(cell) + 0.5) * 0.5;
    const float tent[3] = {1.0, 2.0, 1.0};
    float4 upsampled = 0.0;
    for (int y = -1; y <= 1; ++y) {
      for (int x = -1; x <= 1; ++x) {
        upsampled += tent[x + 1] * tent[y + 1] * ChainSourceAt(Level + 1u, coarse + float2(x, y));
      }
    }
    upsampled /= 16.0;
    float4 value = ChainTarget[cell];
    value.rgb += upsampled.rgb;
    // Alpha keeps this level's own luminance only within Clarity's levels,
    // and gathers from below only what those levels carry up.
    const float own = Level >= kClarityFirst && Level <= kClarityLast ? value.a : 0.0;
    value.a = own + (Level + 1u <= kClarityLast ? upsampled.a : 0.0);
    ChainTarget[cell] = value;
  }
}
