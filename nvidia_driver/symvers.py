"""Print a Module.symvers for a kernel image (vmlinux): the list of functions it offers to drivers."""
import struct
import sys

data = open(sys.argv[1], "rb").read()
table_offset = struct.unpack_from("<Q", data, 0x28)[0]
entry_size, count, names_index = struct.unpack_from("<HHH", data, 0x3A)
# Per section: name, type, flags, address, offset, size, ...
sections = [struct.unpack_from("<IIQQQQIIQQ", data, table_offset + i * entry_size) for i in range(count)]
names_offset = sections[names_index][4]


def text_at(offset):
    return data[offset : data.index(b"\0", offset)].decode()


def text_at_address(address):
    for _, kind, flags, start, offset, size, *_ in sections:
        if flags & 2 and kind != 8 and start <= address < start + size:
            return text_at(offset + address - start)
    raise SystemExit(f"address {address:#x} is in no section")


by_name = {text_at(names_offset + s[0]): s for s in sections}
for section, kind in (("__ksymtab", "EXPORT_SYMBOL"), ("__ksymtab_gpl", "EXPORT_SYMBOL_GPL")):
    _, _, _, start, offset, size, *_ = by_name[section]
    # Each entry holds three offsets, relative to their own place: value, name, namespace
    for i in range(0, size, 12):
        _, name, namespace = struct.unpack_from("<iii", data, offset + i)
        name = text_at_address(start + i + 4 + name)
        namespace = text_at_address(start + i + 8 + namespace)
        print(f"0x00000000\t{name}\tvmlinux\t{kind}\t{namespace}")
