import QtQuick
import QtQuick3D
import QtQuick3D.Helpers
import "OnePlusMesh.js" as Mesh

// A phone made by scripts/phone/import_phone.py: phone.json (`model`) and its pictures (in `folder`). 937 units tall,
// its display towards +z. The parts it names as keys move when they are pressed.
Node {
    id: root

    property var model: null
    property string folder: ""
    property var screen: null         // what the display shows, a texture source, or null while it is drawn flat on top
    property bool sideways: false     // that picture is a landscape one
    property color finish: "#ffffff"
    property real shine: 0            // degrees the brushed metal's glint has moved
    property real power: 0            // 0..1 pressed
    property real volume: 0           // -1 its lower end is pressed, 1 its upper end
    property real slider: 0           // 0 down, 1 up
    property bool lamp: false

    // Where the keys are: { power: { side, y, z, length } ... }, from the model, else where a phone usually has them.
    readonly property var keys: {
        const k = { power: { side: 1, y: 58, z: 0, length: 60 }, volume: { side: 1, y: 170, z: 0, length: 118 } }
        for (const part of root.model ? root.model.parts : []) {
            if (part.key === "" || (k[part.key] && k[part.key].own))
                continue
            const b = bounds(part.p)
            k[part.key] = { own: true, side: b.x > 0 ? 1 : -1, y: b.y, z: b.z, length: b.tall }
        }
        return k
    }

    // Looks that are bare glass: how much light they send back from straight ahead, and its colour there and at the rim.
    // A lens coating passes all but a little green; the flat pane over the camera reflects as any glass does.
    readonly property var coats: ({
        element: { tint: "#125232", rim: "#1c2a55", face: 0.03, solid: true },
        cornea: { tint: "#3fd67c", rim: "#7f8fe0", face: 0.03 },
        cover: { tint: "#f4fff8", rim: "#ffffff", face: 0.025, flat: true }
    })

    function bounds(p) {
        let y0 = 1e9, y1 = -1e9, z0 = 1e9, z1 = -1e9, x = 0
        for (let i = 0; i < p.length; i += 3) {
            x += p[i]
            y0 = Math.min(y0, p[i + 1]); y1 = Math.max(y1, p[i + 1])
            z0 = Math.min(z0, p[i + 2]); z1 = Math.max(z1, p[i + 2])
        }
        return { x: x, y: (y0 + y1) / 2, z: (z0 + z1) / 2, tall: y1 - y0 }
    }
    function triples(a) {
        const r = []
        for (let i = 0; i < a.length; i += 3)
            r.push(Qt.vector3d(a[i], a[i + 1], a[i + 2]))
        return r
    }
    function pairs(a) {
        const r = []
        for (let i = 0; i < (a ? a.length : 0); i += 2)
            r.push(Qt.vector2d(a[i], a[i + 1]))
        return r
    }

    component Picture: Texture {
        property string file: ""
        source: file === "" ? "" : "file://" + root.folder + "/" + file
        generateMipmaps: true
        mipFilter: Texture.Linear
    }

    Repeater3D {
        model: root.model ? root.model.parts : []

        Model {
            id: part

            required property var modelData
            readonly property string key: modelData.key
            readonly property var look: root.model.looks[modelData.look]
            readonly property var at: key === "" ? null : root.keys[key]
            readonly property bool packed: !!look.roughMap && look.roughMap === look.metalMap     // glTF's own packing

            objectName: key !== "" ? key : look.name
            pickable: true
            pivot: at ? Qt.vector3d(at.side * 220, at.y, at.z) : Qt.vector3d(0, 0, 0)
            position: {
                if (!at)
                    return Qt.vector3d(0, 0, 0)
                const push = key === "power" ? root.power : key === "volume" ? Math.abs(root.volume) * 0.6 : 0
                return Qt.vector3d(at.side * (220 - 2.1 * push), at.y + (key === "slider" ? 20 * root.slider - 10 : 0), at.z)
            }
            eulerRotation.z: key === "volume" ? root.volume * 1.1 : 0

            geometry: ProceduralMesh {
                positions: root.triples(part.modelData.p)
                normals: root.triples(part.modelData.n)
                uv0s: root.pairs(part.modelData.t)
                indexes: part.modelData.i
            }
            readonly property var coat: root.coats[look.name] ?? null
            materials: [coat ? coated : plain]
            CustomMaterial {     // glass that is seen by what it reflects
                id: coated
                property color tint: part.coat ? part.coat.tint : "white"
                property color rim: part.coat ? part.coat.rim : "white"
                property real face: part.coat ? part.coat.face : 0
                property real solid: part.coat && part.coat.solid ? 1 : 0
                property real flat_: part.coat && part.coat.flat ? 1 : 0
                shadingMode: CustomMaterial.Shaded
                sourceBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.SrcAlpha
                destinationBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha
                // Alpha adds up instead: what is behind the glass is the phone, and it stays as opaque as it was.
                sourceAlphaBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.One
                destinationAlphaBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha
                fragmentShader: "coat.frag"
            }
            PrincipledMaterial {
                id: plain
                readonly property bool lit: root.lamp && part.look.name === "flash"
                baseColor: part.look.name === "back" ? root.finish : part.look.color
                baseColorMap: part.look.map ? colour : null
                metalness: part.look.metal
                metalnessMap: part.look.metalMap ? metal : null
                metalnessChannel: part.packed ? Material.B : Material.R
                roughness: part.look.rough
                roughnessMap: part.look.roughMap ? rough : null
                roughnessChannel: part.packed ? Material.G : Material.R
                specularAmount: Math.min(1, part.look.spec * 2)
                clearcoatAmount: part.look.coat
                clearcoatRoughnessAmount: 0.03
                opacity: part.look.alpha
                alphaMode: part.look.alpha < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
                emissiveFactor: lit ? Qt.vector3d(3, 2.8, 2.3) : Qt.vector3d(0, 0, 0)
            }
            Picture { id: colour; file: part.look.map ?? ""; pivotU: 0.5; pivotV: 0.5; rotationUV: part.look.name === "disc" ? root.shine : 0 }
            Picture { id: metal; file: part.look.metalMap ?? "" }
            Picture { id: rough; file: part.look.roughMap ?? "" }
        }
    }

    // the lit display, a hair above the glass
    Model {
        id: lit
        objectName: "display"
        visible: root.model !== null && root.screen !== null
        pickable: true
        readonly property var mesh: root.model ? Mesh.cap(root.model.display[0], root.model.display[1], root.model.display[2], root.model.front + 0.12) : null
        geometry: ProceduralMesh {
            positions: lit.mesh ? lit.mesh.pos : []
            normals: lit.mesh ? lit.mesh.nor : []
            uv0s: lit.mesh ? lit.mesh.uv : []
            indexes: lit.mesh ? lit.mesh.idx : []
        }
        materials: PrincipledMaterial {
            lighting: PrincipledMaterial.NoLighting
            baseColorMap: Texture {
                sourceItem: root.screen
                generateMipmaps: true
                mipFilter: Texture.Linear
                pivotU: 0.5
                pivotV: 0.5
                rotationUV: root.sideways ? 90 : 0
            }
        }
    }
}
