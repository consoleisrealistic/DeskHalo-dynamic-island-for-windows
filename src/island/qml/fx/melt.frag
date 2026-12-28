#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float edge;
    float down;
};
layout(binding = 1) uniform sampler2D source;

float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * x * (x * (x * 6.0 - 15.0) + 10.0); }

// A picture whose sides (edge) or lower part (down) fade away smoothly.
void main() {
    float k = 1.0;
    if (edge > 0.0) k *= ease(min(qt_TexCoord0.x, 1.0 - qt_TexCoord0.x) / edge);
    if (down > 0.0) k *= ease((1.0 - qt_TexCoord0.y) / down);
    fragColor = texture(source, qt_TexCoord0) * k * qt_Opacity;
}
