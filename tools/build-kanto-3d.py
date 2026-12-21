"""Compile visual-only terrain/structure metadata. Never changes gameplay tiles.

The original collision, warps and events remain in maps.json/events.json. Explicit
General tileset rules cover Kanto exteriors; secondary tiles are classified by
their source palette. Building footprints are flood-filled, not placed at random.
"""
import json
import io
import time
from collections import deque, Counter
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'data/source/pokefirered'
maps = json.loads((ROOT/'assets/kanto/maps.json').read_text())
events = json.loads((ROOT/'assets/kanto/events.json').read_text())
layouts = {x['id']: x for x in json.loads((SRC/'data/layouts/layouts.json').read_text())['layouts'] if 'id' in x}
sources = {x['id']: x for p in (SRC/'data/maps').glob('*/map.json') for x in [json.loads(p.read_text())]}

def write_changed(path, data):
    if path.exists() and path.read_bytes()==data: return
    temporary=path.with_suffix(path.suffix+'.tmp')
    for attempt in range(5):
        try:
            temporary.write_bytes(data)
            temporary.replace(path)
            return
        except OSError:
            if attempt==4: raise
            time.sleep(.1)

def classify(tile, primary, idx, behavior, blocked, outdoor, underground):
    pixels = list(tile.convert('RGB').getdata())
    green = sum(g > r*1.14 and g > b*1.05 for r,g,b in pixels)/256
    blue = sum(b > r*1.3 and b > g*1.02 for r,g,b in pixels)/256
    dark = sum(max(r,g,b)<65 for r,g,b in pixels)/256
    bright = sum(min(r,g,b)>175 for r,g,b in pixels)/256
    rgb = tuple(sum(p[c] for p in pixels)//256 for c in range(3))
    if behavior in [0x38,0x39,0x3a,0x3b]: return 'ledge',rgb
    if behavior==0x13: return 'waterfall',rgb
    if behavior in [0x10,0x11,0x12,0x15,0x16,0x17,0x19,0x1a,0x1b,0x28]: return 'water',rgb
    if behavior in [0x20,0x23,0x26,0x27] or 0x40<=behavior<=0x58: return 'puzzle',rgb
    if primary=='gTileset_Building' and idx in [0x5,0x6,0xd,0xe,0x15,0x16,0x17,0x1e,0x1f]: return 'floor',rgb
    if not outdoor:
        furniture={0x80:'table',0x81:'cabinet',0x82:'cabinet',0x83:'computer',0x86:'computer',0x89:'cabinet',0x8a:'cabinet',0x8b:'cabinet',0x95:'computer',0x97:'computer',0xa0:'computer'}
        if behavior in furniture and blocked: return furniture[behavior],rgb
    if primary=='gTileset_General' and idx<640:
        if idx in range(0x14,0x28) or idx in [0x0a,0x0b,0x0c,0x0e,0x0f,0x13]: return 'tree',rgb
        if idx==5: return 'shrub',rgb
        if idx in [2,3,0x168]: return 'sign',rgb
        if idx==4: return 'flowers',rgb
        if idx in [0x162,0x163,0x164,0x16a,0x16b,0x16c,0x172,0x173,0x174]: return 'path',rgb
        if idx in [0xd6,0xd7,0xdf,0xe6,0xe7,0xe8,0xe9,0xec,0xed,0xee,0xef,0xf0,0xf1,0xf2,0xf4,0xf5,0xf8,0xf9,0xfc,0xfd]: return ('fence' if blocked else 'lawn'),rgb
        if 0x28<=idx<=0x63 or 0x141<=idx<=0x163 or idx in [0x150,0x151,0x186,0x187,0x18f,0x197,0x19d,0x19e,0x19f]: return 'building',rgb
        if (0x69<=idx<=0xbb) and blocked: return 'cliff',rgb
    if outdoor:
        if behavior in [2,3]: return 'grass',rgb
        if not blocked:
            if green>.45: return ('path' if rgb[0]>145 and rgb[1]>195 else 'lawn'),rgb
            return 'path',rgb
        if green>.7: return ('tree' if bright<.04 and sum(rgb)<430 else 'shrub'),rgb
        if green>.35: return 'lawn',rgb
        return 'building',rgb
    if underground:
        return ('cliff' if blocked and dark<.7 else 'void' if dark>.7 else 'sand'),rgb
    if primary=='gTileset_Building' and idx<640:
        if idx in [0x4b,0x4e]: return ('chair' if blocked else 'floor'),rgb
        if idx in [0x47,0x57,0x4f,0x5f]: return 'plant',rgb
        if idx in [0x62,0x63]: return 'computer',rgb
        if idx in [0x31,0x32,0x35,0x36,0x37,0x39,0x3a,0x3d,0x3e,0x3f]: return ('cabinet' if blocked else 'floor'),rgb
        if idx in [0x4c,0x4d,0x54,0x55]: return ('table' if blocked else 'floor'),rgb
        if idx in [0x20,0x21,0x22,0x28,0x29,0x2a,0x2d,0x2e,0x2f]: return ('wall' if blocked else 'floor'),rgb
    if dark>.75: return 'void',rgb
    if blocked: return ('wall' if idx<0x20 else 'furniture'),rgb
    return 'floor',rgb

result={}
for key,m in maps.items():
    w,h=m['width'],m['height']; src=sources[key]; layout=layouts[src['layout']]
    outdoor=m['type'] in ['MAP_TYPE_TOWN','MAP_TYPE_CITY','MAP_TYPE_ROUTE'] or 'Forest' in m['name'] or 'SafariZone' in m['name'] or m['name'].endswith('_Exterior')
    if m['type']=='MAP_TYPE_INDOOR' and not m['name'].endswith('_Exterior'): outdoor=False
    cave=m['type']=='MAP_TYPE_UNDERGROUND'
    if 'Forest' in m['name']: cave=False
    original=Image.open(ROOT/m['image'].replace('res://',''))
    kinds=[]; colors=[]; cache={}
    for i,cell in enumerate(m['cells']):
        idx=cell&1023; b=int(events[key]['behavior'][i]); blocked=bool(cell&0xc00)
        ck=(idx,b,blocked)
        if ck not in cache:
            x,y=i%w*16,i//w*16
            cache[ck]=classify(original.crop((x,y,x+16,y+16)),layout['primary_tileset'],idx,b,blocked,outdoor,cave)
        kind,color=cache[ck]; kinds.append(kind); colors.append(color)
        # Verified Cerulean outdoor stair treads; secondary tile IDs are NOT global.
        if m['name']=='CeruleanCity' and idx in [0x2d6,0x2ed]: kinds[-1]='stairs'
        if layout['secondary_tileset']=='gTileset_GenericBuilding1':
            if idx==0x28c: kinds[-1]='bed'
            elif idx==0x294: kinds[-1]='bed_foot'
            elif idx==0x297: kinds[-1]='chair'
    # Explicit source footprint of Pallet's houses and Oak's laboratory.
    buildings=[]
    if key=='MAP_PALLET_TOWN':
        for x,y,bw,bh,style in [(5,3,5,5,'house'),(14,3,5,5,'house'),(13,9,7,5,'lab')]:
            buildings.append([x,y,bw,bh,style,'cf6659' if style=='house' else '637a9b'])
            for yy in range(y,y+bh):
                for xx in range(x,x+bw): kinds[yy*w+xx]='foundation'
        for i,c in enumerate(m['cells']):
            if c&1023 in [0x284,0x287,0x288]: kinds[i]='fence' if c&0xC00 else 'lawn'
            elif c&1023==0x2ad: kinds[i]='sign'
    if key=='MAP_VIRIDIAN_CITY':
        # Both green-roof buildings use this secondary tileset, not vegetation.
        for x,y,bw,bh in [(24,8,5,4),(24,15,5,4)]:
            buildings.append([x,y,bw,bh,'house','71934b'])
            for yy in range(y,y+bh):
                for xx in range(x,x+bw): kinds[yy*w+xx]='foundation'
    extra={'MAP_ROUTE2':[(2,14,8,5,'gate','a37a62'),(2,46,8,5,'gate','a37a62')], 'MAP_CELADON_CITY':[(40,25,4,5,'house','929969'),(36,25,4,5,'house','929969'),(48,25,4,5,'house','929969'),(27,6,7,6,'tower','929969')], 'MAP_PEWTER_CITY':[(23,2,5,3,'lab','ab7995')], 'MAP_VERMILION_CITY':[(11,14,5,4,'house','6aa58a')]}.get(key,[])
    for x,y,bw,bh,style,roof in extra:
        buildings.append([x,y,bw,bh,style,roof])
        for yy in range(y,y+bh):
            for xx in range(x,x+bw): kinds[yy*w+xx]='foundation'
    # All source doors remain visibly reachable even if a palette heuristic differs.
    for door in m['warps']:
        i=door['y']*w+door['x']
        if 0<=i<len(kinds) and not outdoor and kinds[i] not in ['water']: kinds[i]='floor' if not cave else 'sand'
    # Anchor real buildings to their actual indoor entrance. Palette-only flood
    # fills can join neighboring roofs or mistake a mountain for an entire house.
    claimed=set()
    def blocked_at(x,y):
        return 0<=x<w and 0<=y<h and bool(m['cells'][y*w+x]&0xc00)
    def structural(x,y):
        if not blocked_at(x,y): return False
        idx=m['cells'][y*w+x]&1023
        if layout['primary_tileset']=='gTileset_General' and idx<640:
            return kinds[y*w+x] in ['building','foundation']
        return kinds[y*w+x] in ['building','foundation']
    if outdoor and key!='MAP_PALLET_TOWN':
        entrances={}
        for door in m['warps']:
            if maps.get(door['dest_map'],{}).get('type')=='MAP_TYPE_INDOOR':
                prior=entrances.get(door['dest_map'])
                if prior is None or door['y']>prior['y']: entrances[door['dest_map']]=door
        for door in entrances.values():
            destination=maps.get(door['dest_map'],{})
            if destination.get('type')!='MAP_TYPE_INDOOR': continue
            dx,dy=int(door['x']),int(door['y'])
            if not structural(dx,dy-1): continue
            left=right=dx
            while left>0 and dx-left<9 and structural(left-1,dy-1): left-=1
            while right<w-1 and right-dx<9 and structural(right+1,dy-1): right+=1
            for other in entrances.values():
                ox,oy=int(other['x']),int(other['y'])
                if other is door or abs(oy-dy)>3 or abs(ox-dx)<2: continue
                if ox<dx: left=max(left,(ox+dx)//2+1)
                else: right=min(right,(ox+dx)//2)
            if right-left<2: continue
            top=dy-1
            while top>0 and dy-top<11:
                row=[structural(xx,top-1) for xx in range(left,right+1)]
                if sum(row)<len(row)*.7: break
                top-=1
            # Do not cover source paths or courtyards with a solid building.
            while top<dy-2 and any(not blocked_at(xx,yy) for yy in range(top,dy) for xx in range(left,right+1)):
                top+=1
            rect=(left,top,right-left+1,dy-top+1)
            if rect[3]<2 or rect in claimed: continue
            if any(max(left,b[0])<min(right+1,b[0]+b[2]) and max(top,b[1])<min(dy+1,b[1]+b[3]) for b in buildings): continue
            claimed.add(rect)
            dest=door['dest_map']
            style='center' if 'POKEMON_CENTER' in dest else 'mart' if 'MART' in dest else 'gym' if 'GYM' in dest else 'tower' if rect[3]>7 or 'SILPH' in dest or 'TOWER' in dest else 'house'
            roof={'center':'cf5861','mart':'548cbb','gym':'b8a170','tower':'83889a'}.get(style,'719a78' if 'VIRIDIAN' in key else 'b8826d' if 'PEWTER' in key else '8e80a2' if 'LAVENDER' in key else 'c67a65')
            buildings.append([*rect,style,roof])
            for yy in range(top,dy+1):
                for xx in range(left,right+1): kinds[yy*w+xx]='foundation'
    if 'PEWTER_CITY_MUSEUM' in key:
        for i,c in enumerate(m['cells']):
            if i//w<2 and c&0xc00: kinds[i]='wall'
    if not outdoor and not cave:
        # Rear architectural tiles are walls, not giant service counters.
        for i in range(w):
            if kinds[i]=='furniture' and m['cells'][i]&0xc00: kinds[i]='wall'
    # Unclaimed blocked structures get low relief, never an opaque roof over paths.
    for i,kind in enumerate(kinds):
        if kind!='building': continue
        if not m['cells'][i]&0xc00:
            # General's broad building ID ranges include walkable path corners
            # and roof overhangs. Once real footprints are claimed, recover the
            # flat ground from its palette instead of leaving a freestanding cube.
            x,y=i%w*16,i//w*16
            kinds[i]=classify(original.crop((x,y,x+16,y+16)),'',m['cells'][i]&1023,
                              int(events[key]['behavior'][i]),False,outdoor,cave)[0]
        else:
            kinds[i]='cliff' if ('Ember' in m['name'] or 'Kindle' in m['name'] or 'Route23' in m['name']) else 'masonry'
    # Never draw a solid fence over a source-walkable cell.
    for i,kind in enumerate(kinds):
        if kind=='fence' and not m['cells'][i]&0xC00: kinds[i]='lawn'
    # Rounded path edges and fine soil variation avoid a solid checkerboard floor.
    ground=Image.new('RGB',(w*16,h*16),'#719753' if outdoor else '#858b87' if cave else '#bdbba9')
    pen=ImageDraw.Draw(ground)
    palette={'path':'#ac9466','sand':'#91958b' if cave else '#b8a581','grass':'#508034','water':'#4b6793','floor':'#bdbba9','void':'#3e4c4d'}
    for i,k in enumerate(kinds):
        if k in palette:
            x,y=i%w*16,i//w*16;pen.rectangle((x,y,x+15,y+15),fill=palette[k])
    ground=ground.filter(ImageFilter.GaussianBlur(2))
    # Fixed noise is reproducible and evaluated in Pillow, not millions of Python loops.
    rng=Random(42)
    noise=Image.new('L',(64,64)); noise.putdata([128+rng.randrange(-2,3) for i in range(4096)])
    grain=Image.new('L',ground.size)
    for y in range(0,ground.height,64):
        for x in range(0,ground.width,64): grain.paste(noise,(x,y))
    ground=ImageChops.add(ground,grain.convert('RGB'),offset=-128)
    ground=ground.resize((w*32,h*32),Image.Resampling.LANCZOS)
    if outdoor:
        # Broad, irregular turf mottling instead of a uniformly painted plane.
        macro=Image.new('L',(w*2,h*2))
        macro.putdata([128+rng.randrange(-12,13) for _ in range(w*h*4)])
        macro=macro.resize(ground.size,Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(7))
        ground=ImageChops.add(ground,macro.convert('RGB'),offset=-128)
    # Keep the actual room's rugs, parquet and stair artwork. A generic tiled
    # overlay erased interior identity and hid the staircase entrances.
    if not outdoor and not cave:
        for i,kind in enumerate(kinds):
            if kind!='floor': continue
            x,y=i%w*32,i//w*32; idx=m['cells'][i]&1023
            pen=ImageDraw.Draw(ground)
            home=any(word in key for word in ['HOUSE','COTTAGE','DAY_CARE'])
            if home:
                shade=['#a9895f','#ad8d63','#a48559'][(i%w+i//w)%3]
                pen.rectangle((x,y,x+31,y+31),fill=shade)
                for row in range(0,32,8):
                    pen.line((x,y+row,x+31,y+row),fill='#91774f')
                    joint=x+(8 if row%16 else 23)
                    pen.line((joint,y+row,joint,y+row+7),fill='#91774f')
            else:
                shade='#bdc7c5' if (i%w+i//w)%2 else '#c5ceca'
                pen.rectangle((x,y,x+31,y+31),fill=shade)
                pen.line((x,y,x+31,y),fill='#aab9b5'); pen.line((x,y,x,y+31),fill='#aab9b5')
            if layout['primary_tileset']=='gTileset_Building' and idx in [0x43,0x44,0x45,0x46,0x4b,0x4e,0x53,0x56,0x5b,0x5c,0x5d,0x5e]:
                pen.rectangle((x,y,x+31,y+31),fill='#80a7a3')
                for dx,dy in [(8,8),(24,24)]:pen.ellipse((x+dx,y+dy,x+dx+2,y+dy+2),fill='#b9d0b7')
                # Chairs use edge-looking metatiles in the MIDDLE of a rug.
                # Only actual outer corners carry a quiet stitched perimeter.
                if idx in [0x43,0x44,0x46]:pen.line((x,y+2,x+31,y+2),fill='#a6bdb1',width=1)
                if idx in [0x5b,0x5c,0x5e]:pen.line((x,y+29,x+31,y+29),fill='#a6bdb1',width=1)
                if idx in [0x43,0x53,0x5b]:pen.line((x+2,y,x+2,y+31),fill='#a6bdb1',width=1)
                if idx in [0x46,0x56,0x5e]:pen.line((x+29,y,x+29,y+31),fill='#a6bdb1',width=1)
    folder=ROOT/'assets/kanto/modern';folder.mkdir(exist_ok=True)
    buffer=io.BytesIO(); ground.save(buffer,format='PNG')
    write_changed(folder/(m['name']+'.png'),buffer.getvalue())
    exhibits=[]
    if key=='MAP_PEWTER_CITY_MUSEUM_1F': exhibits=[[3,3,4,2,'aerodactyl'],[3,6,4,2,'kabutops']]
    elif key=='MAP_PEWTER_CITY_MUSEUM_2F': exhibits=[[2,4,4,3,'meteorites'],[14,4,3,2,'shuttle']]
    stairs=[]
    if layout['primary_tileset']=='gTileset_Building' and not outdoor and not cave:
        stairs=[i for i,c in enumerate(m['cells']) if c&1023 in [0x5,0x6,0xd,0xe,0x15,0x16,0x17,0x1e,0x1f]]
    if key=='MAP_PEWTER_CITY_MUSEUM_1F': stairs += [y*w+x for y in range(6,10) for x in range(9,12)]
    elif key=='MAP_PEWTER_CITY_MUSEUM_2F': stairs += [y*w+x for y in range(6,10) for x in range(8,11)]
    stairs=sorted(set(stairs+[i for i,b in enumerate(events[key]['behavior']) if int(b) in [0x2a,0x6a,0x6b,0x6c,0x6d,0x6e,0x6f]]))
    # A stair is one architectural object anchored to its actual warp, rather
    # than an independent ascending flight for every decorative metatile.
    flights=[]
    for door in m['warps']:
        x,y=door['x'],door['y']; b=int(events[key]['behavior'][y*w+x])
        if b not in [0x2a,0x6a,0x6b,0x6c,0x6d,0x6e,0x6f]: continue
        if layout['primary_tileset']=='gTileset_Building' and m['cells'][y*w+x]&1023 in [7,0x1d]:
            # 1F rises away to the right; 2F descends away to the left.
            dx=1 if m['cells'][y*w+x]&1023==0x1d else -1
            cells=[yy*w+xx for yy in range(max(0,y-1),min(h,y+2)) for xx in range(min(x,x+dx*2),max(x,x+dx*2)+1)]
            flights.append([x+.5,y+.5,dx,2.5,1.15])
            stairs+=cells
        elif 'POKEMON_CENTER' in key:
            # Centers use a single compact side staircase, facing inward.
            dx=-1 if x<w/2 else 1
            flights.append([x+.5,y+.5,dx,1.5,.95])
            stairs += [yy*w+xx for yy in range(max(0,y-1),min(h,y+2)) for xx in range(max(0,x-1),min(w,x+2)) if (xx-x)*dx>=0]
        else: flights.append([x+.5,y+.5,-1 if b in [0x6a,0x6b,0x6f] else 1,1.0,.9])
    if 'PEWTER_CITY_MUSEUM' in key:
        door,=[d for d in m['warps'] if 'PEWTER_CITY_MUSEUM' in d['dest_map']]
        flights=[[door['x']+.5,door['y']+.5,1 if key.endswith('1F') else -1,3.9,1.8]]
    stairs=sorted(set(stairs))
    ladders=[i for i,b in enumerate(events[key]['behavior']) if int(b)==0x61]
    trees=[]; covered=set()
    for i,kind in enumerate(kinds):
        if kind!='tree' or i in covered or not (m['cells'][i]&0xc00): continue
        x,y=i%w,i//w
        block=[yy*w+xx for yy in range(y,min(y+2,h)) for xx in range(x,min(x+2,w)) if kinds[yy*w+xx]=='tree' and (m['cells'][yy*w+xx]&0xc00)]
        if not block: continue
        covered.update(block)
        trees.append([sum(j%w+.5 for j in block)/len(block),sum(j//w+.5 for j in block)/len(block),len(block)<3])
    result[key]={'outdoor':outdoor,'cave':cave,'texels_per_tile':32,'stairs':stairs,'flights':flights,'ladders':ladders,'exhibits':exhibits,'tiles':kinds,'trees':trees,'buildings':buildings,'ground':'res://assets/kanto/modern/'+m['name']+'.png'}

path=ROOT/'assets/kanto/world-3d.json'
write_changed(path,json.dumps(result,separators=(',',':')).encode('utf8'))
print(f'{len(result)} maps; {sum(len(v["buildings"]) for v in result.values())} building footprints; {path.stat().st_size//1024} KiB')
