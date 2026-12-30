// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

ApplicationWindow {
    id: window
    required property HomeViewModel home
    width: 390
    height: 844
    minimumWidth: 300
    minimumHeight: 470
    visible: true
    title: "21-daily"
    color: "#F6F8F3"
    // 在系统安全区内保留原有的 8 像素间距，滚动时也不侵入状态栏。
    topPadding: SafeArea.margins.top + 8
    font.family: Qt.platform.os === "linux" ? "Noto Sans CJK SC" : "sans-serif"
    readonly property var suggestions: [
        qsTr("晨起喝水"), qsTr("阅读 20 分钟"), qsTr("散步 15 分钟"),
        qsTr("冥想 5 分钟"), qsTr("记录心情"), qsTr("早点睡觉")
    ]

    HabitEditor {
        id: editor
        parent: window.contentItem
        home: window.home
    }

    Item {
        id: page
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 36, 520)
        height: parent.height

        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.bottomMargin: 86
            contentWidth: width
            contentHeight: body.implicitHeight + 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            Column {
                id: body
                width: scroll.width
                CalendarPanel { home: window.home }

                Rectangle {
                    id: banner
                    width: parent.width
                    height: 144
                    color: "#165748"
                    radius: 23
                    Image {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: Math.min(218, parent.width * 0.63)
                        height: parent.height
                        source: "resources/valley.svg"
                        sourceSize: Qt.size(654, 432)
                    }
                    Column {
                        x: 21
                        y: 18
                        spacing: 5
                        Text {
                            text: window.home.dayLabel + qsTr("完成")
                            color: "#E6F4E6"
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Row {
                            spacing: 7
                            height: 64
                            Text {
                                id: completedCount
                                text: window.home.completed
                                font.pixelSize: 44
                                font.bold: true
                                color: "#D9F7A4"
                            }
                            Text {
                                anchors.baseline: completedCount.baseline
                                text: "/ " + window.home.count
                                font.pixelSize: 22
                                color: "#E4F5E9"
                            }
                        }
                        Rectangle {
                            width: Math.min(130, banner.width * 0.35)
                            height: 6
                            radius: 3
                            color: "#477D69"
                            Rectangle {
                                height: parent.height
                                radius: 3
                                color: "#D9F7A4"
                                width: window.home.count ? parent.width * window.home.completed / window.home.count : 0
                                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }

                AbstractButton {
                    width: parent.width
                    visible: window.home.error.length > 0 && !editor.visible
                    height: errorText.implicitHeight + 18
                    onClicked: window.home.refresh()
                    contentItem: Text {
                        id: errorText
                        text: window.home.error + qsTr(" · 点击刷新")
                        wrapMode: Text.Wrap
                        color: "#A33832"
                        font.pixelSize: 14
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Item {
                    width: parent.width
                    height: 62
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: window.home.count === 0 && window.home.isToday
                              ? qsTr("从一个小习惯开始") : window.home.dayLabel + qsTr("习惯")
                        font.pixelSize: 19
                        font.bold: true
                        color: "#173D33"
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: window.home.count > 0
                        text: window.home.isFuture ? qsTr("当天可打卡")
                              : !window.home.isToday ? qsTr("历史记录") : window.home.completed === window.home.count
                              ? qsTr("全部完成") : qsTr("还剩 %1 项").arg(window.home.count - window.home.completed)
                        font.pixelSize: 13
                        color: "#557365"
                    }
                }

                Grid {
                    width: parent.width
                    visible: window.home.count === 0 && window.home.isToday
                    columns: 2
                    spacing: 12
                    Repeater {
                        model: window.suggestions
                        AbstractButton {
                            id: preset
                            required property int index
                            required property string modelData
                            width: (body.width - 12) / 2
                            height: Math.min(112, Math.max(84, (scroll.height - 402) / 3))
                            enabled: !window.home.busy
                            text: modelData
                            onClicked: editor.start(modelData, index)
                            scale: down ? 0.97 : 1
                            background: Rectangle {
                                color: Qt.tint(presetIcon.tint, "#4DFFFFFF")
                                radius: 19
                            }
                            HabitIcon {
                                id: presetIcon
                                x: 15
                                y: 12
                                width: 33
                                height: 33
                                kind: preset.index
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                y: 8
                                text: "+"
                                font.pixelSize: 22
                                color: presetIcon.ink
                            }
                            Text {
                                x: 16
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 12
                                text: preset.text
                                font.pixelSize: 16
                                font.bold: true
                                color: "#233F38"
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 10
                    Repeater {
                        model: window.home
                        AbstractButton {
                            id: habit
                            required property int index
                            required property string habitName
                            required property int habitIcon
                            required property int totalDays
                            required property bool done
                            width: body.width
                            height: Math.max(86, name.implicitHeight + 54)
                            enabled: window.home.isToday && !window.home.busy
                            Accessible.name: habitName + (window.home.isFuture ? qsTr("，当天可打卡")
                                             : done ? qsTr("，已打卡，可撤销") : qsTr("，打卡"))
                            onClicked: window.home.toggleHabit(index)
                            background: Rectangle {
                                color: habit.down ? "#E2EDE6" : "#FFFFFF"
                                radius: 20
                                border.color: "#E6EEE6"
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
                                    kind: habit.habitIcon
                                }
                            }
                            Column {
                                anchors.left: tile.right
                                anchors.leftMargin: 12
                                anchors.right: action.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Text {
                                    id: name
                                    text: habit.habitName
                                    textFormat: Text.PlainText
                                    width: parent.width
                                    wrapMode: Text.WrapAnywhere
                                    color: "#173D33"
                                    font.bold: true
                                    font.pixelSize: 16
                                }
                                Text {
                                    text: qsTr("累计 %1 天").arg(habit.totalDays)
                                    color: "#698075"
                                    font.pixelSize: 13
                                }
                            }
                            Rectangle {
                                id: action
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: 78
                                height: 38
                                radius: 19
                                color: habit.done ? "#DCF1DF" : window.home.isToday ? "#165748" : "#EFF2EF"
                                Text {
                                    anchors.centerIn: parent
                                    text: window.home.isFuture ? qsTr("未开始")
                                          : habit.done ? qsTr("✓ 已打卡") : window.home.isToday ? qsTr("打卡") : qsTr("未打卡")
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: habit.done ? "#20654C" : window.home.isToday ? "white" : "#6C8178"
                                }
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    topPadding: 14
                    visible: window.home.isToday ? window.home.completed > 0 : window.home.count === 0
                    text: window.home.isToday ? qsTr("再次点击已打卡的习惯即可撤销") : qsTr("这一天还没有习惯")
                    font.pixelSize: 13
                    color: "#61786E"
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
        AbstractButton {
            id: add
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            width: parent.width
            height: 56
            enabled: !window.home.busy
            text: window.home.isToday ? qsTr("新建习惯") : qsTr("回到今天")
            onClicked: {
                if (window.home.isToday)
                    editor.start("", 0)
                else
                    window.home.goToday()
            }
            background: Rectangle {
                radius: 20
                color: add.down ? "#103E34" : "#165748"
            }
            contentItem: Text {
                text: (window.home.isToday ? "＋  " : "") + add.text
                color: "#FFFFFF"
                font.pixelSize: 17
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
