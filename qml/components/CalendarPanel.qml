// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Column {
    id: panel
    required property HomeViewModel home
    width: parent.width

    Item {
        width: parent.width
        height: 54
        AbstractButton {
            id: month
            width: caption.width + 28
            height: parent.height
            onClicked: panel.home.toggleMonth()
            Accessible.name: caption.text + (panel.home.expanded ? qsTr("，收起月历") : qsTr("，展开月历"))
            Text {
                id: caption
                anchors.verticalCenter: parent.verticalCenter
                text: panel.home.monthLabel
                font.pixelSize: 23
                font.bold: true
                color: "#133D33"
            }
            Chevron {
                x: caption.width + 11
                anchors.verticalCenter: parent.verticalCenter
                rotation: panel.home.expanded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 160 } }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: -8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            AbstractButton {
                width: 42
                height: 44
                Accessible.name: panel.home.expanded ? qsTr("上个月") : qsTr("上一周")
                onClicked: panel.home.shift(-1)
                Chevron { anchors.centerIn: parent; rotation: 90 }
            }
            AbstractButton {
                id: todayButton
                width: 54
                height: 44
                text: qsTr("今天")
                onClicked: panel.home.goToday()
                background: Rectangle {
                    anchors.centerIn: parent
                    width: 52
                    height: 30
                    radius: 15
                    color: "#E1EFE5"
                }
                contentItem: Text {
                    text: todayButton.text
                    font.pixelSize: 13
                    font.bold: true
                    color: "#185F48"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
            AbstractButton {
                width: 42
                height: 44
                enabled: panel.home.canAdvance
                opacity: enabled ? 1 : 0.25
                Accessible.name: panel.home.expanded ? qsTr("下个月") : qsTr("下一周")
                onClicked: panel.home.shift(1)
                Chevron { anchors.centerIn: parent; rotation: -90 }
            }
        }
    }
    Row {
        width: parent.width
        Repeater {
            model: [qsTr("一"), qsTr("二"), qsTr("三"), qsTr("四"), qsTr("五"), qsTr("六"), qsTr("日")]
            Text {
                required property string modelData
                width: panel.width / 7
                height: 31
                text: modelData
                font.pixelSize: 13
                color: "#6B8077"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
    Grid {
        columns: 7
        DragHandler {
            target: null
            yAxis.enabled: false
            property real distance: 0
            onTranslationChanged: if (active) distance = activeTranslation.x
            onActiveChanged: {
                if (active)
                    distance = 0
                else if (Math.abs(distance) > 44)
                    panel.home.shift(distance > 0 ? -1 : 1)
            }
        }
        width: parent.width
        Repeater {
            model: panel.home.days
            AbstractButton {
                id: cell
                required property int index
                required property var modelData
                width: panel.width / 7
                height: 44
                enabled: !modelData.future
                Accessible.name: modelData.label + (modelData.marked ? qsTr("，有打卡") : "")
                Accessible.checked: modelData.selected
                onClicked: panel.home.selectDay(index)
                background: Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(40, cell.width - 2)
                    height: width
                    radius: width / 2
                    color: cell.modelData.selected ? "#185C48" : cell.down ? "#E1EFE5" : "transparent"
                    border.color: "#185C48"
                    border.width: cell.modelData.today ? 1 : 0
                }
                contentItem: Text {
                    text: cell.modelData.number
                    font.pixelSize: 16
                    font.bold: cell.modelData.selected || cell.modelData.today
                    color: cell.modelData.selected ? "#FFFFFF" : cell.modelData.future || cell.modelData.outside
                           ? "#A6B6AE" : "#173D33"
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    visible: cell.modelData.marked
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 33
                    width: 4
                    height: 4
                    radius: 2
                    color: cell.modelData.selected ? "#D9F7A4" : "#218264"
                }
            }
        }
    }
    AbstractButton {
        width: parent.width
        height: 24
        onClicked: panel.home.toggleMonth()
        Accessible.name: panel.home.expanded ? qsTr("收起月历") : qsTr("展开月历")
        Rectangle {
            anchors.centerIn: parent
            width: 34
            height: 4
            radius: 2
            color: "#CDDAD1"
        }
    }

    component Chevron: Item {
        width: 12
        height: 12
        Repeater {
            model: 2
            Rectangle {
                required property int index
                width: 8
                height: 2
                x: index === 0 ? -1 : 4
                y: 5
                radius: 1
                color: "#224F40"
                rotation: index === 0 ? 45 : -45
            }
        }
    }
}
