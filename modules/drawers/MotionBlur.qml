import QtQuick
import Nilastia.Config

ShaderEffect {
    id: root

    required property real progress
    property point axis: Qt.point(0, 1)

    // Smooth bell curve peaking during mid-flight (0 at rest open/closed, 1 at peak speed)
    // Eliminates frame-1 FBO initialization lag and works identically at 60Hz and 144Hz.
    readonly property real _clamped: Math.max(0, Math.min(1, progress))
    readonly property real _bell: (_clamped <= 0.001 || _clamped >= 0.999)
        ? 0.0
        : Math.pow(Math.sin(Math.PI * _clamped), 0.70)
    readonly property real _amp: _bell * GlobalConfig.appearance.motionBlur.strength * 0.095

    property vector2d velocity: Qt.vector2d(axis.x * _amp, axis.y * _amp)

    fragmentShader: Qt.resolvedUrl("shaders/motion_blur.frag.qsb")
}
