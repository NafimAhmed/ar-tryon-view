"""Generate the original preview models using only the Python standard library."""
import json
import math
import struct
import zipfile
from pathlib import Path

assets = Path(__file__).resolve().parents[1] / 'example' / 'assets'
parts = []
ink = (.035, .06, .11)
gold = (.95, .54, .15)
teal = (.04, .42, .42)


def box(center, size, color, angle=0):
    x, y, z = center
    a, b, c = [v / 2 for v in size]
    points = []
    for k in (-c, c):
        for j in (-b, b):
            for i in (-a, a):
                points.append((x+i*math.cos(angle)-j*math.sin(angle),
                               y+i*math.sin(angle)+j*math.cos(angle), z+k))
    parts.append((points, color))


def oval(x, y, z, a, b, width, depth, color):
    for i in range(24):
        theta = i * math.pi / 12
        dx, dy = -a * math.sin(theta), b * math.cos(theta)
        box((x+a*math.cos(theta), y+b*math.sin(theta), z),
            (math.hypot(dx,dy)*.30, width, depth), color, math.atan2(dy,dx))


def save(name):
    faces = [[0,2,3,1], [4,5,7,6], [0,1,5,4], [2,6,7,3], [0,4,6,2], [1,3,7,5]]
    views, accessors, primitives, materials = [], [], [], []
    buf = bytearray()
    usd = ['#usda 1.0', '(', '    defaultPrim = "Product"', '    metersPerUnit = 1',
           '    upAxis = "Y"', ')', 'def Xform "Product" {']

    def accessor(values, fmt, kind, component):
        start = len(buf)
        for v in values:
            buf.extend(struct.pack('<'+fmt, *v))
        views.append(dict(buffer=0, byteOffset=start, byteLength=len(buf)-start))
        accessors.append(dict(bufferView=len(views)-1, componentType=component,
                              count=len(values), type=kind, min=list(map(min,zip(*values))),
                              max=list(map(max,zip(*values)))))
        return len(accessors)-1

    for i, color in enumerate(dict.fromkeys(color for _,color in parts)):
        vertices, indices = [], []
        for points, shade in parts:
            if shade != color:
                continue
            offset = len(vertices)
            vertices.extend(points)
            for a,b,c,d in faces:
                indices.extend((offset+k,) for k in [a,b,c,a,c,d])
        materials.append(dict(pbrMetallicRoughness=dict(baseColorFactor=[*color,1],
                              metallicFactor=.2, roughnessFactor=.6), doubleSided=True))
        primitives.append(dict(attributes=dict(POSITION=accessor(vertices,'fff','VEC3',5126)),
                               indices=accessor(indices,'H','SCALAR',5123), material=i))
        coords = [tuple(round(k,6) for k in v) for v in vertices]
        usd.extend([f'    def Mesh "Part{i}" {{', f'        point3f[] points = {coords}',
                    f'        int[] faceVertexIndices = {[v[0] for v in indices]}',
                    f'        int[] faceVertexCounts = {[3]*(len(indices)//3)}',
                    f'        color3f[] primvars:displayColor = [{color}]',
                    '        uniform token subdivisionScheme = "none"', '    }'])
    doc = dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0)],
               meshes=[dict(primitives=primitives)], materials=materials,
               buffers=[dict(byteLength=len(buf))],bufferViews=views,accessors=accessors)
    data = json.dumps(doc,separators=(',',':')).encode()
    data += b' ' * (-len(data)%4)
    header = struct.pack('<4sIIII', b'glTF',2,28+len(data)+len(buf),len(data),0x4e4f534a)
    (assets / (name+'.glb')).write_bytes(header+data+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
    with zipfile.ZipFile(assets / (name+'.usdz'),'w') as archive:
        info = zipfile.ZipInfo('product.usda')
        padding = (-(30+len(info.filename)+4))%64
        info.extra = struct.pack('<HH',0x1986,padding)+bytes(padding)
        archive.writestr(info,'\n'.join(usd+['}', '']))
    parts.clear()


for side in [-1, 1]:
    oval(side*.034, 0, 0, .029, .020, .0035, .005, ink)
    box((side*.065, .006, 0), (.009,.005,.006), gold)
box((0,.005,0), (.013,.003,.004), gold)
save('frames')
box((0,0,0), (.022,.075,.003), teal)
box((0,0,.004), (.038,.041,.006), ink)
oval(0,0,.008,.017,.017,.002,.002,gold)
box((0,.005,.010), (.0015,.010,.001), gold)
box((.004,0,.010), (.008,.0015,.001), gold)
save('watch')
for x in [-.17,.17]:
    for z in [-.17,.17]:
        box((x,.20,z), (.034,.40,.034), ink)
box((0,.42,0), (.45,.065,.45), teal)
box((0,.36,0), (.42,.024,.42), gold)
save('stool')
