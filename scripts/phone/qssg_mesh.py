"""Pure-Python reader/writer for Qt Quick 3D binary `.mesh` files (QSSGMesh format v4).

Matches Qt 6.12 `QSSGMesh::MeshInternal` layout so Qt Quick 3D `Model { source: ... }`
loads geometry directly in C++ with zero JSON parsing or QML vector allocation.
"""
from __future__ import annotations

import struct
from pathlib import Path

MULTI_FILE_ID = 555777497
MULTI_FILE_VERSION = 1
MESH_FILE_ID = 3365961549
MESH_FILE_VERSION = 4

DRAW_TRIANGLES = 7
WINDING_CCW = 2

TYPE_UINT16 = 3
TYPE_UINT32 = 5
TYPE_FLOAT32 = 10


def _aligned_pad(data: bytes) -> bytes:
    """Match QSSGMesh::MeshInternal::MeshOffsetTracker::alignedAdvance (always adds 1..4 bytes)."""
    return data + b"\x00" * (4 - (len(data) % 4))


def write_mesh(
    path: str | Path,
    positions: list[float],
    normals: list[float],
    indices: list[int],
    uv0s: list[float] | None = None,
    name: str = "part",
) -> None:
    """Write a single-subset triangle mesh to a Qt Quick 3D `.mesh` file."""
    n_verts = len(positions) // 3
    if n_verts == 0 or len(normals) != 3 * n_verts:
        raise ValueError(f"invalid vertex buffers: {len(positions)} pos, {len(normals)} norm")
    has_uv = uv0s is not None and len(uv0s) == 2 * n_verts

    if has_uv:
        stride = 32  # 3f pos + 3f norm + 2f uv0
        vbuf = bytearray(n_verts * stride)
        for i in range(n_verts):
            p = i * 3
            u = i * 2
            struct.pack_into(
                "<8f",
                vbuf,
                i * stride,
                positions[p],
                positions[p + 1],
                positions[p + 2],
                normals[p],
                normals[p + 1],
                normals[p + 2],
                uv0s[u],
                uv0s[u + 1],
            )
        entries = [
            (b"attr_pos\x00", TYPE_FLOAT32, 3, 0),
            (b"attr_norm\x00", TYPE_FLOAT32, 3, 12),
            (b"attr_uv0\x00", TYPE_FLOAT32, 2, 24),
        ]
    else:
        stride = 24  # 3f pos + 3f norm
        vbuf = bytearray(n_verts * stride)
        for i in range(n_verts):
            p = i * 3
            struct.pack_into(
                "<6f",
                vbuf,
                i * stride,
                positions[p],
                positions[p + 1],
                positions[p + 2],
                normals[p],
                normals[p + 1],
                normals[p + 2],
            )
        entries = [
            (b"attr_pos\x00", TYPE_FLOAT32, 3, 0),
            (b"attr_norm\x00", TYPE_FLOAT32, 3, 12),
        ]

    if n_verts <= 65535 and max(indices, default=0) <= 65535:
        idx_type = TYPE_UINT16
        ibuf = struct.pack(f"<{len(indices)}H", *indices)
    else:
        idx_type = TYPE_UINT32
        ibuf = struct.pack(f"<{len(indices)}I", *indices)

    xs = positions[0::3]
    ys = positions[1::3]
    zs = positions[2::3]
    bmin = (min(xs), min(ys), min(zs))
    bmax = (max(xs), max(ys), max(zs))

    subset_name_u16 = (name + "\x00").encode("utf-16-le")
    subset_name_len = len(name) + 1  # UTF-16 code units including NUL

    # VertexBufferEntry array: 4 uint32s each (nameOffset, componentType, componentCount, firstItemOffset)
    # Match exact QSSGMesh layout (v4: unused offsets are 0, alignedAdvance pads every section by 1..4 bytes).
    entries_hdr = _aligned_pad(
        b"".join(
            struct.pack("<4I", 0, ctype, ccount, offset)
            for _nm, ctype, ccount, offset in entries
        )
    )
    # Each entry name: uint32 length (incl NUL) + NUL-terminated ASCII, padded with alignedAdvance.
    entries_names = b"".join(
        _aligned_pad(struct.pack("<I", len(nm)) + nm)
        for nm, *_ in entries
    )
    vbuf_bytes = _aligned_pad(bytes(vbuf))
    ibuf_bytes = _aligned_pad(bytes(ibuf))

    # Subset struct: count(I), offset(I), min(3f), max(3f), nameOffset(I), nameLength(I)
    subset_hdr = _aligned_pad(
        struct.pack(
            "<II6fII",
            len(indices),
            0,
            bmin[0],
            bmin[1],
            bmin[2],
            bmax[0],
            bmax[1],
            bmax[2],
            0,
            subset_name_len,
        )
    )
    subset_name_bytes = _aligned_pad(subset_name_u16)
    joints_bytes = b"\x00\x00\x00\x00"  # empty joints section alignment (matches axisGrid.mesh)

    # Fixed 56-byte Mesh struct (14 uint32s) matching QSSGMesh::MeshInternal::writeMeshData.
    mesh_struct = struct.pack(
        "<14I",
        0,                  # vbuf.dataOffset (unused in v4)
        len(entries),       # vbuf.entriesCount
        stride,             # vbuf.stride
        0,                  # vbuf.entriesOffset (unused in v4)
        len(vbuf),          # vbuf.dataSize (unpadded)
        idx_type,           # ibuf.componentType
        0,                  # ibuf.dataOffset (unused in v4)
        len(ibuf),          # ibuf.dataSize (unpadded)
        0,                  # subsets.offset (unused in v4)
        1,                  # subsets.count
        0,                  # joints.offset (unused in v4)
        0,                  # joints.count
        DRAW_TRIANGLES,     # drawMode
        WINDING_CCW,        # winding
    )

    payload = mesh_struct + entries_hdr + entries_names + vbuf_bytes + ibuf_bytes + subset_hdr + subset_name_bytes + joints_bytes

    mesh_hdr = struct.pack("<IHHI", MESH_FILE_ID, MESH_FILE_VERSION, 0, len(payload))
    footer = struct.pack(
        "<QIIIIII",
        0,                  # mesh entry offset
        1,                  # mesh entry id
        0,                  # align / high?
        MULTI_FILE_ID,
        MULTI_FILE_VERSION,
        0,                  # uint32 pad
        1,                  # entries count
    )

    out = Path(path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(mesh_hdr + payload + footer)


def read_mesh(path: str | Path) -> dict:
    """Minimal reader for tests: returns vertices (x,y,z list), normals, uvs, indices, and bounds."""
    data = Path(path).read_bytes()
    file_id, file_ver, _flags, _size = struct.unpack_from("<IHHI", data, 0)
    if file_id != MESH_FILE_ID:
        raise ValueError(f"not a QSSG mesh file: {path}")
    if file_ver < 3 or file_ver > 7:
        raise ValueError(f"unsupported QSSG mesh version {file_ver}: {path}")

    off = 12
    (
        _vb_off,
        ve_count,
        stride,
        _ve_off,
        vb_size,
        idx_type,
        _ib_off,
        ib_size,
        _ss_off,
        ss_count,
        _j_off,
        _j_count,
        _draw_mode,
        _winding,
    ) = struct.unpack_from("<14I", data, off)
    off += 56

    entries = []
    for _ in range(ve_count):
        _nm_off, ctype, ccount, first_off = struct.unpack_from("<4I", data, off)
        entries.append((ctype, ccount, first_off))
        off += 16
    off += 4 - ((ve_count * 16) % 4)

    names = []
    for _ in range(ve_count):
        nlen, = struct.unpack_from("<I", data, off)
        raw_name = data[off + 4 : off + 4 + nlen]
        names.append(raw_name.rstrip(b"\x00").decode("ascii"))
        rec_len = 4 + nlen
        off += rec_len + (4 - (rec_len % 4))

    vbuf = data[off : off + vb_size]
    off += vb_size + (4 - (vb_size % 4))

    ibuf = data[off : off + ib_size]
    off += ib_size + (4 - (ib_size % 4))

    n_verts = vb_size // stride
    attr_map = {nm: (ctype, ccount, first_off) for nm, (ctype, ccount, first_off) in zip(names, entries)}

    pos: list[float] = []
    norm: list[float] = []
    uv: list[float] = []
    p_off = attr_map["attr_pos"][2]
    n_off = attr_map["attr_norm"][2] if "attr_norm" in attr_map else None
    u_off = attr_map["attr_uv0"][2] if "attr_uv0" in attr_map else None
    for i in range(n_verts):
        base = i * stride
        pos.extend(struct.unpack_from("<3f", vbuf, base + p_off))
        if n_off is not None:
            norm.extend(struct.unpack_from("<3f", vbuf, base + n_off))
        if u_off is not None:
            uv.extend(struct.unpack_from("<2f", vbuf, base + u_off))

    if idx_type == TYPE_UINT16:
        idx = list(struct.unpack(f"<{ib_size // 2}H", ibuf))
    elif idx_type == TYPE_UINT32:
        idx = list(struct.unpack(f"<{ib_size // 4}I", ibuf))
    else:
        raise ValueError(f"unsupported index type {idx_type}")

    return {"p": pos, "n": norm, "t": uv, "i": idx, "subsets": ss_count}
