pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services

// iOS / HyperOS tall editorial depth-ready clock
ColumnLayout {
    id: layout
    spacing: -12 * root.clockScale

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: 12 * root.clockScale
        visible: Config.background.desktopClock.showDate || (Config.background.desktopClock.showWeather && Weather.temp !== "")
        text: {
            const d = Config.background.desktopClock.showDate ? Time.format("dddd, d MMMM") : "";
            const w = (Config.background.desktopClock.showWeather && Weather.temp !== "") ? Weather.temp : "";
            return (d && w) ? `${d}  •  ${w}` : (d || w);
        }
        font: Tokens.font.clock.size(Tokens.font.title.medium.pointSize * 1.05 * root.clockScale).weight(Font.DemiBold).build()
        color: root.safeSecondary
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        text: {
            let h = Time.date.getHours();
            let m = Time.date.getMinutes();
            if (Time.clockTimeFormat === "12h") {
                h = h % 12;
                if (h === 0) h = 12;
            }
            return (h < 10 ? "0" + h : "" + h) + ":" + (m < 10 ? "0" + m : "" + m);
        }
        font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize * 5.8 * root.clockScale).letterSpacing(-5).weight(Font.Black).build()
        color: root.safePrimary
    }
}
