pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services

// Xinoxi/Modern-Clock-for-Quickshell inspired layout
ColumnLayout {
    id: layout
    spacing: 4 * root.clockScale

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        text: Time.format("dddd").toUpperCase()
        font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 1.55 * root.clockScale).letterSpacing(7).weight(Font.Black).italic(true).build()
        color: root.safePrimary
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "")
        spacing: 10 * root.clockScale

        StyledRect {
            implicitWidth: 22 * root.clockScale
            implicitHeight: 1.5 * root.clockScale
            color: Colours.palette.m3primary
            opacity: 0.75
        }

        StyledText {
            text: {
                const d = Config.background.desktopClock.showDate ? Time.format("dd MMMM yyyy").toUpperCase() : "";
                const w = (Config.background.desktopClock.showWeather && Weather.temp !== "") ? Weather.temp : "";
                return (d && w) ? `${d}  •  ${w}` : (d || w);
            }
            font: Tokens.font.clock.size(Tokens.font.body.medium.pointSize * 0.9 * root.clockScale).letterSpacing(3).weight(Font.Medium).build()
            color: root.safeTertiary
        }

        StyledRect {
            implicitWidth: 22 * root.clockScale
            implicitHeight: 1.5 * root.clockScale
            color: Colours.palette.m3primary
            opacity: 0.75
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 4 * root.clockScale
        spacing: 6 * root.clockScale

        StyledText {
            text: {
                let h = Time.date.getHours();
                if (Time.clockTimeFormat === "12h") {
                    h = h % 12;
                    if (h === 0) h = 12;
                }
                const m = Time.date.getMinutes();
                return (h < 10 ? "0" + h : "" + h) + ":" + (m < 10 ? "0" + m : "" + m);
            }
            font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 3.1 * root.clockScale).weight(Font.Bold).build()
            color: root.safeSecondary
        }

        StyledText {
            visible: Time.clockTimeFormat === "12h" && Time.clockShowAmPm
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 8 * root.clockScale
            text: Time.format("AP")
            font: Tokens.font.clock.size(Tokens.font.title.medium.pointSize * 0.95 * root.clockScale).weight(Font.DemiBold).build()
            color: Colours.palette.m3primary
        }
    }
}
