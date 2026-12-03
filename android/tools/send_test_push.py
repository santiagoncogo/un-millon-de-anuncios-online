"""Send short-lived FCM messages only to a random instrumentation-test topic.

Requires google-auth, requests, and GOOGLE_APPLICATION_CREDENTIALS for this project.
"""
import argparse
import re
import time
from google.auth import default
from google.auth.transport.requests import AuthorizedSession

parser=argparse.ArgumentParser()
parser.add_argument("topic")
parser.add_argument("--minutes",type=int,default=5,choices=range(1,16))
parser.add_argument("--extended",action="store_true",help="Pantalla bloqueada y actividad cerrada en el dispositivo de ensayo")
args=parser.parse_args()
if not re.fullmatch(r"uma-lab-[0-9a-f]{32}",args.topic):
    parser.error("Se requiere el destino individual de un ensayo")
credentials,project=default(scopes=["https://www.googleapis.com/auth/firebase.messaging"])
if project!="un-millon-de-anuncios":
    parser.error("El proyecto de Firebase no corresponde a esta app")
session=AuthorizedSession(credentials)
url="https://fcm.googleapis.com/v1/projects/un-millon-de-anuncios/messages:send"
end=time.monotonic()+60*args.minutes
sent=0
while time.monotonic()<end:
    for suffix in (("-locked","-closed") if args.extended else ("-fg","-bg")):
        topic=args.topic+suffix
        message={"topic":topic,"android":{"priority":"HIGH","ttl":"20s"},
                 "data":{"title":"Prueba de entrega UMA","body":"Ensayo del dispositivo Android","tag":topic,
                         "type":"qa","audience":"public","url":"https://unmillondeanuncios.online/"}}
        response=session.post(url,json={"message":message},timeout=15)
        if response.status_code!=200:
            raise SystemExit(f"Firebase devolvió HTTP {response.status_code}")
        sent+=1
    if sent==2:print("Los dos destinos de prueba fueron aceptados por Firebase.",flush=True)
    time.sleep(12)
