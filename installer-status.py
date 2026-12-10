import pathlib, sys
root=pathlib.Path(sys.argv[1])
p=root/'var/lib/dpkg/status'
if p.exists():
    blocks=p.read_text().split('\n\n')
    for i,b in enumerate(blocks):
        if b.startswith(('Package: systemd-boot-installer\n','Package: grub-installer\n')):
            blocks[i]='\n'.join(l for l in b.splitlines() if not l.startswith('Installer-Menu-Item:'))
    p.write_text('\n\n'.join(blocks))
