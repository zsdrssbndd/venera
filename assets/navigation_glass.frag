#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform sampler2D uBackdrop;
out vec4 fragColor;

void main() {
  // Distance from the capsule's center line, including its rounded ends.
  vec2 p = FlutterFragCoord().xy - 0.5 * uSize;
  float radius = 0.5 * uSize.y;
  float halfLine = max(0.0, 0.5 * uSize.x - radius);
  vec2 normal = p - vec2(clamp(p.x, -halfLine, halfLine), 0.0);
  float edge = smoothstep(0.48, 1.0, length(normal) / radius);

  // Bend the blurred image inwards at the rim, leaving the center undistorted.
  vec2 uv = 0.5 + (p - normal * (0.32 * edge * edge)) / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  fragColor = texture(uBackdrop, uv);
}
