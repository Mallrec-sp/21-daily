// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Item {
    id: card
    required property HomeViewModel home
    required property int index
    required property var habitId
    required property string habitName
    required property int habitIcon
    required property int totalDays
    required property bool done
    required property bool opened
    signal reveal(bool show)
    signal requestDelete()

    height: Math.max(86, name.implicitHeight + 54)
    enabled: home.isToday && !home.busy
    clip: true
    readonly property real travel: 96
    property real offset: drag.active ? Math.max(0, Math.min(travel, drag.startOffset - drag.distance))
                                      : opened ? travel : 0
    Behavior on offset {
        enabled: !drag.active
        NumberAnimation { duration: 195; easing.type: Easing.OutCubic }
    }

    // 滑动只露出操作。必须再按一次按钮，才会撤销当天的记录。
    AbstractButton {
        id: undo
        x: card.width - card.offset + 8
        width: card.travel - 8
        height: card.height
        visible: card.offset > 0
        enabled: card.opened && card.done && !drag.active
        text: qsTr("取消打卡")
        Accessible.name: card.habitName + "，" + text
        onClicked: {
            card.reveal(false)
            if (card.done)
                card.home.toggleHabit(card.index)
        }
        background: Rectangle {
            radius: 20
            color: undo.down ? "#F7D5AB" : "#FFE9CE"
        }
        Column {
            anchors.centerIn: parent
            spacing: 5
            Canvas {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 25
                height: 25
                onPaint: {
                    const c = getContext("2d")
                    c.reset()
                    c.lineWidth = 2.2
                    c.lineCap = "round"
                    c.lineJoin = "round"
                    c.strokeStyle = "#904419"
                    c.path = "M9 4 L3 10 L9 16 M4 10 H15 A6 6 0 0 1 15 22 H11"
                    c.stroke()
                }
            }
            Text {
                text: undo.text
                font.pixelSize: 14
                font.bold: true
                color: "#854219"
            }
        }
    }

    AbstractButton {
        id: face
        property bool held: false
        width: card.width - card.offset
        height: card.height
        Accessible.name: card.habitName + (card.home.isFuture ? qsTr("，未开始")
                         : card.done ? qsTr("，已打卡") : card.home.isToday ? qsTr("，打卡") : qsTr("，未打卡"))
        Accessible.description: card.done ? qsTr("左滑取消打卡，长按删除习惯") : qsTr("长按删除习惯")
        onPressed: held = false
        onPressAndHold: {
            held = true
            card.requestDelete()
        }
        onClicked: {
            if (held || drag.active)
                return
            card.reveal(false)
            if (!card.done)
                card.home.toggleHabit(card.index)
        }
        background: Rectangle {
            color: face.down ? "#EAF3EC" : "#FFFFFF"
            radius: 20
            border.color: card.done ? "#D7EADC" : "#E6EEE6"
        }
        Rectangle {
            id: tile
            anchors.verticalCenter: parent.verticalCenter
            x: 14
            width: 46
            height: 46
            radius: 15
            color: rowIcon.tint
            HabitIcon {
                id: rowIcon
                anchors.centerIn: parent
                width: 30
                height: 30
                kind: card.habitIcon
            }
        }
        Column {
            x: 72
            width: Math.max(1, card.width - x - 100)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text {
                id: name
                text: card.habitName
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WrapAnywhere
                color: "#173D33"
                font.weight: Qt.platform.os === "android" ? Font.Medium : Font.Bold
                font.pixelSize: 16
            }
            Text {
                text: qsTr("累计 %1 天").arg(card.totalDays)
                color: "#698075"
                font.pixelSize: 13
            }
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 78
            height: 38
            radius: 19
            opacity: Math.max(0, 1 - card.offset / 26)
            color: card.done ? "#DCF1DF" : card.home.isToday ? "#165748" : "#EFF2EF"
            Text {
                anchors.centerIn: parent
                text: card.home.isFuture ? qsTr("未开始")
                      : card.done ? qsTr("✓ 已打卡") : card.home.isToday ? qsTr("打卡") : qsTr("未打卡")
                font.pixelSize: 14
                font.bold: true
                color: card.done ? "#20654C" : card.home.isToday ? "white" : "#6C8178"
            }
        }
    }

    DragHandler {
        id: drag
        target: null
        yAxis.enabled: false
        property real startOffset: 0
        property real distance: 0
        onTranslationChanged: if (active && card.done) distance = activeTranslation.x
        onActiveChanged: {
            if (active) {
                startOffset = card.opened ? card.travel : 0
                distance = 0
            } else {
                card.reveal(card.done && startOffset - distance >= card.travel * 0.4)
            }
        }
    }
}
