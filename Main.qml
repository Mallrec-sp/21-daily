// Author: Mallrec
import QtQuick

Window {
    width: 390
    height: 844
    visible: true
    title: "21-daily"
    color: "#F6F8F3"

    Column {
        anchors.centerIn: parent
        spacing: 20

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 84
            height: 84
            radius: 24
            color: "#165748"

            Text {
                anchors.centerIn: parent
                text: "21"
                font.pixelSize: 40
                font.bold: true
                color: "#D9F7A4"
            }
        }

        Text {
            text: "21-daily"
            font.pixelSize: 30
            font.bold: true
            color: "#173D33"
        }
    }
}
