# Copernicus DSM -> silliq yer relyefi (DTM ga yaqin) Shayxontohur uchun, o'yin koordinatalarida
import numpy as np, rasterio, struct, sys
from scipy import ndimage
from rasterio.windows import from_bounds
X0,Z0,X1,Z1 = 900-1000, 500-1000, 900+3800+1000, 500+3200+1000
CELL = 10.0
lon=lambda x: 69.2797 - x/83738.343
lat=lambda z: 41.3111 + z/111059.926
with rasterio.open('/tmp/ovt/dem.tif') as ds:
    w = from_bounds(lon(X1)-0.01, lat(Z0)-0.01, lon(X0)+0.01, lat(Z1)+0.01, ds.transform)
    a = ds.read(1, window=w).astype(np.float64); tr = ds.window_transform(w)
# DSM: binolar/daraxtlar bo'rtmalarini olib tashlash: 5x5 piksel (~150 m) minimum, keyin silliqlash
lo = ndimage.grey_opening(a, size=(5,5))
lo = ndimage.gaussian_filter(lo, 2.0)
nx = int((X1-X0)/CELL)+1; nz = int((Z1-Z0)/CELL)+1
xs = X0 + np.arange(nx)*CELL; zs = Z0 + np.arange(nz)*CELL
LX, LZ = np.meshgrid(lon(xs), lat(zs))
inv = ~tr
c, r = inv * (LX, LZ)
h = ndimage.map_coordinates(lo, [r-0.5, c-0.5], order=1, mode='nearest')
shx = (LX<=lon(900)) & (LX>=lon(4700)) & (LZ>=lat(500)) & (LZ<=lat(3700))
base = h[shx].min()
h = h - base
print('range in SHX', h[shx].min(), h[shx].max(), 'base', base)
with open(sys.argv[1],'wb') as f:
    f.write(struct.pack('<4f2i', X0, Z0, CELL, base, nx, nz)); f.write(h.astype('<f4').tobytes())
def at(x,z):
    i=int((z-Z0)/CELL); j=int((x-X0)/CELL); return h[i,j]
for nm,(x,z) in {'chorsu':(4097,928),'taxtapul':(1850,3000),'hastimom':(3216,2932),'kaykovus':(3562,3204),'anhor':(1193,627)}.items(): print(nm, round(at(x,z),2))
