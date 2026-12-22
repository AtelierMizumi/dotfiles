import QtQuick
import QtQuick3D
import QtQuick3D.Helpers

// One part of the phone's body: a mesh made by OnePlusMesh.js.
Model {
    required property var mesh

    geometry: ProceduralMesh {
        positions: mesh.pos
        normals: mesh.nor
        uv0s: mesh.uv
        indexes: mesh.idx
    }
}
