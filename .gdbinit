set disassembly-flavor intel
set pagination off
python
import pathlib

gef_init = pathlib.Path("/usr/share/gef/gef.py")
if gef_init.is_file():
    gdb.execute(f"source {gef_init}")
else:
    gdb.write(f"GEF is not installed at {gef_init}; GEF commands are unavailable.\n", gdb.STDERR)
end

