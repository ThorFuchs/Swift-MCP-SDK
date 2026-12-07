"""Conservative matching of GitHub Swift advisories to locked source identities."""
import re
from urllib.parse import urlsplit


def canonical_repository(url):
    p = urlsplit(url)
    if p.scheme != 'https' or p.hostname != 'github.com' or p.username or p.password or p.query or p.fragment:
        raise ValueError('unsupported repository identity')
    parts = p.path.strip('/').removesuffix('.git').split('/')
    if len(parts) != 2 or not all(parts):
        raise ValueError('repository identity must be owner/name')
    return 'github.com/' + '/'.join(parts).lower()


def affected(version, expression):
    def parse(value):
        if not re.fullmatch(r'\d+(?:\.\d+){0,2}',value):
            raise ValueError('unsupported semantic version')
        parts = tuple(map(int,value.split('.')))
        return parts+(0,)*(3-len(parts))
    try:
        actual = parse(version)
        if not isinstance(expression,str): return None
        half_open = re.fullmatch(r'\s*(\d+(?:\.\d+){0,2})\s*\.\.<\s*(\d+(?:\.\d+){0,2})\s*',expression)
        if half_open:
            low,high=map(parse,half_open.groups())
            return low <= actual < high
        interval = re.fullmatch(r'\s*(\d+(?:\.\d+){0,2})\s+-\s+(\d+(?:\.\d+){0,2})\s*',expression)
        if interval:
            low,high=map(parse,interval.groups())
            return low <= actual <= high
        for clause in expression.split(','):
            match=re.fullmatch(r'\s*(<=|>=|<|>|=)\s*(\d+(?:\.\d+){0,2})\s*',clause)
            if not match: return None
            op,bound=match.groups(); target=parse(bound)
            if not {'<':actual<target,'<=':actual<=target,'>':actual>target,'>=':actual>=target,'=':actual==target}[op]: return False
        return True
    except (ValueError,TypeError):
        return None


def complete_pages(pages):
    if not isinstance(pages,list) or not pages or not all(isinstance(p,list) for p in pages):
        raise ValueError('expected nonempty slurped page list')
    if any(len(p)!=100 for p in pages[:-1]) or len(pages[-1])>=100:
        raise ValueError('pagination incomplete or unproven')
    return [entry for page in pages for entry in page]


def match_feed(pins, pages, source, repository_identity=None):
    by_repo={}; by_name={}
    for pin in pins:
        ident=pin['identity'].casefold(); repo=canonical_repository(pin['location'])
        if repo in by_repo: raise ValueError('duplicate repository identity')
        by_repo[repo]=pin; by_name.setdefault(ident,[]).append(pin)
    context=None
    if repository_identity is not None:
        candidates=by_name.get(repository_identity.casefold(),[])
        if len(candidates)!=1: raise ValueError('repository context is missing or ambiguous')
        context=candidates[0]
    results=[]; unresolved=[]; ignored_ecosystems={}
    for advisory in complete_pages(pages):
        aid=advisory.get('ghsa_id'); url=advisory.get('html_url','')
        if not aid or not isinstance(url,str): raise ValueError('advisory identity missing')
        if context:
            expected='https://'+canonical_repository(context['location'])+'/security/advisories/'+aid.lower()
            if url.lower().rstrip('/')!=expected: raise ValueError('repository advisory URL does not match context')
            if advisory.get('state')!='published': raise ValueError('repository advisory not published')
        for item in advisory.get('vulnerabilities',[]):
            package=item.get('package') or {}; ecosystem=(package.get('ecosystem') or '').casefold(); raw=(package.get('name') or '').strip()
            # Repository-scoped aliases are accepted only after source identity verification.
            if ecosystem!='swift' and not (context and ecosystem in {'swiftpm','swift package manager'}):
                ignored_ecosystems[ecosystem]=ignored_ecosystems.get(ecosystem,0)+1; continue
            pin=None; method=None
            if raw.lower().startswith('https://'):
                try: pin=by_repo.get(canonical_repository(raw))
                except ValueError: pass
                if pin: method='exact_repository_url'
            elif raw.lower().startswith('github.com/'):
                try: pin=by_repo.get(canonical_repository('https://'+raw))
                except ValueError: pass
                if pin: method='exact_repository_url'
            elif context and raw.casefold() == context['identity'].casefold():
                pin=context; method='repository_scoped_package_name'
            if not pin:
                aliases=[p['identity'] for p in by_name.get(raw.casefold(),[])] if '/' not in raw else []
                unresolved.append({'ghsa_id':aid,'source':source,'package_name':raw,'candidate_identities':aliases,'reason':'unverified_package_identity' if aliases else 'not_mapped_to_locked_repository'})
                continue
            expr=item.get('vulnerable_version_range')
            results.append({'ghsa_id':aid,'url':url,'source':source,'match_method':method,'package':pin['identity'],
                'version':pin['state'].get('version'),'revision':pin['state'].get('revision'),'range':expr,
                'patched_version':item.get('patched_versions',item.get('first_patched_version')),
                'version_in_range':affected(pin['state'].get('version'),expr),'withdrawn_at':advisory.get('withdrawn_at')})
    return {'matches':results,'unresolved_identities':unresolved,'ignored_ecosystems':ignored_ecosystems}
