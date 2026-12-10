import pathlib as P, gzip, sys, re, hashlib
root=P.Path(sys.argv[1]); rel=sys.argv[2]; core='kernel-image-'+rel+'-di'; found=False
for p in root.glob('dists/**/debian-installer/binary-arm64/Packages.gz'):
 for b in gzip.decompress(p.read_bytes()).decode().split('\n\n'):
  fields=dict(re.findall(r'^([\w-]+): (.*)$',b,re.M)); n=fields.get('Package','')
  if n==core: found=True
  if n.startswith('kernel-image-') and n.endswith('-di') and n!=core: raise SystemExit('Stock kernel remains: '+n)
  if n.endswith('-'+rel+'-di'):
   q=root/'udebs'/P.Path(fields['Filename']).name
   assert q.is_file() and hashlib.sha256(q.read_bytes()).hexdigest()==fields['SHA256'], n
assert found, 'Asahi kernel udeb not indexed in finished ISO'
print('Finished ISO installer package index verified')
