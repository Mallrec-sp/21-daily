// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Popup {
    id: dialog
    required property UpdateModel updates
    readonly property bool downloading: updates.state === UpdateModel.Downloading
    readonly property bool permissionRequired: updates.state === UpdateModel.PermissionRequired
    readonly property bool ready: permissionRequired || updates.state === UpdateModel.Ready
    readonly property bool mismatch: updates.state === UpdateModel.SignatureMismatch
    readonly property bool failed: mismatch || updates.state === UpdateModel.DownloadError
    readonly property real progress: updates.size ? updates.received / updates.size : 0
    function megabytes(bytes: real): string {
        return (bytes / 1048576).toFixed(1) + " MB"
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(360, parent.width - 36)
    padding: 20
    modal: true
    focus: true
    closePolicy: downloading ? Popup.NoAutoClose : Popup.CloseOnEscape
    background: Rectangle { radius: 26; color: "#F9FBF7" }
    Overlay.modal: Rectangle { color: "#780D281F" }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        NumberAnimation { property: "scale"; from: 0.92; to: 1; duration: 240; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: 135 }
    }
    component Copy: Text {
        font.pixelSize: 14
        textFormat: Text.PlainText
        color: "#234A3D"
        wrapMode: Text.Wrap
    }
    component ActionButton: AbstractButton {
        id: action
        property bool primary: false
        height: 48
        background: Rectangle {
            radius: 16
            color: action.primary ? (action.down ? "#103E34" : "#165748")
                                  : (action.down ? "#D4E6DA" : "#E5F0E7")
        }
        contentItem: Copy {
            text: action.text
            color: action.primary ? "white" : "#165748"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.bold: true
            font.pixelSize: 16
        }
    }

    contentItem: Column {
        spacing: 18
        Item {
            width: parent.width
            height: 54
            Image {
                width: 54
                height: 54
                sourceSize: Qt.size(162, 162)
                source: "../../resources/app-icon.svg"
            }
            Column {
                x: 66
                width: parent.width - x
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Copy {
                    text: dialog.downloading ? qsTr("正在下载") : dialog.ready ? qsTr("准备安装")
                        : dialog.failed ? qsTr("更新未完成") : qsTr("发现新版本")
                    font.pixelSize: 20
                    font.bold: true
                }
                Copy {
                    width: parent.width
                    text: "v" + dialog.updates.latest + "   ·   " + dialog.megabytes(dialog.updates.size)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    color: "#60786C"
                }
            }
        }
        Flickable {
            width: parent.width
            height: Math.min(details.implicitHeight, Math.max(58, dialog.parent.height - 240), 220)
            contentHeight: details.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: ScrollIndicator {}
            Column {
                id: details
                width: parent.width
                spacing: 10
                Copy {
                    width: parent.width
                    lineHeight: 1.3
                    color: dialog.failed ? "#A13A27" : "#36564A"
                    text: dialog.ready || dialog.failed ? dialog.updates.message
                        : dialog.downloading ? dialog.megabytes(dialog.updates.received) + " / "
                        + dialog.megabytes(dialog.updates.size) + "     " + Math.floor(dialog.progress * 100) + "%"
                        : dialog.updates.notes || qsTr("此版本暂无更新说明。")
                }
                Rectangle {
                    visible: dialog.downloading
                    width: parent.width
                    height: 7
                    radius: 4
                    color: "#DCEAE0"
                    Rectangle {
                        width: parent.width * dialog.progress
                        height: 7
                        radius: 4
                        color: "#27815E"
                        Behavior on width { NumberAnimation { duration: 110 } }
                    }
                }
            }
        }
        Row {
            width: parent.width
            spacing: 10
            ActionButton {
                width: dialog.downloading || dialog.mismatch ? parent.width : (parent.width - parent.spacing) / 2
                text: dialog.downloading ? qsTr("取消下载") : dialog.mismatch ? qsTr("知道了") : qsTr("稍后再说")
                onClicked: {
                    if (dialog.downloading)
                        dialog.updates.cancel()
                    dialog.close()
                }
            }
            ActionButton {
                visible: !dialog.downloading && !dialog.mismatch
                primary: true
                width: (parent.width - parent.spacing) / 2
                text: dialog.permissionRequired ? qsTr("去授权") : dialog.ready ? qsTr("继续安装")
                      : dialog.failed ? qsTr("重新下载") : qsTr("立即更新")
                onClicked: dialog.ready ? dialog.updates.install() : dialog.updates.download()
            }
        }
    }
}
