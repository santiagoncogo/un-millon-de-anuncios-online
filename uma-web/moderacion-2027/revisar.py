from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
root=Path(__file__).parent
source='uma-moderacion/uma-moderacion.php'
p=root/'UMA-Moderacion-1.0.0.zip'
with ZipFile(p) as z:
    assert z.testzip() is None and z.namelist()==[source]
    assert z.read(source)==(root/source).read_bytes()
    assert not (z.getinfo(source).external_attr>>16)&0o111
print('ZIP verificado', p.stat().st_size, sha256(p.read_bytes()).hexdigest())

source='uma-diagnostico-moderacion/uma-diagnostico-moderacion.php'
p=root/'UMA-Diagnostico-Moderacion-1.0.0.zip'
with ZipFile(p) as z:
    assert z.testzip() is None and z.namelist()==[source]
    assert z.read(source)==(root/source).read_bytes()
    assert not (z.getinfo(source).external_attr>>16)&0o111
print('ZIP verificado', p.stat().st_size, sha256(p.read_bytes()).hexdigest())
