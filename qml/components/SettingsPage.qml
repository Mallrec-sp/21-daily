// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Popup {
    id: screen
    required property UpdateModel updates
    property bool about: false
    signal showAbout()
    parent: Overlay.overlay
    width: parent.width
    height: parent.height
    padding: 0
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    background: Rectangle { color: "#F6F8F3" }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 170 }
        NumberAnimation { property: "x"; from: 56; to: 0; duration: 235; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: 155 }
        NumberAnimation { property: "x"; to: 48; duration: 170; easing.type: Easing.InCubic }
    }
    component LabelText: Text {
        color: "#173D33"
        textFormat: Text.PlainText
        font.pixelSize: 16
        font.weight: Font.Medium
    }
    component MenuRow: AbstractButton {
        id: row
        required property string hint
        property bool arrow: true
        width: parent.width
        height: 72
        Accessible.name: text + "，" + hint
        background: Rectangle {
            radius: 20
            color: row.down ? "#EAF3EC" : "white"
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: 18
            width: parent.width - (row.arrow ? 58 : 92)
            spacing: 4
            LabelText { text: row.text }
            LabelText {
                width: parent.width
                elide: Text.ElideRight
                text: row.hint
                font.pixelSize: 13
                color: "#60786C"
            }
        }
        LabelText {
            visible: row.arrow
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: "›"
            color: "#668476"
            font.pixelSize: 25
        }
    }
    contentItem: Item {
        Item {
            id: header
            y: SafeArea.margins.top + 8
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 24, 532)
            height: 54
            AbstractButton {
                id: back
                width: 48
                height: 48
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: qsTr("返回")
                onClicked: screen.close()
                background: Rectangle { radius: 17; color: back.down ? "#D5E8DC" : "#E5F0E7" }
                LabelText { anchors.centerIn: parent; text: "‹"; font.pixelSize: 30 }
            }
            LabelText {
                anchors.centerIn: parent
                text: screen.about ? qsTr("关于应用") : qsTr("设置")
                font.pixelSize: 20
                font.bold: true
            }
        }
        Flickable {
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 36, 520)
            clip: true
            contentHeight: body.implicitHeight + 36 + SafeArea.margins.bottom
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                width: parent.width
                spacing: 12
                topPadding: 22
                Rectangle {
                    width: parent.width
                    height: 147
                    color: "#165748"
                    radius: 24
                    Image {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width * 0.55, 213)
                        height: width * 144/218
                        source: "../../resources/valley.svg"
                        sourceSize: Qt.size(654, 432)
                    }
                    Column {
                        x: 20
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Image {
                            width: 50
                            height: 50
                            source: "../../resources/app-icon.svg"
                            sourceSize: Qt.size(150, 150)
                        }
                        LabelText { text: "21-daily"; color: "white"; font.pixelSize: 22; font.bold: true }
                        LabelText { text: "v" + screen.updates.version + "  (" + screen.updates.versionCode + ")"; color: "#CFE9CF"; font.pixelSize: 14 }
                    }
                }
                LabelText {
                    topPadding: 12
                    text: screen.about ? qsTr("每天一点，慢慢养成") : qsTr("版本更新")
                    font.pixelSize: 18
                    font.bold: true
                }
                MenuRow {
                    id: autoCheck
                    visible: !screen.about && Qt.platform.os === "android"
                    text: qsTr("启动时自动检查")
                    hint: qsTr("仅检查版本，不自动下载")
                    arrow: false
                    checkable: true
                    checked: screen.updates.automatic
                    onToggled: screen.updates.automatic = checked
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        width: 49
                        height: 29
                        radius: 15
                        color: autoCheck.checked ? "#207457" : "#C6D2CA"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 23
                            height: 23
                            radius: 12
                            color: "white"
                            x: autoCheck.checked ? 23 : 3
                            Behavior on x { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                MenuRow {
                    visible: !screen.about && Qt.platform.os === "android"
                    text: screen.updates.state === UpdateModel.Available ? qsTr("查看新版本") :
                          screen.updates.state === UpdateModel.Ready || screen.updates.state === UpdateModel.PermissionRequired
                          ? qsTr("继续安装") : qsTr("检查更新")
                    hint: screen.updates.message || qsTr("当前版本 v") + screen.updates.version
                    onClicked: screen.updates.check(false)
                }
                MenuRow {
                    visible: !screen.about
                    text: qsTr("关于应用")
                    hint: qsTr("应用介绍与数据说明")
                    onClicked: screen.showAbout()
                }
                Rectangle {
                    visible: screen.about
                    width: parent.width
                    radius: 20
                    height: description.implicitHeight + 36
                    color: "white"
                    LabelText {
                        id: description
                        anchors.centerIn: parent
                        width: parent.width - 36
                        wrapMode: Text.Wrap
                        lineHeight: 1.35
                        font.pixelSize: 15
                        text: qsTr("21-daily 帮你记录每天的习惯。每天打卡一次，左滑可撤销当天的打卡，展开月历可以回看过去的坚持。累计天数不限 21 天。\n\n习惯和打卡记录保存在设备本地，无需登录。检查更新只向 Mallrec Store 发送应用包名和版本号，不上传习惯记录。")
                    }
                }
                MenuRow {
                    visible: screen.about || Qt.platform.os !== "android"
                    text: qsTr("前往 Mallrec Store")
                    hint: "mallrec.xyz/store"
                    onClicked: Qt.openUrlExternally("https://mallrec.xyz/store/#/app/com.mallrec.daily21")
                }
            }
        }
    }
}
