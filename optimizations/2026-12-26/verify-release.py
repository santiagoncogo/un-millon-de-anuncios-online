#!/usr/bin/env python3
"""Validate Android OAuth configuration and server capabilities without exposing credentials.
A pass is a static prerequisite only, not authorization to publish or proof of login.
"""
import argparse
import json
import re
import sys
from pathlib import Path


def sha1_fingerprint(value):
    raw = re.sub(r'[:\s]', '', str(value or '')).lower()
    return raw if re.fullmatch('[0-9a-f]{40}', raw) else None


def check(config, project, package, audience, play_sha1, upload_sha1, presenters, version, capabilities):
    result = {}
    result['project'] = config.get('project_info', {}).get('project_id') == project
    entries = [c for c in config.get('client', []) if c.get('client_info', {}).get('android_client_info', {}).get('package_name') == package]
    result['one_matching_android_application'] = len(entries) == 1
    clients = entries[0].get('oauth_client', []) if len(entries) == 1 else []
    result['web_oauth_audience'] = any(c.get('client_type') == 3 and c.get('client_id') == audience for c in clients)
    def android_client_allowed(fingerprint):
        if fingerprint is None:
            return False, False
        matching = [c for c in clients if c.get('client_type') == 1 and c.get('android_info', {}).get('package_name') == package and sha1_fingerprint(c.get('android_info', {}).get('certificate_hash')) == fingerprint and c.get('client_id')]
        return bool(matching), any(c['client_id'] in presenters for c in matching)
    result['play_android_oauth'], result['play_oauth_presenter_allowed'] = android_client_allowed(sha1_fingerprint(play_sha1))
    result['upload_android_oauth'], result['upload_oauth_presenter_allowed'] = android_client_allowed(sha1_fingerprint(upload_sha1))
    result['public_revision_protocol_2'] = version.get('public_revision_protocol') == 2 and bool(version.get('revision'))
    result['submission_protocol_2'] = version.get('submission_protocol') == 2 and capabilities.get('submission_protocol') == 2
    result['private_sync_protocol_2'] = version.get('sync_protocol') == 2 and capabilities.get('protocol_version') == 2 and capabilities.get('success') is True
    for flag in ('submission_receipts','inbox','inbox_read','favorites','preferences','push_queue','resumable_media'):
        result['capability_' + flag] = capabilities.get(flag) is True
    return result


def selftest():
    package='org.example.app'; project='example'; audience='web-id'; play='a'*40; upload='b'*40
    config={'project_info':{'project_id':project},'client':[{'client_info':{'android_client_info':{'package_name':package}},'oauth_client':[{'client_type':3,'client_id':audience},{'client_type':1,'client_id':'play-id','android_info':{'package_name':package,'certificate_hash':play}},{'client_type':1,'client_id':'upload-id','android_info':{'package_name':package,'certificate_hash':upload}}]}]}
    version={'public_revision_protocol':2,'revision':'example-revision','submission_protocol':2,'sync_protocol':2}
    capabilities={'success':True,'protocol_version':2,'submission_protocol':2,**{k:True for k in ('submission_receipts','inbox','inbox_read','favorites','preferences','push_queue','resumable_media')}}
    args=(config,project,package,audience,play,upload,{'play-id','upload-id'},version,capabilities)
    assert all(check(*args).values()), 'valid configuration rejected'
    bad=list(args);bad[6]={'upload-id'};assert not check(*bad)['play_oauth_presenter_allowed']
    bad=list(args);bad[4]='c'*40;assert not check(*bad)['play_android_oauth']
    bad=list(args);bad[7]={**version,'sync_protocol':0};assert not check(*bad)['private_sync_protocol_2']
    bad=list(args);bad[8]={**capabilities,'resumable_media':False};assert not check(*bad)['capability_resumable_media']
    bad=list(args);bad[0]={**config,'client':[]};assert not check(*bad)['one_matching_android_application']
    bad=list(args);bad[4]='';assert not check(*bad)['play_android_oauth']
    print('PASS: 7 static regression scenarios (synthetic).')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--self-test',action='store_true')
    p.add_argument('--config',type=Path);p.add_argument('--version',type=Path);p.add_argument('--capabilities',type=Path)
    p.add_argument('--project');p.add_argument('--package');p.add_argument('--web-audience');p.add_argument('--play-sha1');p.add_argument('--upload-sha1');p.add_argument('--presenter',action='append',default=[])
    a=p.parse_args()
    if a.self_test: selftest();return 0
    if not all((a.config,a.version,a.capabilities,a.project,a.package,a.web_audience)):
        p.error('config, version, capabilities, project, package and web-audience are required')
    try:
        data=[json.loads(p.read_text(encoding='utf-8')) for p in (a.config,a.version,a.capabilities)]
        result=check(data[0],a.project,a.package,a.web_audience,a.play_sha1,a.upload_sha1,set(a.presenter),data[1],data[2])
    except (OSError,ValueError,TypeError,AttributeError):
        print('Invalid input; no release permitted',file=sys.stderr);return 2
    print(json.dumps({'checks':result,'static_preconditions_met':all(result.values()),'release_authorized':False,'pending':'Real Google login and authenticated device synchronization must be tested.'},indent=2))
    return 0 if all(result.values()) else 1


if __name__=='__main__':sys.exit(main())
