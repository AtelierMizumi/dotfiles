import QtQuick
import QtQuick3D
import "OnePlusMesh.js" as Mesh
// A OnePlus 13 in Arctic Dawn. 440 units = 76.5 mm. Every position on the back is measured on OnePlus' own straight-on
// picture (311 px wide there, so 1 px = 1.415 units).
Node {
    id: root
    property var screen: null       // the item shown on the display, or null while it is drawn flat on top instead
    property real view: 0           // how far the back is turned from facing us (radians): the lens cores shift with it, as if deep
    component Metal: PrincipledMaterial { baseColor: "#f3f4f6"; metalness: 1; roughness: 0.16 }
    component Silk: PrincipledMaterial { baseColor: "#dcdcde"; roughness: 0.55; specularAmount: 0.5 }
    component Black: PrincipledMaterial { baseColor: "#030405"; roughness: 0.08; clearcoatAmount: 1; clearcoatRoughnessAmount: 0.02 }
    component Print: PrincipledMaterial { property alias item: tx.sourceItem; property bool solid: false
        lighting: PrincipledMaterial.NoLighting; alphaMode: solid ? PrincipledMaterial.Opaque : PrincipledMaterial.Blend
        baseColorMap: Texture { id: tx; generateMipmaps: true; mipFilter: Texture.Linear } }

    // frame: flat polished sides
    OnePlusMeshModel { z: 3; mesh: Mesh.frame(440, 937, 41, 43, 3); materials: Metal {} }
    OnePlusMeshModel { z: 22.4; mesh: Mesh.frame(441.4, 938.4, 41.7, 1.6, 0.5); materials: PrincipledMaterial { baseColor: "#1a1b1e"; roughness: 0.4 } }
    // front
    OnePlusMeshModel { mesh: Mesh.cap(434, 931, 38, 24.7, false); materials: PrincipledMaterial { lighting: PrincipledMaterial.NoLighting; baseColor: "#050506" } }
    OnePlusMeshModel { visible: root.screen !== null; mesh: Mesh.cap(420, 917, 30, 24.9, false)
        materials: PrincipledMaterial { lighting: PrincipledMaterial.NoLighting; baseColorMap: Texture { sourceItem: root.screen } } }
    // back: silk glass that curves down into the frame on all four sides
    OnePlusMeshModel { z: -14.5; mesh: Mesh.frame(437, 934, 39.5, 28, 12); materials: Silk {} }
    OnePlusMeshModel { z: -14.5; mesh: Mesh.cap(413, 910, 27.5, -14, true); materials: Silk {} }
    OnePlusMeshModel { mesh: Mesh.cap(440, 937, 41, -28.8, true); materials: Print { item: marks } }

    // camera
    Node {
        position: Qt.vector3d(46, 272, 0)
        OnePlusMeshModel { z: -34; mesh: Mesh.frame(299, 299, 149.5, 20, 7); materials: Metal { roughness: 0.1 } }
        OnePlusMeshModel { mesh: Mesh.cap(282, 282, 141, -43.9, true); materials: Metal { roughness: 0.2; baseColor: "#dfe2e6" } }
        OnePlusMeshModel { z: -45; mesh: Mesh.frame(277, 277, 138.5, 4, 1.6); materials: Metal {} }
        OnePlusMeshModel { mesh: Mesh.cap(274, 274, 137, -47.4, true); materials: Print { item: steel; solid: true } }
        Repeater3D {
            model: [[53, 53, 0], [-53, 53, 1], [53, -53, 0], [-53, -53, 2]]
            Node { position: Qt.vector3d(modelData[0], modelData[1], 0)
                OnePlusMeshModel { z: -47; mesh: Mesh.frame(83, 83, 41.5, 3.4, 1.2); materials: Metal { roughness: 0.12 } }
                OnePlusMeshModel { mesh: Mesh.cap(80.5, 80.5, 40.25, -49.1, true); materials: Print { item: [lens, tele, flash][modelData[2]]; solid: true } }
                OnePlusMeshModel { visible: modelData[2] !== 2; x: Math.max(-9, Math.min(9, 13 * Math.tan(root.view))); mesh: Mesh.cap(38.5, 38.5, 19.25, -49.5, true); materials: Print { item: modelData[2] === 1 ? coreTele : core; solid: true } } }
        }
    }

    // keys: rounded, set into the frame. Alert slider on the front's left; volume and power on its right.
    component Key: Node { id: key; property real side: 1; property real len; property real wide: 15; property real out: 3
        property color tint: "#eceef1"; property real shine: 1; property real grain: 0.24
        readonly property real bevel: Math.min(1.6, out * 0.8)
        x: side * 220; eulerRotation.y: side * 90
        OnePlusMeshModel { mesh: Mesh.frame(key.wide, key.len, key.wide / 2 - 0.01, key.out * 2, key.bevel); materials: PrincipledMaterial { baseColor: key.tint; metalness: key.shine; roughness: key.grain } }
        OnePlusMeshModel { mesh: Mesh.cap(key.wide - 2 * key.bevel, key.len - 2 * key.bevel, key.wide / 2 - 0.01 - key.bevel, key.out, false); materials: PrincipledMaterial { baseColor: key.tint; metalness: key.shine; roughness: key.grain } } }
    PrincipledMaterial { id: gapMat; baseColor: "#a9acb2"; roughness: 0.6 }
    PrincipledMaterial { id: recess; baseColor: "#17181b"; roughness: 0.5 }
    Key { side: -1; y: 232; z: 1; len: 62; wide: 19; out: 0.6; tint: "#1b1c1f"; shine: 0; grain: 0.5 }
    Key { side: -1; y: 234; z: 1; len: 40; wide: 14; out: 3.4; tint: "#c9ccd1"; shine: 0.7; grain: 0.5 }
    Key { side: 1; y: 170; z: 1; len: 118 }
    Key { side: 1; y: 58; z: 1; len: 60 }
    Repeater3D { model: [[-1, 300], [1, 300], [-1, -232], [1, -232]]
        Model { source: "#Cube"; position: Qt.vector3d(219.7 * modelData[0], modelData[1], 3); scale: Qt.vector3d(0.01, 0.05, 0.40); materials: gapMat } }
    // bottom: port, speaker, microphone
    Repeater3D { model: [[0, 60, 15], [118, 74, 8], [-86, 9, 9], [-140, 22, 7]]
        Node { position: Qt.vector3d(modelData[0], -468.6, 1); eulerRotation.x: 90
            OnePlusMeshModel { mesh: Mesh.cap(modelData[1], modelData[2], modelData[2] / 2 - 0.01, 0.2, false); materials: recess } } }

    // ===== pictures for the parts above =====
    property Item prints: Item {
        Canvas { id: marks; width: 880; height: 1874
            onPaint: { const c = getContext("2d")
                for (let i = 0; i < 26000; i++) { c.fillStyle = i % 2 ? "rgba(255,255,255,0.16)" : "rgba(70,74,84,0.07)"; c.fillRect(24 + Math.random() * 832, 24 + Math.random() * 1826, 2, 2) }   // silk glass
                const sh = c.createLinearGradient(0, 0, 300, 1874); sh.addColorStop(0, "rgba(255,255,255,0.35)"); sh.addColorStop(0.45, "rgba(255,255,255,0)"); sh.addColorStop(1, "rgba(60,64,76,0.13)")
                c.fillStyle = sh; c.beginPath(); c.roundedRect(18, 18, 844, 1838, 66, 66); c.fill(); c.scale(2, 2)
                let g = c.createLinearGradient(187, 465, 247, 526); g.addColorStop(0, "#a5a8ae"); g.addColorStop(0.5, "#c9ccd1"); g.addColorStop(1, "#8b8e95")
                c.fillStyle = g                                     // the 1+
                c.fillRect(187.4, 468.5, 6.2, 57); c.fillRect(187.4, 519.3, 57.4, 6.2); c.fillRect(238.6, 492.5, 6.2, 33); c.fillRect(187.4, 468.5, 32.8, 6.2)
                c.fillRect(238.4, 457.5, 6.2, 28); c.fillRect(227.5, 468.4, 28, 6.2)
                c.beginPath(); c.moveTo(213.9, 510.9); c.lineTo(213.9, 490.5); c.lineTo(208, 492.5); c.lineTo(208, 487.4); c.lineTo(216, 482.6); c.lineTo(220.2, 482.6); c.lineTo(220.2, 510.9); c.fill()
                g = c.createLinearGradient(370, 131, 380, 163); g.addColorStop(0, "#d3d5d9"); g.addColorStop(1, "#a7aab0")
                c.fillStyle = g                                     // Hasselblad's H
                c.beginPath(); c.moveTo(366, 131); c.lineTo(374.3, 131); c.lineTo(367, 162.2); c.lineTo(359.4, 162.2); c.fill()
                c.beginPath(); c.moveTo(386.6, 131); c.lineTo(394.8, 131); c.lineTo(385.9, 162.2); c.lineTo(377.1, 162.2); c.fill()
                c.fillRect(354.2, 145.6, 27.6, 3.4)
                g = c.createLinearGradient(320, 0, 440, 0); g.addColorStop(0, "#dfe1e5"); g.addColorStop(0.55, "#c2c5ca"); g.addColorStop(0.86, "#a4a7ad"); g.addColorStop(1, "#e3e5e8")
                c.fillStyle = g; c.fillRect(320, 192.9, 113, 7.2); c.fillRect(7, 192.9, 26, 7.2)       // the line
                c.fillStyle = "#3c3f45"; c.fillRect(424, 192.9, 6, 7.2); c.fillRect(7, 192.9, 5, 7.2) } }
        Canvas { id: steel; width: 548; height: 548
            onPaint: { const c = getContext("2d"), g = c.createConicalGradient(274, 274, 0)
                // brightness around the disc, clockwise from the right, read off the picture
                const v = [205, 196, 214, 240, 232, 206, 192, 214, 236, 212, 190, 222, 246, 220, 200, 236, 205]
                for (let i = 0; i < v.length; i++) g.addColorStop(i / (v.length - 1), Qt.rgba(v[i] / 255, (v[i] + 1) / 255, (v[i] + 3) / 255, 1))
                c.fillStyle = g; c.beginPath(); c.arc(274, 274, 274, 0, 7); c.fill()
                c.lineWidth = 1; for (let r = 20; r < 250; r += 4) { c.strokeStyle = r % 8 ? "rgba(255,255,255,0.10)" : "rgba(0,0,0,0.045)"; c.beginPath(); c.arc(274, 274, r, 0, 7); c.stroke() }
                c.strokeStyle = "rgba(90,94,102,0.45)"; c.lineWidth = 2; c.beginPath(); c.arc(274, 274, 256, 0, 7); c.stroke()
                c.fillStyle = "#4a4d53"; c.beginPath(); c.arc(494, 274, 5.5, 0, 7); c.fill() } }
        component Glass: Canvas { property int kind: 0; width: 322; height: 322     // 0 round lens, 1 periscope, 2 flash
            onPaint: { const c = getContext("2d"), m = 161
                function disc(r, col) { c.fillStyle = col; c.beginPath(); c.arc(m, m, r, 0, 7); c.fill() }
                disc(160, "#0a0a0b")
                let g = c.createConicalGradient(m, m, 0.7); for (const [a, k] of [[0, 0.16], [0.12, 0], [0.38, 0], [0.5, 0.13], [0.62, 0], [0.88, 0], [1, 0.16]]) g.addColorStop(a, Qt.rgba(1, 1, 1, k))
                disc(158, g); disc(104, "#060607")
                if (kind === 2) { g = c.createRadialGradient(m - 10, m - 10, 4, m, m, 60); g.addColorStop(0, "#fffdf4"); g.addColorStop(0.75, "#e9dfc6"); g.addColorStop(1, "#b9b09a"); disc(60, g)
                    c.fillStyle = "rgba(120,110,85,0.45)"; c.fillRect(m - 1, m - 58, 2, 116); return }
                g = c.createRadialGradient(m, m, 70, m, m, 104); g.addColorStop(0, "#020203"); g.addColorStop(1, "#111214"); disc(104, g) } }
        component Core: Canvas { property bool square: false; width: 160; height: 160
            onPaint: { const c = getContext("2d"), m = 80; let g = c.createRadialGradient(m, m, 6, m, m, 78)
                g.addColorStop(0, "#2a3a45"); g.addColorStop(0.45, "#0e151a"); g.addColorStop(1, "#040506"); c.fillStyle = g; c.beginPath(); c.arc(m, m, 80, 0, 7); c.fill()
                c.strokeStyle = "rgba(150,162,170,0.6)"; c.lineWidth = 3; c.beginPath(); c.arc(m, m, 76, 0, 7); c.stroke()
                if (square) { c.fillStyle = "#020303"; c.fillRect(m - 38, m - 38, 76, 76); c.strokeStyle = "rgba(120,130,140,0.4)"; c.lineWidth = 2; c.strokeRect(m - 38, m - 38, 76, 76) }
                for (const [x, y, r, a, b] of [[m + 6, m + 28, 32, "rgba(95,215,205,0.65)", "rgba(40,120,120,0)"], [m - 18, m + 14, 20, "rgba(110,120,255,0.35)", "rgba(60,60,160,0)"], [m - 4, m - 16, 22, "rgba(255,255,255,0.95)", "rgba(150,170,190,0)"]]) {
                    g = c.createRadialGradient(x, y, 1, x, y, r); g.addColorStop(0, a); g.addColorStop(1, b); c.fillStyle = g; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill() } } }
        Core { id: core }
        Core { id: coreTele; square: true }
        Glass { id: lens }
        Glass { id: tele; kind: 1 }
        Glass { id: flash; kind: 2 }
    }
}
