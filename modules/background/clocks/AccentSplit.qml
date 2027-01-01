pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services

// Project Infinity X asymmetric accent-bar layout
RowLayout {
    id: layout
    spacing: 14 * root.clockScale

    StyledRect {
        implicitWidth: 6 * root.clockScale
        implicitHeight: infoCol.implicitHeight
        radius: 3 * root.clockScale
        color: Colours.palette.m3primary
    }

    ColumnLayout {
        id: infoCol
        spacing: -4 * root.clockScale

        RowLayout {
            spacing: 8 * root.clockScale

            StyledText {
                text: {
                    let h = Time.date.getHours();
                    let m = Time.date.getMinutes();
                    if (Time.clockTimeFormat === "12h") {
                        h = h % 12;
                        if (h === 0) h = 12;
                    }
                    return (h < 10 ? "0" + h : "" + h) + ":" + (m < 10 ? "0" + m : "" + m);
                }
                font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 4.0 * root.clockScale).weight(Font.ExtraBold).build()
                color: root.safePrimary
            }

            StyledText {
                visible: Time.clockTimeFormat === "12h" && Time.clockShowAmPm
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 10 * root.clockScale
                text: Time.format("AP")
                font: Tokens.font.clock.size(Tokens.font.title.small.pointSize * 0.95 * root.clockScale).weight(Font.Bold).build()
                color: Colours.palette.m3primary
            }
        }

        StyledText {
            visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "")
            text: {
                const d = Config.background.desktopClock.showDate ? Time.format("dddd, MMMM d") : "";
                const w = (Config.background.desktopClock.showWeather && Weather.description !== "") ? `${Weather.temp} ${Weather.description}` : "";
                return (d && w) ? `${d} • ${w}` : (d || w);
            }
            font: Tokens.font.clock.size(Tokens.font.title.small.pointSize * 0.95 * root.clockScale).weight(Font.Medium).build()
            color: root.safeSecondary
        }
    }
}
