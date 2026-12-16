import os, json, pyarrow.fs as fs, pyarrow.dataset as ds, pyarrow.compute as pc
px=os.environ.get("HTTPS_PROXY") or os.environ.get("https_proxy")
s3=fs.S3FileSystem(anonymous=True, region="us-west-2", proxy_options=px)
path="overturemaps-us-west-2/release/2026-11-18.0/theme=transportation/type=segment/"
d=ds.dataset(path, filesystem=s3, format="parquet")
print([f.name for f in d.schema][:40])
W,E_,S,N=69.2185,69.2740,41.3110,41.3490
b=lambda k: pc.field(("bbox",k))
flt=(b("xmin")<E_)&(b("xmax")>W)&(b("ymin")<N)&(b("ymax")>S)&(pc.field("subtype")=="road")
cols=[c for c in ["id","geometry","class","subclass","width_rules","road_surface","names"] if c in d.schema.names]
t=d.to_table(columns=cols+["bbox"], filter=flt)
print(t.num_rows)
import pyarrow.parquet as pq; pq.write_table(t,"shx_segments.parquet")
