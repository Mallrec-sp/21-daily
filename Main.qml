// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models
import "qml/components"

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

    UpdateModel {
        id: updater
        onUpdateOffered: updateDialog.open()
    }
    Timer {
        interval: 1200
        running: Qt.platform.os === "android"
        onTriggered: updater.check(true)
    }
    SettingsPage {
        id: settings
        updates: updater
        onShowAbout: aboutPage.open()
    }
    SettingsPage {
        id: aboutPage
        updates: updater
        about: true
    }
    UpdateDialog {
        id: updateDialog
        updates: updater
    }

    DeleteHabitDialog {
        id: deletion
        parent: window.contentItem
        home: window.home
    }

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
            onMovementStarted: habitList.openId = 0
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
                                font.weight: Qt.platform.os === "android" ? Font.Medium : Font.Bold
                                color: "#233F38"
                            }
                        }
                    }
                }

                Column {
                    id: habitList
                    width: parent.width
                    spacing: 10
                    property var openId: 0
                    property int slideDuration: 320
                    readonly property int liftDuration: 110
                    enabled: !slide.running
                    move: Transition {
                        id: slide
                        SequentialAnimation {
                            PauseAnimation { duration: habitList.liftDuration }
                            NumberAnimation {
                                properties: "y"
                                duration: habitList.slideDuration
                                easing.type: Easing.InOutSine
                            }
                        }
                    }
                    Connections {
                        target: window.home
                        function onChanged() { habitList.openId = 0 }
                        function onRowsAboutToBeMoved(source, first, last, destination, row) {
                            const card = cards.itemAt(first)
                            if (!card)
                                return
                            const distance = row > first ? row - first - 1 : first - row
                            habitList.slideDuration = 290 + 35 * Math.min(distance, 5)
                            card.liftForMove(habitList.liftDuration, habitList.slideDuration)
                        }
                    }
                    Repeater {
                        id: cards
                        model: window.home
                        HabitCard {
                            id: habit
                            width: body.width
                            home: window.home
                            opened: habitList.openId === habitId
                            onReveal: show => habitList.openId = show ? habit.habitId : 0
                            onRequestDelete: {
                                habitList.openId = 0
                                deletion.confirm(habitId, habitName, habitIcon, totalDays, done)
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    topPadding: 14
                    visible: window.home.isToday ? window.home.count > 0 : window.home.count === 0
                    text: !window.home.isToday ? qsTr("这一天还没有习惯")
                          : window.home.completed > 0 ? qsTr("左滑取消打卡  ·  长按删除习惯") : qsTr("长按卡片可删除习惯")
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
            width: parent.width - preferences.width - 12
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
        AbstractButton {
            id: preferences
            anchors.right: parent.right
            anchors.bottom: add.bottom
            width: 56
            height: 56
            Accessible.name: qsTr("设置")
            onClicked: settings.open()
            background: Rectangle {
                color: preferences.down ? "#CEE4D6" : "#E1EFE5"
                radius: 20
            }
            Image {
                anchors.centerIn: parent
                width: 26
                height: 26
                sourceSize: Qt.size(78, 78)
                source: "resources/settings.svg"
            }
        }
    }
}
