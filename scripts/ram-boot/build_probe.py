"""Build a serial-only FIT with the lab's stock kernel and OpenWrt BusyBox."""
import gzip
import hashlib
import json
import stat
import struct
import subprocess
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / 'research' / 'ram-boot'
COMPONENTS = ROOT.parent / 'factory-firmware' / 'components'
BASELINE = 'rootfs-ubi.before-rename'
SEVEN_ZIP = Path(r'C:\Program Files\7-Zip\7z.exe')
ARCHIVE = COMPONENTS / f'{BASELINE}--ubi_rootfs.squashfs'
KERNEL_FIT = COMPONENTS / f'{BASELINE}--kernel.volume'
OUTPUT = ROOT / 'be94-stock-kernel-ram-probe.itb'


def u32(value):
    return struct.pack('>I', value)


def padded(data):
    return data + bytes(-len(data) % 4)


def read_tree(blob):
    magic, size, offset, strings, reserve = struct.unpack_from('>5I', blob)
    assert magic == 0xd00dfeed and size <= len(blob)
    reservations = bytearray()
    entry = blob[reserve:reserve + 16]
    while entry != bytes(16):
        reservations.extend(entry)
        reserve += 16
        entry = blob[reserve:reserve + 16]
    tree, stack = {}, []
    while True:
        token, = struct.unpack_from('>I', blob, offset)
        offset += 4
        if token == 1:
            end = blob.index(0, offset)
            stack.append(blob[offset:end].decode())
            offset = (end + 4) & ~3
            tree['/'.join(stack)] = {}
        elif token == 2:
            stack.pop()
        elif token == 3:
            length, name_offset = struct.unpack_from('>II', blob, offset)
            start = strings + name_offset
            name = blob[start:blob.index(0, start)].decode()
            offset += 8
            tree['/'.join(stack)][name] = blob[offset:offset + length]
            offset += (length + 3) & ~3
        elif token == 9:
            assert not stack
            return tree, bytes(reservations)
        else:
            assert token == 4


def write_tree(tree, reservations=b''):
    strings, structure = bytearray(), bytearray()
    names = {}

    def emit_node(path):
        structure.extend(u32(1) + padded(path.rsplit('/', 1)[-1].encode() + b'\0'))
        for name, value in tree[path].items():
            if name not in names:
                names[name] = len(strings)
                strings.extend(name.encode() + b'\0')
            structure.extend(struct.pack('>III', 3, len(value), names[name]) + padded(value))
        for child in tree:
            if child and child.rsplit('/', 1)[0] == path:
                emit_node(child)
        structure.extend(u32(2))

    emit_node('')
    structure.extend(u32(9))
    reserve = reservations + bytes(16)
    struct_offset = 40 + len(reserve)
    strings_offset = struct_offset + len(structure)
    header = struct.pack('>10I', 0xd00dfeed, strings_offset + len(strings),
                         struct_offset, strings_offset, 40, 17, 16, 0,
                         len(strings), len(structure))
    blob = header + reserve + structure + strings
    assert read_tree(blob) == (tree, reservations)
    return bytes(blob)


def extract(member):
    return subprocess.check_output([str(SEVEN_ZIP), 'x', '-so', str(ARCHIVE), member])


def cpio(entries):
    archive = bytearray()
    for inode, (name, mode, data, major, minor) in enumerate(entries, 1):
        file_name = name.encode() + b'\0'
        fields = (inode, mode, 0, 0, 1, 0, len(data), 0, 0, major, minor, len(file_name), 0)
        header = b'070701' + ''.join(f'{value:08x}' for value in fields).encode()
        archive.extend(padded(header + file_name) + padded(data))
    return bytes(archive)


def make_initramfs():
    init = b"""#!/bin/sh
if ! /bin/busybox mount -t proc proc /proc ||
   ! /bin/busybox mount -t sysfs sysfs /sys ||
   ! [ -r /proc/mtd ] ||
   /bin/busybox grep -q '^mtd[0-9]' /proc/mtd
then
    echo 'BE94: unable to confirm flash isolation, halting probe'
    while :; do /bin/busybox sleep 60; done
fi
echo 'BE94 RAM INITRAMFS READY'
/bin/busybox uname -a
echo 'Serial-only shell. Remove power to return to normal boot.'
exec /bin/sh
"""
    entries = [(name, stat.S_IFDIR | 0o755, b'', 0, 0)
               for name in ('bin', 'lib', 'dev', 'proc', 'sys', 'tmp')]
    for binary in ('bin/busybox', 'lib/libc.so', 'lib/libgcc_s.so.1'):
        data = extract(binary.replace('/', '\\'))
        assert data.startswith(b'\x7fELF') and data[4:6] == b'\x01\x01'
        assert struct.unpack_from('<H', data, 18)[0] == 40
        entries.append((binary, stat.S_IFREG | 0o755, data, 0, 0))
    assert b'/lib/ld-musl-armhf.so.1\0' in entries[6][2]
    entries.extend([
        ('bin/sh', stat.S_IFLNK | 0o777, b'busybox', 0, 0),
        ('lib/ld-musl-armhf.so.1', stat.S_IFLNK | 0o777, b'libc.so', 0, 0),
        ('dev/console', stat.S_IFCHR | 0o600, b'', 5, 1),
        ('dev/null', stat.S_IFCHR | 0o666, b'', 1, 3),
        ('init', stat.S_IFREG | 0o755, init, 0, 0),
        ('TRAILER!!!', 0, b'', 0, 0),
    ])
    return gzip.compress(cpio(entries), mtime=0)


def string(value):
    return value.encode() + b'\0'


def add_image(tree, name, props):
    path = f'/images/{name}'
    tree[path] = props
    data = props['data']
    tree[f'{path}/hash@1'] = {'algo': string('crc32'), 'value': u32(zlib.crc32(data))}
    tree[f'{path}/hash@2'] = {'algo': string('sha1'), 'value': hashlib.sha1(data).digest()}


def main():
    ROOT.mkdir(parents=True, exist_ok=True)
    stock, _ = read_tree(KERNEL_FIT.read_bytes())
    config = stock['/configurations/config@mi01.6']
    kernel = stock['/images/' + config['kernel'].rstrip(b'\0').decode()]
    fdt_props = stock['/images/' + config['fdt'].rstrip(b'\0').decode()].copy()
    board, reservations = read_tree(fdt_props['data'])
    assert board['']['compatible'].split(b'\0')[0] == b'qcom,ipq5332-ap-mi01.6'
    disabled = ['/soc/nand@79b0000', '/soc/spi@78b5000']
    for device in disabled:
        board[device]['status'] = string('disabled')
    board['/chosen']['bootargs'] = string('console=ttyMSM0,115200n8 rdinit=/init')
    fdt_props['data'] = write_tree(board, reservations)

    initramfs = make_initramfs()
    tree = {'': {'description': string('BE94 serial-only RAM probe'), '#address-cells': u32(1)},
            '/images': {}}
    add_image(tree, 'kernel@1', kernel)
    add_image(tree, 'fdt@1', fdt_props)
    add_image(tree, 'ramdisk@1', {
        'description': string('Minimal stock OpenWrt userspace'),
        'type': string('ramdisk'), 'arch': string('arm'), 'os': string('linux'),
        'compression': string('none'), 'data': initramfs,
    })
    tree['/configurations'] = {'default': string('config@1')}
    tree['/configurations/config@1'] = {
        'description': string('AP-MI01.6 serial RAM probe'),
        'kernel': string('kernel@1'), 'fdt': string('fdt@1'), 'ramdisk': string('ramdisk@1'),
    }
    blob = write_tree(tree)
    OUTPUT.write_bytes(blob)
    (ROOT / 'be94-ram-probe-initramfs.cpio.gz').write_bytes(initramfs)
    metadata = {
        'filename': OUTPUT.name, 'bytes': len(blob), 'sha256': hashlib.sha256(blob).hexdigest(),
        'kernel_firmware': 'WN-7T94XR 1.1.1', 'kernel_version': '5.4.213',
        'kernel_load_address': hex(int.from_bytes(kernel['load'], 'big')),
        'board': 'qcom,ipq5332-ap-mi01.6', 'flash_controllers_disabled': disabled,
        'expected_serial_marker': 'BE94 RAM INITRAMFS READY',
        'validation': 'Offline FIT and initramfs verification only',
    }
    (ROOT / 'probe-manifest.json').write_text(json.dumps(metadata, indent=2) + '\n')
    print(json.dumps(metadata, indent=2))


if __name__ == '__main__':
    main()
