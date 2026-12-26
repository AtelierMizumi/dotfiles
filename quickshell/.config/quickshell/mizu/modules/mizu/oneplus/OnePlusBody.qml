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

    // Where the keys are: { power: { side, y, z, length } ... }, from precomputed bounds (format 2) or vertices (format 1).
    readonly property var keys: {
        const k = { power: { side: 1, y: 58, z: 0, length: 60 }, volume: { side: 1, y: 170, z: 0, length: 118 } }
        for (const part of root.model ? root.model.parts : []) {
            if (part.key === "" || (k[part.key] && k[part.key].own))
                continue
            const b = part.bounds ? part.bounds : bounds(part.p)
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

    property var _materials: []
    property var _textures: ({})

    Component {
        id: pictureComponent
        Texture {
            property string file: ""
            property bool spun: false
            source: file === "" ? "" : "file://" + root.folder + "/" + file
            generateMipmaps: true
            mipFilter: Texture.Linear
            pivotU: 0.5
            pivotV: 0.5
            rotationUV: spun ? root.shine : 0
        }
    }

    Component {
        id: coatedComponent
        CustomMaterial {     // glass that is seen by what it reflects
            id: coated
            property var coatSpec: null
            property color tint: coatSpec ? coatSpec.tint : "white"
            property color rim: coatSpec ? coatSpec.rim : "white"
            property real face: coatSpec ? coatSpec.face : 0
            property real solid: coatSpec && coatSpec.solid ? 1 : 0
            property real flat_: coatSpec && coatSpec.flat ? 1 : 0
            shadingMode: CustomMaterial.Shaded
            sourceBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.SrcAlpha
            destinationBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha
            // Alpha adds up instead: what is behind the glass is the phone, and it stays as opaque as it was.
            sourceAlphaBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.One
            destinationAlphaBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha
            fragmentShader: "coat.frag"
        }
    }

    Component {
        id: plainComponent
        PrincipledMaterial {
            property var look: ({})
            property bool packed: false
            property var colourTex: null
            property var metalTex: null
            property var roughTex: null
            readonly property bool lit: root.lamp && look.name === "flash"
            baseColor: look.name === "back" ? root.finish : (look.color ?? "white")
            baseColorMap: colourTex
            metalness: look.metal ?? 0
            metalnessMap: metalTex
            metalnessChannel: packed ? Material.B : Material.R
            roughness: look.rough ?? 0.5
            roughnessMap: roughTex
            roughnessChannel: packed ? Material.G : Material.R
            specularAmount: Math.min(1, (look.spec ?? 0.5) * 2)
            clearcoatAmount: look.coat ?? 0
            clearcoatRoughnessAmount: 0.03
            opacity: look.alpha ?? 1
            alphaMode: (look.alpha ?? 1) < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
            emissiveFactor: lit ? Qt.vector3d(3, 2.8, 2.3) : Qt.vector3d(0, 0, 0)
        }
    }

    Component {
        id: proceduralComponent
        ProceduralMesh {
            property var partData: null
            positions: partData ? root.triples(partData.p) : []
            normals: partData ? root.triples(partData.n) : []
            uv0s: partData ? root.pairs(partData.t) : []
            indexes: partData ? partData.i : []
        }
    }

    function _texFor(file, spun) {
        if (!file)
            return null
        const k = spun ? file + "#disc" : file
        if (root._textures[k])
            return root._textures[k]
        const tex = pictureComponent.createObject(root, { file: file, spun: spun })
        root._textures[k] = tex
        return tex
    }

    function _clearMaterials() {
        for (const m of root._materials) {
            if (m)
                m.destroy()
        }
        root._materials = []
        for (const k in root._textures) {
            if (root._textures[k])
                root._textures[k].destroy()
        }
        root._textures = ({})
    }

    function _rebuildMaterials() {
        root._clearMaterials()
        if (!root.model || !Array.isArray(root.model.looks))
            return
        const built = []
        for (const look of root.model.looks) {
            const coat = root.coats[look.name] ?? null
            if (coat) {
                built.push(coatedComponent.createObject(root, { coatSpec: coat }))
            } else {
                const packed = !!look.roughMap && look.roughMap === look.metalMap
                const cTex = root._texFor(look.map ?? "", look.name === "disc")
                const mTex = root._texFor(look.metalMap ?? "", false)
                const rTex = root._texFor(look.roughMap ?? "", false)
                built.push(plainComponent.createObject(root, {
                    look: look,
                    packed: packed,
                    colourTex: cTex,
                    metalTex: mTex,
                    roughTex: rTex
                }))
            }
        }
        root._materials = built
    }

    onModelChanged: root._rebuildMaterials()
    onFolderChanged: root._rebuildMaterials()
    Component.onCompleted: root._rebuildMaterials()
    Component.onDestruction: root._clearMaterials()

    Repeater3D {
        model: root.model ? root.model.parts : []

        Model {
            id: part

            required property var modelData
            readonly property string key: modelData.key
            readonly property var look: root.model.looks[modelData.look]
            readonly property var at: key === "" ? null : root.keys[key]
            property var _fallbackGeo: null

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

            source: modelData.mesh ? "file://" + root.folder + "/" + modelData.mesh : ""
            materials: root._materials[modelData.look] ? [root._materials[modelData.look]] : []

            Component.onCompleted: {
                if (!part.modelData.mesh) {
                    part._fallbackGeo = proceduralComponent.createObject(part, { partData: part.modelData })
                    part.geometry = part._fallbackGeo
                }
            }
            Component.onDestruction: {
                if (part._fallbackGeo)
                    part._fallbackGeo.destroy()
            }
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
