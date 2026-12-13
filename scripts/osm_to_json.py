#!/usr/bin/env python3
"""Convert a clipped OpenStreetMap XML extract into a compact browser JSON file."""
import json
import os
import sys
import xml.etree.ElementTree as ET

source, target = sys.argv[1], sys.argv[2]
nodes = {}
elements = []
for event, elem in ET.iterparse(source, events=("end",)):
    if elem.tag == "node":
        nodes[elem.attrib["id"]] = (float(elem.attrib["lat"]), float(elem.attrib["lon"]))
        elem.clear()
    elif elem.tag == "way":
        tags = {t.attrib["k"]: t.attrib["v"] for t in elem.findall("tag")}
        if "building" in tags or "highway" in tags:
            geometry = []
            for nd in elem.findall("nd"):
                point = nodes.get(nd.attrib["ref"])
                if point:
                    geometry.append({"lat": point[0], "lon": point[1]})
            if len(geometry) >= 2:
                elements.append({
                    "type": "way",
                    "id": int(elem.attrib["id"]),
                    "tags": tags,
                    "geometry": geometry
                })
        elem.clear()

os.makedirs(os.path.dirname(target), exist_ok=True)
with open(target, "w", encoding="utf-8") as out:
    json.dump({"source": "© OpenStreetMap contributors", "elements": elements},
              out, ensure_ascii=False, separators=(",", ":"))
print(f"Wrote {len(elements)} map ways to {target}")
