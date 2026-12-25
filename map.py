import json,math,urllib.request,urllib.parse,time
bb='38.560,68.768,38.595,68.805';la0,lo0=38.5765,68.7866
q=f'[out:json][timeout:120];(way["highway"~"^(primary|secondary|tertiary|residential|trunk)$"]({bb});way["building"]({bb}););out geom;'
for u in ['https://overpass-api.de/api/interpreter','https://overpass.kumi.systems/api/interpreter']*3:
    try:
        d=json.load(urllib.request.urlopen(urllib.request.Request(u,urllib.parse.urlencode({'data':q}).encode(),{'User-Agent':'tajikistan-drive-game'}),timeout=180));break
    except Exception as e: print(e);time.sleep(30)
r=[];b=[]
for w in d['elements']:
    t=w.get('tags',{});p=[]
    for g in w['geometry']: p+=[round((g['lon']-lo0)*111320*math.cos(math.radians(la0)),1),round(-(g['lat']-la0)*111320,1)]
    if 'highway' in t: r.append([{'trunk':16,'primary':16,'secondary':13,'tertiary':11}.get(t['highway'],7),t.get('name',''),p])
    else:
        try: h=int(float(t.get('building:levels',0)))*3.2
        except: h=0
        b.append([h or 6+w['id']%5*2,p[:-2]])
print(len(r),len(b));assert len(r)>50
json.dump({'r':r,'b':b},open('app/src/main/assets/map.js','w'),ensure_ascii=False,separators=(',',':'))
f='app/src/main/assets/map.js';s=open(f).read();open(f,'w').write('const MAP='+s)
# OSM (c) OpenStreetMap contributors
