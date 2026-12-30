// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Popup {
    id: dialog
    required property HomeViewModel home
    property var selectedId: 0
    property string selectedName
    property int selectedIcon
    property int selectedDays
    property bool checkedToday
    readonly property bool compact: parent.height < 440

    function confirm(id, name, icon, days, done) {
        selectedId = id
        selectedName = name
        selectedIcon = icon
        selectedDays = days
        checkedToday = done
        open()
    }

    anchors.centerIn: parent
    width: Math.min(parent.width - 38, 358)
    padding: compact ? 14 : 22
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { radius: 28; color: "#FFFFFF" }
    Overlay.modal: Rectangle { color: "#780D281F" }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 145 }
        NumberAnimation { property: "scale"; from: 0.93; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: 115 }
    }

    contentItem: Column {
        spacing: dialog.compact ? 8 : 16
        Rectangle {
            visible: !dialog.compact
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56
            height: 56
            radius: 28
            color: "#FFEBE6"
            Canvas {
                anchors.centerIn: parent
                width: 30
                height: 30
                onPaint: {
                    const c = getContext("2d")
                    c.reset()
                    c.lineWidth = 2.1
                    c.lineJoin = "round"
                    c.lineCap = "round"
                    c.strokeStyle = "#BC463C"
                    c.path = "M4 8 H26 M11 8 V5 Q11 3 13 3 H17 Q19 3 19 5 V8 M7 8 L8 24 Q8 27 11 27 H19 Q22 27 22 24 L23 8 M12 13 V21 M18 13 V21"
                    c.stroke()
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("删除这个习惯？")
            font.pixelSize: 21
            font.bold: true
            color: "#173D33"
        }
        Rectangle {
            width: parent.width
            height: Math.max(68, details.implicitHeight + 22)
            radius: 16
            color: "#F4F7F3"
            Rectangle {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: 13
                color: icon.tint
                HabitIcon {
                    id: icon
                    anchors.centerIn: parent
                    width: 27
                    height: 27
                    kind: dialog.selectedIcon
                }
            }
            Column {
                id: details
                anchors.verticalCenter: parent.verticalCenter
                x: 64
                width: parent.width - x - 10
                spacing: 2
                Text {
                    width: parent.width
                    text: dialog.selectedName
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                    font.pixelSize: 16
                    font.weight: Qt.platform.os === "android" ? Font.Medium : Font.Bold
                    color: "#173D33"
                }
                Text {
                    text: qsTr("累计打卡 %1 天").arg(dialog.selectedDays)
                    font.pixelSize: 13
                    color: "#5F786C"
                }
            }
        }
        Text {
            width: parent.width
            text: (dialog.checkedToday ? qsTr("今天的打卡会一并取消。") : qsTr("从今天起不再显示这项习惯。"))
                  + (dialog.selectedDays > (dialog.checkedToday ? 1 : 0) ? qsTr("\n以往的记录仍可在日历中查看。") : "")
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 14
            lineHeight: 1.3
            color: "#506B60"
            wrapMode: Text.Wrap
        }
        Row {
            width: parent.width
            spacing: 12
            DialogAction {
                text: qsTr("取消")
                onClicked: dialog.close()
            }
            DialogAction {
                destructive: true
                text: qsTr("删除")
                enabled: dialog.home.isToday && !dialog.home.busy
                onClicked: {
                    dialog.home.removeHabit(dialog.selectedId)
                    dialog.close()
                }
            }
        }
    }

    component DialogAction: AbstractButton {
        id: action
        property bool destructive: false
        width: (parent.width - 12) / 2
        height: 48
        background: Rectangle {
            radius: 16
            color: action.destructive ? (action.down ? "#A3362E" : "#C4463C")
                                     : (action.down ? "#DCE9E1" : "#EDF3EE")
        }
        contentItem: Text {
            text: action.text
            font.bold: true
            font.pixelSize: 16
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: action.destructive ? "#FFFFFF" : "#265844"
        }
    }
}
