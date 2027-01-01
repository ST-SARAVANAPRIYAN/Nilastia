pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services

// Translucent glassmorphic pill with dual-weight time
StyledRect {
    id: frame
    implicitWidth: col.implicitWidth + 48 * root.clockScale
    implicitHeight: col.implicitHeight + 28 * root.clockScale
    radius: 32 * root.clockScale
    color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.52)
    border.width: 1.5
    border.color: Qt.alpha(Colours.palette.m3primary, 0.4)

    ColumnLayout {
        id: col
        anchors.centerIn: parent
        spacing: 4 * root.clockScale

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 2 * root.clockScale

            StyledText {
                text: {
                    let h = Time.date.getHours();
                    if (Time.clockTimeFormat === "12h") {
                        h = h % 12;
                        if (h === 0) h = 12;
                    }
                    return h < 10 ? "0" + h : "" + h;
                }
                font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 3.5 * root.clockScale).weight(Font.ExtraBold).build()
                color: root.safePrimary
            }

            StyledText {
                text: ":"
                font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 3.3 * root.clockScale).weight(Font.Light).build()
                color: Colours.palette.m3primary
            }

            StyledText {
                text: {
                    const m = Time.date.getMinutes();
                    return m < 10 ? "0" + m : "" + m;
                }
                font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 3.5 * root.clockScale).weight(Font.Light).build()
                color: root.safePrimary
            }

            StyledText {
                visible: Time.clockTimeFormat === "12h" && Time.clockShowAmPm
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 8 * root.clockScale
                Layout.leftMargin: 4 * root.clockScale
                text: Time.format("AP")
                font: Tokens.font.clock.size(Tokens.font.body.medium.pointSize * 0.9 * root.clockScale).weight(Font.Bold).build()
                color: root.safeSecondary
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "")
            text: {
                const d = Config.background.desktopClock.showDate ? Time.format("ddd, d MMM") : "";
                const w = (Config.background.desktopClock.showWeather && Weather.temp !== "") ? Weather.temp : "";
                return (d && w) ? `${d}  •  ${w}` : (d || w);
            }
            font: Tokens.font.clock.size(Tokens.font.body.medium.pointSize * 0.95 * root.clockScale).weight(Font.Medium).build()
            color: root.safeSecondary
        }
    }
}
