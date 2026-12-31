from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
root=Path(__file__).parent
source='uma-moderacion/uma-moderacion.php'
p=root/'UMA-Moderacion-1.0.3.zip'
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

# El cliente ya contiene el cambio de moderación. La prueba de widgets lo ejecuta.
d=root.resolve().parents[1]/'uma-native/lib'
for f,terms in [('extensions.dart',['_withListingSession','readCurrent','Publicación confirmada']),('account.dart',['submitListingEdit','listingRevision']),('my_account.dart',['listingRevision'])]:
    for marker in terms:
        assert marker in (d/f).read_text(), marker
print('Moderación integrada en las fuentes de los clientes')
