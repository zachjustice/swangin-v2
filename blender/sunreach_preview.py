import bpy

from canopy_mesh import paint
from sunreach_weather import ROOT


def surface(name, hue):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*paint(hue),1.)
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = .81
    bsdf.inputs['Base Color'].default_value = mat.diffuse_color
    return mat


def texture(mat, file, uv, layer, hues):
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    leaves = layer=='Crown'
    def node(kind, x, y):
        n = tree.nodes.new('ShaderNode'+kind)
        n.location = (x,y)
        return n
    channel = node('UVMap',-1330,220)
    channel.uv_map = uv
    tile = node('TexImage',-1100,220)
    tile.image = bpy.data.images.load(str(ROOT/file))
    tile.image.colorspace_settings.name = 'Non-Color'
    tile.image.alpha_mode = 'CHANNEL_PACKED'
    tile.image.filepath = '//../../game/assets/sunreach/'+file
    tree.links.new(channel.outputs[0],tile.inputs[0])
    dyes = node('VertexColor',-1020,-160)
    dyes.layer_name = layer
    def component(n, index, y):
        rgb = node('SeparateColor',-738,y)
        tree.links.new(n.outputs['Color'],rgb.inputs[0])
        return rgb.outputs[index]
    tone = component(tile,0,230)
    shade = component(dyes,int(leaves),-160)
    blend = node('Math',-537,138)
    blend.operation = 'MULTIPLY_ADD'
    tree.links.new(shade,blend.inputs[0])
    blend.inputs[1].default_value = .79 if leaves else .46
    tree.links.new(tone,blend.inputs[2])
    scale = node('Math',-536,345)
    scale.operation = 'MULTIPLY'
    scale.inputs[1].default_value = .72 if leaves else .93
    tree.links.new(blend.outputs[0],scale.inputs[0])
    ramp = node('ValToRGB',-320,250)
    tree.links.new(scale.outputs[0],ramp.inputs[0])
    palette = ramp.color_ramp
    palette.elements.remove(palette.elements[1])
    for i,(at,hue) in enumerate(hues):
        stop = palette.elements.new(at) if i else palette.elements[0]
        stop.position = at
        stop.color = (*paint(hue),1.)
    tree.links.new(ramp.outputs[0],bsdf.inputs['Base Color'])
    if leaves:
        cut = node('Math',-303,-161)
        cut.operation = 'GREATER_THAN'
        cut.inputs[1].default_value = .46
        tree.links.new(tile.outputs['Alpha'],cut.inputs[0])
        tree.links.new(cut.outputs[0],bsdf.inputs['Alpha'])


def studio():
    bark = surface('Chestnut  ·  Growth','9e5637')
    shoots = surface('Cinnamon  ·  Branchlets','80452f')
    crown = surface('Sunlit leaves  ·  Sprays','627525')
    texture(bark,'plates.png','Growth','Shelter',[(.29,'35203a'),(.67,'7b3b2d'),(.99,'ba6737')])
    texture(crown,'sprays.png','Sprays','Crown',[(.38,'143338'),(.71,'315331'),(.95,'80932d'),(1.,'e4b931')])
    for name,mat in [('Heartwood',bark),('Twigs',shoots),('Branchlets',shoots),('Foliage',crown)]:
        bpy.data.objects[name].data.materials.clear()
        bpy.data.objects[name].data.materials.append(mat)
    bpy.context.scene.view_settings.look = 'AgX - Medium High Contrast'
