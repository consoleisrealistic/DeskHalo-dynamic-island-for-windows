#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float at;
    float soft;
};
layout(binding = 1) uniform sampler2D source;

// Shows the left part of a word, with a soft edge that runs along as it is sung.
void main() {
    float e = at * (1.0 + soft);
    float k = 1.0 - smoothstep(e - soft, e, qt_TexCoord0.x);
    fragColor = texture(source, qt_TexCoord0) * k * qt_Opacity;
}
