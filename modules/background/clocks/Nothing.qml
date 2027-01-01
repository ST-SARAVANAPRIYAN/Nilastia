pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Nilastia.Config
import qs.components
import qs.services

// NothingOS / OSOM technical mono clock with live seconds
ColumnLayout {
    id: layout
    spacing: 6 * root.clockScale

    SystemClock {
        id: secClock
        precision: SystemClock.Seconds
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "")
        text: {
            const d = Config.background.desktopClock.showDate ? Time.format("ddd • dd MMM yyyy").toUpperCase() : "";
            const w = (Config.background.desktopClock.showWeather && Weather.temp !== "") ? Weather.temp : "";
            return (d && w) ? `${d} • ${w}` : (d || w);
        }
        font: Tokens.font.mono.size(Tokens.font.body.small.pointSize * 0.95 * root.clockScale).letterSpacing(2.5).weight(Font.Medium).build()
        color: root.safeTertiary
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 6 * root.clockScale

        StyledText {
            text: {
                let h = secClock.date.getHours();
                if (Time.clockTimeFormat === "12h") {
                    h = h % 12;
                    if (h === 0) h = 12;
                }
                const m = secClock.date.getMinutes();
                return (h < 10 ? "0" + h : "" + h) + ":" + (m < 10 ? "0" + m : "" + m);
            }
            font: Tokens.font.mono.size(Tokens.font.headline.medium.pointSize * 3.8 * root.clockScale).letterSpacing(3).weight(Font.Bold).build()
            color: root.safePrimary
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 8 * root.clockScale
            spacing: 0

            StyledText {
                visible: Time.clockTimeFormat === "12h" && Time.clockShowAmPm
                text: Time.format("AP")
                font: Tokens.font.mono.size(Tokens.font.body.small.pointSize * 0.8 * root.clockScale).weight(Font.Bold).build()
                color: root.safeSecondary
            }

            StyledText {
                text: {
                    const s = secClock.date.getSeconds();
                    return s < 10 ? "0" + s : "" + s;
                }
                font: Tokens.font.mono.size(Tokens.font.title.large.pointSize * 1.15 * root.clockScale).weight(Font.Bold).build()
                color: Colours.palette.m3primary
            }
        }
    }
}
