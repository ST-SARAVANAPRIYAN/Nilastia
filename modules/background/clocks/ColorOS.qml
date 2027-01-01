pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services

// OnePlus / ColorOS signature accent-first-digit clock
ColumnLayout {
    id: layout
    spacing: 2 * root.clockScale

    readonly property string hourText: {
        let h = Time.date.getHours();
        if (Time.clockTimeFormat === "12h") {
            h = h % 12;
            if (h === 0) h = 12;
        }
        return h < 10 ? "0" + h : "" + h;
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 0

        StyledText {
            text: layout.hourText.charAt(0)
            font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 4.6 * root.clockScale).weight(Font.Bold).build()
            color: root.colorMode === "accent" ? Colours.palette.m3primary : "#EF4444"
        }

        StyledText {
            text: layout.hourText.slice(1) + ":" + (Time.date.getMinutes() < 10 ? "0" : "") + Time.date.getMinutes()
            font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 4.6 * root.clockScale).weight(Font.Bold).build()
            color: root.safePrimary
        }

        StyledText {
            visible: Time.clockTimeFormat === "12h" && Time.clockShowAmPm
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 12 * root.clockScale
            Layout.leftMargin: 6 * root.clockScale
            text: Time.format("AP")
            font: Tokens.font.clock.size(Tokens.font.title.small.pointSize * 0.95 * root.clockScale).weight(Font.DemiBold).build()
            color: root.safeSecondary
        }
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "")
        text: {
            const d = Config.background.desktopClock.showDate ? Time.format("dddd, MMM d") : "";
            const w = (Config.background.desktopClock.showWeather && Weather.temp !== "") ? Weather.temp : "";
            return (d && w) ? `${d}  •  ${w}` : (d || w);
        }
        font: Tokens.font.clock.size(Tokens.font.title.small.pointSize * 0.95 * root.clockScale).letterSpacing(1.2).weight(Font.Medium).build()
        color: root.safeSecondary
    }
}
