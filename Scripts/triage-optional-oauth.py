#!/usr/bin/env python3
"""Extract only approved, value-free OAuth diagnostic evidence from private referee archives."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import tarfile

CASES = {
    'client-credentials-jwt': {
        'source_blob': 'd633f7a57fe3da3a3e9eaff28af213c3669beac9',
        'context_keys': ['client_id', 'private_key_pem', 'signing_algorithm'],
        'checks': {'client-credentials-grant-type': 'Expected client_credentials; authorization_code was observed.',
                   'client-credentials-jwt-verified': 'No client-credentials JWT-authenticated token request was observed.'}},
    'client-credentials-basic': {
        'source_blob': 'd633f7a57fe3da3a3e9eaff28af213c3669beac9',
        'context_keys': ['client_id', 'client_secret'],
        'checks': {'client-credentials-grant-type': 'Expected client_credentials; authorization_code was observed.',
                   'client-credentials-basic-auth': 'No client-credentials request with Basic authentication was observed.'}},
    'enterprise-managed-authorization': {
        'source_blob': 'eff5e255fac86344d2d212c5942454fa4664c731',
        'context_keys': ['client_id', 'client_secret', 'idp_client_id', 'idp_id_token', 'idp_issuer', 'idp_token_endpoint'],
        'checks': {'complete-flow-token-exchange': 'The expected identity-provider token exchange was not performed.',
                   'complete-flow-jwt-bearer': 'The expected JWT-bearer grant exchange was not performed.'}},
    'dpop': {
        'source_blob': '8b16ba5aae8bbec07123b69697e09750e9ff5876', 'context_keys': None,
        'checks': {'sep-1932-client-token-request-proof': 'No DPoP proof was observed at the token endpoint.',
                   'sep-1932-client-dpop-auth-scheme': 'The token was presented with Bearer rather than the DPoP scheme.',
                   'sep-1932-client-fresh-proof': 'The resource request proof was missing or malformed.'}},
    'dpop-nonce': {
        'source_blob': '8b16ba5aae8bbec07123b69697e09750e9ff5876', 'context_keys': None,
        'checks': {'sep-1932-client-token-request-proof': 'No DPoP proof was observed at the token endpoint.',
                   'sep-1932-client-dpop-auth-scheme': 'The token was presented with Bearer rather than the DPoP scheme.',
                   'sep-1932-client-fresh-proof': 'The resource request proof was missing or malformed.',
                   'sep-1932-client-as-nonce': 'No valid proof reached the authorization-server nonce challenge.',
                   'sep-1932-client-rs-nonce': 'No valid proof reached the resource-server nonce challenge.'}},
    'wif-jwt-bearer': {
        'source_blob': '4db0bd9c07612de7fc53f0d55af609962373d036',
        'context_keys': ['client_id', 'expired_jwt', 'valid_jwt', 'wrong_audience_jwt'],
        'checks': {'wif-assertion-verified': 'No JWT-bearer token request was observed.'}},
}
ARCHIVES = {
    'debug': '0baf2af42ca240fcd5cb2feeb3d7a10f074c3d84aa3f9a5e4a05fd12ac503899',
    'release': 'a4465ba081b91f83e729b97430aeb40773b76cfd0f3dd0fe44e8060794ab2888',
}

def sha(data): return hashlib.sha256(data).hexdigest()

def verify_message(check):
    ident = check['id']; text = (str(check.get('description', '')) + ' ' + str(check.get('errorMessage', ''))).lower()
    patterns = {
        'client-credentials-grant-type': [r'client_credentials', r'authorization_code'],
        'client-credentials-jwt-verified': [r'did not make a client.credentials token request'],
        'client-credentials-basic-auth': [r'did not make a client.credentials token request'],
        'complete-flow-token-exchange': [r'did not perform token exchange'],
        'complete-flow-jwt-bearer': [r'did not perform jwt bearer grant exchange'],
        'sep-1932-client-token-request-proof': [r'dpop', r'proof', r'token', r'endpoint'],
        'sep-1932-client-dpop-auth-scheme': [r'bearer', r'dpop', r'scheme'],
        'sep-1932-client-fresh-proof': [r'proof', r'missing|malformed'],
        'sep-1932-client-as-nonce': [r'never', r'proof', r'challenge'],
        'sep-1932-client-rs-nonce': [r'never', r'proof', r'challenge'],
        'wif-assertion-verified': [r'did not make a jwt.bearer token request'],
    }
    return all(re.search(p, text) for p in patterns[ident])

def inspect(profile, path):
    raw = Path(path).read_bytes()
    if sha(raw) != ARCHIVES[profile]: raise ValueError(f'{profile}: archive identity differs')
    import io
    out = {}
    with tarfile.open(fileobj=io.BytesIO(raw), mode='r:gz') as archive:
        members = archive.getmembers()
        logs = [m for m in members if m.name.endswith('/client/referee.stderr')]
        if len(logs) != 1: raise ValueError(f'{profile}: missing referee log')
        stderr = archive.extractfile(logs[0]).read().decode('utf-8', 'replace')
        contexts = []
        for line in stderr.splitlines():
            if 'With context: ' in line:
                try: contexts.append(json.loads(line.split('With context: ', 1)[1]))
                except (ValueError, TypeError): pass
        for name, spec in CASES.items():
            pattern = re.compile(r'/client/results/auth/' + re.escape(name) + r'-\d{4}-\d\d-\d\dT[^/]+/checks\.json$')
            found = [m for m in members if pattern.search(m.name)]
            if len(found) != 1: raise ValueError(f'{profile}: {name} has missing or duplicate checks')
            data = archive.extractfile(found[0]).read(); checks = json.loads(data)
            failures = [c for c in checks if c.get('status') == 'FAILURE']
            if {c.get('id') for c in failures} != set(spec['checks']) or any(not verify_message(c) for c in failures):
                raise ValueError(f'{profile}: {name} failure identity or sanitized interpretation differs')
            keys = spec['context_keys']
            context_count = sum(set(c) == set(keys) for c in contexts if isinstance(c, dict)) if keys else None
            if keys and context_count != 1: raise ValueError(f'{profile}: {name} context field set not found uniquely')
            err_name = found[0].name[:-len('checks.json')] + 'stderr.txt'
            err = archive.extractfile(err_name).read()
            out[name] = {'checks_sha256': sha(data), 'client_stderr_sha256': sha(err),
                         'failure_ids': sorted(spec['checks']), 'context_keyset_present': context_count == 1 if keys else None}
    return out

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--debug', required=True); parser.add_argument('--release', required=True)
    args = parser.parse_args()
    debug, release = inspect('debug', args.debug), inspect('release', args.release)
    result = {'schema': 'optional-oauth-triage-v1', 'tested_commit': 'c942c5cf61b39637dde8f78947ef2756ec15190a',
              'upstream_commit': 'f44482ba17df816d3176962a11cdf36aec9bda00', 'archive_sha256': ARCHIVES, 'cases': []}
    for name, spec in CASES.items():
        result['cases'].append({'scenario': 'auth/' + name, 'upstream_source_blob': spec['source_blob'],
            'context_field_names': spec['context_keys'], 'sanitized_failures': spec['checks'],
            'debug': debug[name], 'release': release[name], 'current_disposition': 'OPTIONAL_EXTENSION_NOT_ADMITTED',
            'rc1_scope_decision': 'UNRESOLVED'})
    print(json.dumps(result, indent=2, sort_keys=True))

if __name__ == '__main__':
    try: main()
    except (OSError, ValueError, KeyError, StopIteration, json.JSONDecodeError, tarfile.TarError) as error:
        # Never include raw archive contents, stderr, context, keys or tokens in errors.
        raise SystemExit('FAIL: sanitized evidence validation failed (' + type(error).__name__ + ')')
