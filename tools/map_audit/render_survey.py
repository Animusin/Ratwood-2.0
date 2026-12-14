#!/usr/bin/env python3
"""Render a post-initialization BYOND JSONL survey with the game's DMI sprites.

Run from repository root. This samples the first frame; it does not emulate
Dream Seeker render targets, shaders, particle systems or animated offsets.
The optional shaded pass uses the actual measured turf luminance.
"""
from __future__ import annotations

import argparse
from collections import Counter
import csv
from functools import lru_cache
import json
from pathlib import Path
import re
from PIL import Image, ImageChops, ImageColor, ImageEnhance

DIRS = (2,1,4,8,6,10,5,9)
MISSING = Counter()


@lru_cache(maxsize=240)
def dmi(asset):
    path = Path(asset)
    if not asset or path.suffix.lower() not in ('.dmi','.png') or path.is_absolute() or '..' in path.parts or not path.is_file():
        return None
    with Image.open(path) as src:
        desc = src.info.get('Description','')
        sheet = src.convert('RGBA')
    def prop(text, name, default):
        found = re.search(r'\b' + name + r'\s*=\s*(\d+)',text)
        return int(found[1]) if found else default
    w, h = prop(desc,'width',sheet.width if not desc else 32), prop(desc,'height',sheet.height if not desc else 32)
    index, states = 0, {}
    for match in re.finditer(r'^state\s*=\s*"(.*)"\s*$',desc, re.M):
        end = desc.find('state = ',match.end())
        block = desc[match.end():end if end!=-1 else None]
        dirs, frames = prop(block,'dirs',1), prop(block,'frames',1)
        if not prop(block,'movement',0):
            states[match[1].replace('\\"','"')] = (index, dirs)
        index += dirs*frames
    if not states:
        states[''] = (0,1)
    return sheet,w,h,states


@lru_cache(maxsize=28000)
def frame(asset, state, direction, tint, alpha, transform):
    data = dmi(asset)
    if not data:
        if asset:
            MISSING[asset, state, 'unresolved asset'] += 1
        return None
    sheet,w,h,states = data
    if state not in states:
        if '' not in states:
            MISSING[asset, state, 'no state or default'] += 1
            return None
        state = ''
    base, dirs = states[state]
    n = base + (DIRS.index(direction) if direction in DIRS[:dirs] else 0)
    x,y = n % (sheet.width//w)*w,n // (sheet.width//w)*h
    tile = sheet.crop((x,y,x+w,y+h))
    if tint and isinstance(tint,str) and tint.lower() != '#ffffff':
        try:
            tile = ImageChops.multiply(tile,Image.new('RGBA',tile.size,ImageColor.getcolor(tint,'RGBA')))
        except ValueError:
            pass
    if alpha != 255:
        tile.putalpha(tile.getchannel('A').point(lambda a: a*alpha/255))
    if transform:
        a,b,c,d,e,f = transform
        det = a*e-b*d
        if abs(det)>0.001:
            # BYOND transforms use an upward Y axis and icon-centred origin.
            xx,xy,yx,yy = e/det,b/det,d/det,a/det
            tx,ty = w/2+c,h/2-f
            tile = tile.transform(tile.size,Image.Transform.AFFINE,
                    (xx,xy,w/2-xx*tx-xy*ty,yx,yy,h/2-yx*tx-yy*ty),
                    resample=Image.Resampling.NEAREST)
    return tile


def parts(view, px, py, default='', direction=2, base_plane=-5, base_layer=2, parent=False, sub=0):
    asset,state,d,x,y,plane,layer,alpha,tint,layers,matrix,blend = view
    if not alpha or plane>=10 or plane==-80 or asset.endswith('lighting_object.dmi'):
        return
    if plane == -32767:
        plane = base_plane
    if layer<0:
        layer = base_layer
    if parent and d in (0,2):
        d = direction
    asset = asset or default
    px+=x
    py+=y
    for order,child in (layers or []):
        yield from parts(child,px,py,asset,d,plane,layer,True,sub+order)
    if asset:
        key = (asset,state or '',d,tint if isinstance(tint,str) else None,alpha,tuple(matrix or []))
        yield ((plane,layer,sub),px,py,key)


def draw(rows, dims, dest, tag, z, lower, shaded):
    w,h = dims
    base = Image.new('RGBA',(w*32,h*32),'#13171a')
    if lower:
        backdrop = ImageEnhance.Brightness(lower).enhance(.66)
        base.paste(backdrop)
        del backdrop
    luminance=Image.new('L',(w,h),210)
    sprites=[]
    for x,y,_,area,items in rows:
        t = items[0]
        if t is None:
            raise ValueError(f'No turf {x},{y},{z}')
        if t['type'].startswith('/turf/closed/') and lower:
            base.paste((26,25,24,255),((x-1)*32,(h-y)*32,x*32,(h-y+1)*32))
        if 'lux' in t:
            luminance.putpixel((x-1,h-y), min(255,round(90+160*(t["lux"]**.5))))
        for item in items:
            if not item or 'view' not in item:
                continue
            if 'openspace' in item['type']:
                # Vertical openings reveal the floor below. Keep their edges.
                for side,child in item['view'][9] or []:
                    if not child[1] or child[1].startswith("staticedge"):
                        continue
                    sprites.extend(parts(child,(x-1)*32,(y-1)*32,base_plane=-10))
                continue
            sprites.extend(parts(item['view'],(x-1)*32,(y-1)*32))
    sprites.sort(key=lambda t:(t[0][0],t[0][1],-t[2],t[0][2]))
    for _,x,y,k in sprites:
        im=frame(*k)
        if im is not None:
            base.alpha_composite(im,(x,h*32-y-im.height))
    print(tag,z,len(sprites),len(MISSING),'missing state/asset combinations',flush=True)
    view = base.convert('RGB')
    view.save(dest/f'{tag}-{z}.png',compress_level=2)
    view.thumbnail((1050,1050), Image.Resampling.LANCZOS)
    view.save(dest/f'{tag}-{z}-small.png')
    if shaded:
        field=luminance.resize(base.size,Image.Resampling.BILINEAR)
        ImageChops.multiply(base.convert('RGB'),field.convert('RGB')).save(dest/f'{tag}-{z}-light.jpg',quality=92)
    return base


def render(path, dest, shaded):
    dest.mkdir(exist_ok=True,parents=True)
    last_z = 1
    rows = []
    lower = None
    with path.open('rb') as f:
        for line in f:
            if not line.strip():
                continue
            row = json.loads(line)
            if row[2]!=last_z:
                dims=rows[-1][:2]
                if len(rows)!=dims[0]*dims[1]:
                    raise ValueError('incomplete level')
                lower = draw(rows,dims,dest,path.stem,last_z,lower,shaded)
                rows.clear()
                last_z=row[2]
            rows.append(row)
    draw(rows,rows[-1][:2],dest,path.stem,last_z,lower,shaded)
    with (dest/f'{path.stem}-missing.csv').open('w',newline='',encoding='utf-8-sig') as f:
        writer=csv.writer(f)
        writer.writerow(['file','state','reason'])
        writer.writerows(sorted(MISSING))


if __name__ == '__main__':
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('capture',type=Path)
    args.add_argument('out',type=Path)
    args.add_argument('--light',action='store_true')
    opt=args.parse_args()
    render(opt.capture,opt.out,opt.light)
