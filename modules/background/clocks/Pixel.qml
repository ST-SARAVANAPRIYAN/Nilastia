pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services

// Google Pixel / notsopreety/quickshell-clock stacked layout
ColumnLayout {
    id: layout
    spacing: -18 * root.clockScale

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        text: {
            let h = Time.date.getHours();
            if (Time.clockTimeFormat === "12h") {
                h = h % 12;
                if (h === 0) h = 12;
            }
            return h < 10 ? "0" + h : "" + h;
        }
        font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 4.6 * root.clockScale).weight(Font.DemiBold).build()
        color: root.safePrimary
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        text: {
            const m = Time.date.getMinutes();
            return m < 10 ? "0" + m : "" + m;
        }
        font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 4.6 * root.clockScale).weight(Font.DemiBold).build()
        color: root.safeSecondary
    }

    StyledRect {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 18 * root.clockScale
        visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "") || (Time.clockTimeFormat === "12h" && Time.clockShowAmPm)
        implicitWidth: pillRow.implicitWidth + 24 * root.clockScale
        implicitHeight: pillRow.implicitHeight + 10 * root.clockScale
        radius: implicitHeight / 2
        color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.55)
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.5)

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: 8 * root.clockScale

            StyledText {
                visible: Config.background.desktopClock.showDate
                text: Time.format("ddd, MMM d")
                font: Tokens.font.clock.size(Tokens.font.title.small.pointSize * 0.95 * root.clockScale).weight(Font.Medium).build()
                color: root.safePrimary
            }

            StyledRect {
                visible: Config.background.desktopClock.showDate && Config.background.desktopClock.showWeather && Weather.temp !== ""
                implicitWidth: 4 * root.clockScale
                implicitHeight: 4 * root.clockScale
                radius: 2 * root.clockScale
                color: Colours.palette.m3primary
            }

            StyledText {
                visible: Config.background.desktopClock.showWeather && Weather.temp !== ""
                text: Weather.temp
                font: Tokens.font.clock.size(Tokens.font.title.small.pointSize * 0.95 * root.clockScale).weight(Font.Medium).build()
                color: root.safeSecondary
            }

            StyledText {
                visible: Time.clockTimeFormat === "12h" && Time.clockShowAmPm
                text: Time.format("AP")
                font: Tokens.font.clock.size(Tokens.font.body.small.pointSize * 0.9 * root.clockScale).weight(Font.Bold).build()
                color: Colours.palette.m3primary
            }
        }
    }
}
