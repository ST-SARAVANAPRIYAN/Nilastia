#pragma once

#include "configobject.hpp"

#include <qstring.h>

namespace nilastia::config {

class DesktopClockBackground : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, false)
    CONFIG_PROPERTY(qreal, opacity, 0.7)
    CONFIG_PROPERTY(bool, blur, true)

public:
    explicit DesktopClockBackground(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

class DesktopClockShadow : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(qreal, opacity, 0.7)
    CONFIG_PROPERTY(qreal, blur, 0.4)

public:
    explicit DesktopClockShadow(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

class DesktopClock : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, false)
    CONFIG_PROPERTY(qreal, scale, 1.0)
    CONFIG_PROPERTY(QString, position, QStringLiteral("middle-center"))
    CONFIG_PROPERTY(bool, invertColors, false)
    CONFIG_PROPERTY(QString, colorMode, QStringLiteral("contrast"))
    CONFIG_PROPERTY(QString, style, QStringLiteral("default"))
    CONFIG_PROPERTY(bool, showWeather, true)
    CONFIG_PROPERTY(bool, showDate, true)
    CONFIG_SUBOBJECT(DesktopClockBackground, background)
    CONFIG_SUBOBJECT(DesktopClockShadow, shadow)

public:
    explicit DesktopClock(QObject* parent = nullptr)
        : ConfigObject(parent)
        , m_background(new DesktopClockBackground(this))
        , m_shadow(new DesktopClockShadow(this)) {}
};

class BackgroundVisualiser : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, false)
    CONFIG_PROPERTY(bool, autoHide, true)
    CONFIG_PROPERTY(bool, blur, false)
    CONFIG_PROPERTY(qreal, rounding, 1)
    CONFIG_PROPERTY(qreal, spacing, 1)

public:
    explicit BackgroundVisualiser(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

class BackgroundConfig : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(bool, wallpaperEnabled, true)
    CONFIG_PROPERTY(bool, backdropEnabled, true)
    CONFIG_PROPERTY(bool, backdropUseMainWallpaper, true)
    CONFIG_PROPERTY(bool, backdropHideWallpaper, false)
    CONFIG_PROPERTY(QString, backdropWallpaperPath, QStringLiteral(""))
    CONFIG_PROPERTY(bool, backdropVignetteEnabled, true)
    CONFIG_PROPERTY(qreal, backdropVignetteIntensity, 0.5)
    CONFIG_PROPERTY(qreal, backdropVignetteRadius, 0.7)
    CONFIG_PROPERTY(qreal, backdropBlurRadius, 32.0)
    CONFIG_PROPERTY(qreal, backdropDim, 35.0)
    CONFIG_PROPERTY(bool, pauseLiveWallpaperOnBattery, true)
    CONFIG_PROPERTY(bool, depthEnabled, false)
    CONFIG_PROPERTY(QString, depthForegroundPath, QStringLiteral(""))
    CONFIG_PROPERTY(qreal, depthOpacity, 1.0)
    CONFIG_PROPERTY(qreal, depthScale, 1.0)
    CONFIG_PROPERTY(qreal, depthOffsetX, 0.0)
    CONFIG_PROPERTY(qreal, depthOffsetY, 0.0)
    CONFIG_PROPERTY(QString, depthModel, QStringLiteral("rmbg-1.4-int8"))
    CONFIG_SUBOBJECT(DesktopClock, desktopClock)
    CONFIG_SUBOBJECT(BackgroundVisualiser, visualiser)

public:
    explicit BackgroundConfig(QObject* parent = nullptr)
        : ConfigObject(parent)
        , m_desktopClock(new DesktopClock(this))
        , m_visualiser(new BackgroundVisualiser(this)) {}
};

} // namespace nilastia::config
