#!/usr/bin/env python3
import pathlib as P, sys, gzip, re, subprocess, tempfile, hashlib, shutil
root, initrd, mods = map(P.Path,sys.argv[1:4]); rel=sys.argv[4]
def blocks(s): return [b for b in s.strip().split('\n\n') if b.strip()]
def field(b,k):
 m=re.search(r'^'+re.escape(k)+r': (.*)$',b,re.M); return m.group(1) if m else ''
indexes=list(root.glob('dists/**/debian-installer/binary-arm64/Packages.gz'))
if not indexes: raise SystemExit('No installer package index found')
# Discover stock ABI names from the actual DVD, not a hardcoded Debian release.
allblocks=[b for p in indexes for b in blocks(gzip.decompress(p.read_bytes()).decode())]
status=initrd/'var/lib/dpkg/status'
embedded=blocks(status.read_text()) if status.exists() else []
# DVD media can omit the kernel-image udeb because the kernel is already booted.
# Recover ABI-qualified module names from both the index and embedded status.
stock=allblocks+embedded
rename={}
pattern=re.compile(r'^(kernel-image|.+-modules)-([0-9].*)-di$')
for b in stock:
 n=field(b,'Package'); m=pattern.fullmatch(n)
 if m: rename[n]=m.group(1)+'-'+rel+'-di'
core='kernel-image-'+rel+'-di'
categories={'crypto-modules','ext2-modules','ext4-modules','btrfs-modules','fat-modules','usb-modules','usb-storage-modules','scsi-modules','sata-modules','nvme-modules','nic-modules','nic-wireless-modules','input-modules','md-modules','dm-modules','fs-core-modules','fs-secondary-modules','loop-modules'}
names=set(rename.values()) | {core} | {n+'-'+rel+'-di' for n in categories}
print('Discovered stock module mappings:',len(rename),'; generating',len(names),'packages')
pool=root/'pool/main/a/asahi-installer-kernel'; pool.mkdir(parents=True,exist_ok=True)
new={}
for name in sorted(names):
 with tempfile.TemporaryDirectory() as d:
  p=P.Path(d); (p/'DEBIAN').mkdir()
  control=f'Package: {name}\nVersion: 1\nArchitecture: arm64\nSection: debian-installer\nPriority: optional\nPackage-Type: udeb\nMaintainer: Asahi local build <root@localhost>\nDescription: Asahi installer module bundle ({name})\n'
  if name==core:
   dest=p/'lib/modules'/rel; dest.parent.mkdir(parents=True); shutil.copytree(mods,dest,symlinks=True)
  else: control+=f'Depends: {core} (= 1)\nProvides: {name[:-len(rel)-4]}\n'
  (p/'DEBIAN/control').write_text(control)
  subprocess.run(['dpkg-deb','--root-owner-group','--build',str(p),str(pool/(name+'_1_arm64.udeb'))],check=True)
scan=subprocess.check_output(['dpkg-scanpackages','-t','udeb',str(pool.relative_to(root)),'/dev/null'],cwd=root,text=True)
new={field(b,'Package'):b for b in blocks(scan)}
assert set(new)==names
for p in indexes:
 old=blocks(gzip.decompress(p.read_bytes()).decode())
 result=[b for b in old if field(b,'Package') not in rename and field(b,'Package') not in ('systemd-boot-installer','grub-installer')]
 result.extend(new[n] for n in sorted(new)); data=('\n\n'.join(result)+'\n').encode()
 for suffix in ('','.gz','.xz'):
  q=p.with_name('Packages'+suffix)
  if suffix=='.gz': q.write_bytes(gzip.compress(data,mtime=0))
  elif q.exists(): q.write_bytes(__import__('lzma').compress(data) if suffix=='.xz' else data)
# Remove stale stock kernel package status; anna must see the new ABI packages.
status=initrd/'var/lib/dpkg/status'
if status.exists():
 bs=blocks(status.read_text()); status.write_text('\n\n'.join(b for b in bs if field(b,'Package') not in rename)+'\n')
# Refresh hashes for existing Release entries. Original Debian signatures no longer apply.
for p in root.glob('dists/**/Release'):
 lines=p.read_text().splitlines(); alg=None; out=[]; changed=False
 for line in lines:
  if not line.startswith(' '): alg={'MD5Sum:':'md5','SHA1:':'sha1','SHA256:':'sha256','SHA512:':'sha512'}.get(line); out.append(line); continue
  parts=line.split()
  if alg and len(parts)==3 and (p.parent/parts[2]).is_file():
   q=p.parent/parts[2]; data=q.read_bytes(); digest=hashlib.new(alg,data).hexdigest(); changed |= digest!=parts[0]; out.append(f' {digest} {len(data):16d} {parts[2]}')
  else: out.append(line)
 if changed:
  p.write_text('\n'.join(out)+'\n')
  for n in ('InRelease','Release.gpg'): (p.parent/n).unlink(missing_ok=True)
print('Integrated',len(new),'Asahi udebs for',rel)
