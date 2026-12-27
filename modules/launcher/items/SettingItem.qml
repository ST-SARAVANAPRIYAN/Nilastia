import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property var modelData
    required property var screenState

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        onClicked: SettingsSearch.openSetting(root.modelData, root.screenState)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.topMargin: Tokens.padding.small
        anchors.bottomMargin: Tokens.padding.small
        spacing: Tokens.spacing.medium

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(root.height * 0.72)
            implicitHeight: implicitWidth
            radius: Tokens.rounding.normal
            color: Colours.palette.m3secondaryContainer

            MaterialIcon {
                anchors.centerIn: parent
                text: root.modelData?.icon ?? "settings"
                color: Colours.palette.m3onSecondaryContainer
                fontStyle: Tokens.font.icon.medium
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.modelData?.title ?? ""
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.modelData?.subtitle ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.m3outline
                elide: Text.ElideRight
            }
        }

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: badgeTxt.implicitWidth + Tokens.padding.medium * 2
            implicitHeight: badgeTxt.implicitHeight + Tokens.padding.extraSmall * 2
            radius: Tokens.rounding.full
            color: Colours.palette.m3surfaceContainerHigh

            StyledText {
                id: badgeTxt
                anchors.centerIn: parent
                text: qsTr("Setting")
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }
    }
}
