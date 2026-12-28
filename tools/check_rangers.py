import argparse
import json
from pathlib import Path
from struct import error as StructError, unpack_from
import sys

try:
    import numpy as np
except ImportError:
    sys.exit("Use a Python environment with NumPy to check ranger exports.")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify(path):
    raw = path.read_bytes()
    magic, version, length, size, kind = unpack_from("<4sIII4s", raw)
    require((magic, version, length, kind) == (b"glTF", 2, len(raw), b"JSON"), "invalid GLB")
    doc = json.loads(raw[20:20+size])

    def read(part, count, component, width):
        view = doc["bufferViews"][part["bufferView"]]
        dtype = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[component])
        row = view.get("byteStride", width*dtype.itemsize)
        offset = part.get("byteOffset", 0)
        require(count > 0 and offset+(count-1)*row+width*dtype.itemsize <= view["byteLength"], "invalid buffer span")
        return np.ndarray((count, width), dtype=dtype, buffer=raw,
                          offset=28+size+view.get("byteOffset", 0)+offset, strides=(row, dtype.itemsize))

    def array(index):
        a = doc["accessors"][index]
        width = {"VEC3": 3, "VEC2": 2, "VEC4": 4, "SCALAR": 1, "MAT4": 16}[a["type"]]
        n = a["count"]
        values = read(a, n, a["componentType"], width) if "bufferView" in a else np.zeros((n, width))
        if "sparse" in a:
            sp = a["sparse"]
            indices = sp["indices"]
            ids = read(indices, sp["count"], indices["componentType"], 1).flatten()
            require((ids < n).all() and (ids[1:] > ids[:-1]).all(), "invalid sparse indices")
            values = values.copy()
            values[ids] = read(sp["values"], sp["count"], a["componentType"], width)
        require(np.isfinite(values).all(), f"nonfinite accessor {index}")
        return values

    skin, = doc["skins"]
    bones = [doc["nodes"][i]["name"] for i in skin["joints"]]
    require(len(set(bones)) == len(bones), "duplicate joints")
    for side in "LR":
        for joint in ("Thumb", "Grip", "Fingers", "Elbow", "Hand", "Boot", "Knee"):
            require(joint+side in bones, "missing "+joint+side)
    bind = array(skin["inverseBindMatrices"])
    require(bind.shape == (len(bones), 16) and np.all(np.abs(np.linalg.det(bind.reshape(-1, 4, 4))) > 1e-6),
            "invalid inverse binds")
    meshes = {m["name"]: m for m in doc["meshes"]}
    require(len(doc["meshes"]) == 3 and set(meshes) == {"Explorer", "Animal", "Expression"}, "unexpected surfaces")
    for label, mesh in meshes.items():
        surface, = mesh["primitives"]
        attrs = {k: array(i) for k, i in surface["attributes"].items()}
        count = len(attrs["POSITION"])
        require(all(len(a) == count for a in attrs.values()), label+" attribute counts")
        weights = attrs["WEIGHTS_0"]
        require((weights >= 0).all() and (abs(weights.sum(axis=1)-1) < 1e-5).all(), label+" weights")
        require(attrs["JOINTS_0"].shape == weights.shape == (count, 4), label+" skin layout")
        require(attrs["JOINTS_0"].max() < len(bones), label+" joint index")
        indices = array(surface["indices"])
        require(indices.max() < count and len(indices)%3 == 0, label+" triangle indices")
        if label == "Expression":
            names = mesh["extras"]["targetNames"]
            require(set(names) == set("Blink Joy Effort Alarm Dazed Left Right Up Down".split())
                    and len(names) == len(surface["targets"]), "expression set")
            for name, target in zip(names, surface["targets"]):
                delta = array(target["POSITION"])
                require(all(len(array(index)) == count for index in target.values()), name+" vertex count")
                require(delta.shape == (count, 3) and delta.any(), "invalid expression "+name)
    return bones, bind.tobytes()


def main():
    parser = argparse.ArgumentParser(description="Check exported ranger skins, binds and expressions with NumPy")
    parser.add_argument("--models", type=Path, default=Path("game/assets/models"))
    parser.add_argument("--before", type=Path, help="Model directory with protected joint order and binds")
    args = parser.parse_args()
    for suffix in ("", "_hunter", "_iris", "_panda", "_scout"):
        path = args.models/f"explorer{suffix}.glb"
        try:
            rig = verify(path)
            if args.before:
                require(rig == verify(args.before/path.name), "joint order or inverse binds changed")
        except (ValueError, KeyError, IndexError, OSError, StructError, TypeError) as error:
            sys.exit(f"{path}: {error}")
    print("Five ranger exports passed" + (" with matching binds" if args.before else ""))


if __name__ == "__main__":
    main()
