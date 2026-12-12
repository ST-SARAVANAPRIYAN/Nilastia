#pragma once

#include "configobject.hpp"

#include <algorithm>

namespace nilastia::config {

class BorderConfig : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(int, thickness, 10)
    CONFIG_PROPERTY(int, rounding, 25)
    CONFIG_PROPERTY(int, smoothing, 20)

    Q_PROPERTY(int minThickness READ minThickness CONSTANT)
    Q_PROPERTY(int clampedThickness READ clampedThickness NOTIFY clampedThicknessChanged)

public:
    explicit BorderConfig(QObject* parent = nullptr)
        : ConfigObject(parent) {
        connect(this, &BorderConfig::enabledChanged, this, &BorderConfig::clampedThicknessChanged);
        connect(this, &BorderConfig::thicknessChanged, this, &BorderConfig::clampedThicknessChanged);
    }

    [[nodiscard]] static int minThickness() { return 2; }

    [[nodiscard]] int clampedThickness() const {
        if (!m_enabled) return 0;
        return std::max(minThickness(), m_thickness);
    }

Q_SIGNALS:
    void clampedThicknessChanged();
};

} // namespace nilastia::config
