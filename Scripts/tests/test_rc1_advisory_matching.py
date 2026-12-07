import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from rc1_advisory_matching import affected,canonical_repository,complete_pages,match_feed

PINS=[{'identity':'swift-crypto','location':'https://github.com/apple/swift-crypto.git','state':{'version':'4.5.2','revision':'abc'}}]
def entry(aid,name,expr,url=None):
 return {'ghsa_id':aid,'state':'published','html_url':url or 'https://github.com/apple/swift-crypto/security/advisories/'+aid,
  'vulnerabilities':[{'package':{'ecosystem':'swift','name':name},'vulnerable_version_range':expr,'patched_versions':'5.1.2'}]}
class AdvisoryMatchingTests(unittest.TestCase):
 def test_two_missing_advisories_are_affected(self):
  pages=[[entry('GHSA-rch3-xxjq-365j','swift-crypto','<=5.1.1'),entry('GHSA-c24m-vphm-p22w','swift-crypto','>= 4.0.0, <= 5.1.1')]]
  x=match_feed(PINS,pages,'repository','swift-crypto')
  self.assertEqual({r['ghsa_id'] for r in x['matches'] if r['version_in_range']},{'GHSA-rch3-xxjq-365j','GHSA-c24m-vphm-p22w'})
  self.assertEqual(x['unresolved_identities'],[])
 def test_third_repo_advisory_and_closed_interval(self):
  x=match_feed(PINS,[[entry('GHSA-jwv7-rv4f-rff2','swift-crypto','>= 3.10.0, <= 5.0.2'),entry('GHSA-old','swift-crypto','4.0.0 - 4.3.0')]],'repository','swift-crypto')
  self.assertEqual([r['version_in_range'] for r in x['matches']],[True,False])
 def test_global_bare_alias_is_not_silently_matched(self):
  x=match_feed(PINS,[[entry('GHSA-a','swift-crypto','<=5.1.1')]],'global')
  self.assertEqual(x['matches'],[]);self.assertEqual(x['unresolved_identities'][0]['candidate_identities'],['swift-crypto'])
 def test_ambiguous_alias_is_retained(self):
  other={'identity':'swift-crypto','location':'https://github.com/other/swift-crypto.git','state':{'version':'1.0.0','revision':'def'}}
  x=match_feed(PINS+[other],[[entry('GHSA-a','swift-crypto','<=5.1.1')]],'global')
  self.assertEqual(len(x['unresolved_identities'][0]['candidate_identities']),2)
  with self.assertRaises(ValueError):match_feed(PINS+[other],[[]],'repository','swift-crypto')
 def test_spoofed_repo_context_rejected(self):
  with self.assertRaises(ValueError):match_feed(PINS,[[entry('GHSA-a','swift-crypto','<=5.1.1','https://github.com/other/swift-crypto/security/advisories/GHSA-a')]],'repository','swift-crypto')
 def test_exact_repository_identity_global(self):
  x=match_feed(PINS,[[entry('GHSA-a','https://github.com/apple/swift-crypto.git','<=5.1.1')]],'global')
  self.assertTrue(x['matches'][0]['version_in_range'])
 def test_unknown_range_and_prerelease_are_explicit(self):
  self.assertIsNone(affected('4.5.2','>=4.0.0 || <5.0.0'));self.assertIsNone(affected('4.5.2-beta','<=5.1.1'))
 def test_swift_half_open_version_ranges(self):
  self.assertTrue(affected('1.19.1','1.0.0..<1.19.2'))
  self.assertFalse(affected('1.19.2','1.0.0..<1.19.2'))
  self.assertFalse(affected('1.46.0','1.0.0..<1.20'))
  self.assertIsNone(affected('1.19.2','1.0.0..1.19.2'))
 def test_repository_scoped_swift_ecosystem_aliases(self):
  for alias in ('swiftpm','swift package manager'):
   a=entry('GHSA-a','swift-crypto','<=5.1.1');a['vulnerabilities'][0]['package']['ecosystem']=alias
   self.assertTrue(match_feed(PINS,[[a]],'repository','swift-crypto')['matches'][0]['version_in_range'])
   self.assertEqual(match_feed(PINS,[[a]],'global')['matches'],[])
 def test_incomplete_pagination_rejected(self):
  with self.assertRaises(ValueError):complete_pages([[{}]*100])
  with self.assertRaises(ValueError):complete_pages([[{}],[{}]])
  self.assertEqual(len(complete_pages([[{}]*100,[]])),100)
 def test_invalid_repo_urls_rejected(self):
  for x in ('https://evil.example/apple/swift-crypto','https://github.com/apple/swift-crypto/tree/main','https://a@github.com/apple/swift-crypto'):
   with self.assertRaises(ValueError):canonical_repository(x)
if __name__=='__main__':unittest.main()
