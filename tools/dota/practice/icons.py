"""Decode only the custom BLP textures embedded in the local, verified map.

The result stays beside the local executable. No client archive, stock art,
or external source is searched. Source images are never edited.
"""
import io

from PIL import Image

from build import OUT, read_source, scenario
from catalog import strings
from roster import require, roster


def icon_bytes(archive, fields, tags):
    for tag in tags:
        path = fields.get(tag, "").split(",")[0]
        if not path or not archive.get_hash_table_entry(path):
            continue
        with Image.open(io.BytesIO(archive.read_file(path)), formats=["BLP"]) as image:
            require(image.mode == "RGBA" and image.size == (64, 64), f"Unexpected texture: {path}")
            return image.tobytes()
    return None


def build_icons():
    source, _, _, _, _ = read_source()
    archive = scenario(source.read_bytes())
    units = strings(archive.read_file("war3map.w3u"), False)
    skills = strings(archive.read_file("war3map.w3a"), True)
    data = bytearray(b"D1I1")
    count = [0, 0]
    for code, _, kit, _, _ in roster():
        for key in [code, *kit]:
            pixels = (icon_bytes(archive, units[code], ["uico"]) if key == code
                      else icon_bytes(archive, skills[key], ["aart", "arar"]))
            if pixels is not None:
                count[int(key != code)] += 1
                data.extend(key.encode("ascii"))
                data.extend(pixels)
    require(count == [7, 210] and len(data) == 4 + sum(count) * (4 + 64 * 64 * 4), "Incomplete icon pack")
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / "icons.bin"
    path.write_bytes(data)
    print(f"Local textures: {count[0]} heroes, {count[1]} skills. {path}")


if __name__ == "__main__":
    build_icons()
