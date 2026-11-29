# tools/atpg_host.py do ProDOS_InstBoot: nome exigido pela ponte serial v7 (#atpg ...).
# Todo o codigo esta em pb_host_v1.py (testes do PRODBOOT pela serial).
import os, importlib.util
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pb_host_v1.py')
_s = importlib.util.spec_from_file_location('pb_host_v1', _p); _m = importlib.util.module_from_spec(_s); _s.loader.exec_module(_m)
boot, upload, run, monitor, snap, keys = _m.boot, _m.upload, _m.run, _m.monitor, _m.snap, _m.keys
