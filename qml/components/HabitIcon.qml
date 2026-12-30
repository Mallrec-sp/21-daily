// Author: Mallrec
import QtQuick

Canvas {
    id: icon
    required property int kind
    readonly property color tint: ["#DBECFB", "#FFE7CE", "#DBF1D9", "#EAE2FF", "#FFE1DD", "#DFE7FF"][kind]
    readonly property color ink: ["#2468A8", "#AE571D", "#277550", "#7951AB", "#AE4D48", "#4656A2"][kind]
    readonly property color fill: ["#8BC9FC", "#FFB66D", "#8BD895", "#CBA4F3", "#FFA398", "#A7B7FA"][kind]
    onKindChanged: requestPaint()
    onPaint: {
        const c = getContext("2d")
        c.reset()
        c.scale(width / 36, height / 36)
        c.strokeStyle = ink
        c.fillStyle = fill
        c.lineWidth = 2
        c.lineJoin = "round"
        c.lineCap = "round"
        function shape(path, solid) {
            c.beginPath()
            c.path = path
            if (solid) c.fill()
            c.stroke()
        }
        switch (kind) {
        case 0:
            shape("M18 3 C16 8 7 15 7 22 A11 11 0 0 0 29 22 C29 15 20 8 18 3 Z", true)
            shape("M12 22 Q12 26 16 27", false)
            break
        case 1:
            shape("M3 7 Q12 5 18 10 Q24 5 33 7 V29 Q25 27 18 31 Q11 27 3 29 Z", true)
            shape("M18 10 V31 M8 13 L13 14 M23 14 L28 13 M8 18 L13 19", false)
            break
        case 2:
            shape("M4 26 Q16 27 18 11 L23 8 Q23 15 31 14 L33 25 Q32 30 28 30 H5 Z", true)
            shape("M5 26 H31 M15 19 L19 21 M17 15 L22 17 M4 11 H11 M2 16 H8", false)
            break
        case 3:
            shape("M18 30 Q3 30 3 14 Q11 14 18 23 Q25 14 33 14 Q33 30 18 30 Z", true)
            shape("M18 28 Q4 17 18 4 Q32 17 18 28 Z", true)
            break
        case 4:
            shape("M18 31 Q3 21 3 13 C3 4 14 3 18 11 C22 3 33 4 33 13 Q33 21 18 31 Z", true)
            shape("M13 17 Q18 23 23 17", false)
            break
        case 5:
            shape("M18 4 A14 14 0 1 0 32 21 Q14 24 18 4 Z", true)
            shape("M27 4 L28 9 L33 10 L28 11 L27 16 L26 11 L21 10 L26 9 Z", true)
            break
        }
    }
}
