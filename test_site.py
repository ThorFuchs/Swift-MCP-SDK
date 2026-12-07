#!/usr/bin/env python3
"""Exercise preview visibility and public-content guards without publishing."""
import tempfile
import unittest
from pathlib import Path
import build_site

class SiteTests(unittest.TestCase):
 def test_product_inventory_and_eligible_links(self):
  self.assertEqual(len(build_site.PRODUCTS),20)
  text=build_site.landing('a'*40,{'MCPProtocol'})
  self.assertIn('Development preview',text)
  self.assertIn('rel="icon" href="data:image/svg+xml,',text)
  self.assertIn('/Swift-MCP-SDK/MCPProtocol/documentation/mcpprotocol/',text)
  self.assertNotIn('/Swift-MCP-SDK/MCPServer/documentation/mcpserver/',text)
  self.assertIn('Reference in preparation',text)
  self.assertIn('No SDK release or API freeze is implied',text)
 def test_source_links_are_pinned_and_distinguished(self):
  text=build_site.landing('a'*40,set())
  self.assertIn('not a compiled DocC API reference',text)
  for path in ('MCPProtocol.md','UnderstandingWireModel.md','GeneratedWireReference'):
   self.assertIn(path,text)
  self.assertIn(build_site.DOC_SOURCE,text)
  self.assertNotIn('/Swift-MCP-SDK/MCPProtocol/documentation/',text)
 def test_guides_are_escaped_and_linked(self):
  text=build_site.landing('a'*40,set())
  for slug in build_site.GUIDES:self.assertIn('/Swift-MCP-SDK/guides/'+slug+'/',text)
  self.assertEqual(build_site.inline_markdown('<script>'), '&lt;script&gt;')
  self.assertIn('<code>Client</code>',build_site.inline_markdown('`Client`'))
  for filename in build_site.GUIDES.values():
   page=build_site.render_guide(Path(__file__).parent/'guides'/filename)
   self.assertIn('Development preview',page)
   self.assertIn('Skip to content',page)
   self.assertNotIn('<script',page)
 def test_rejects_sensitive_marker(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);(root/'index.html').write_text('<p>/Users/example/private</p>')
   with self.assertRaisesRegex(ValueError,'local path or credential'):
    build_site.validate(root)
 def test_rejects_symlink_and_broken_hosting_prefix(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);(root/'index.html').write_text('<a href="/documentation/">broken</a>')
   with self.assertRaisesRegex(ValueError,'hosting prefix'):
    build_site.validate(root)
   (root/'index.html').write_text('<p>ok</p>');(root/'escape').symlink_to('/tmp')
   with self.assertRaisesRegex(ValueError,'symlink'):
    build_site.validate(root)
 def test_rejects_missing_link_and_private_source_file(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);(root/'index.html').write_text('<a href="/Swift-MCP-SDK/missing/">missing</a>')
   with self.assertRaisesRegex(ValueError,'missing linked file'):
    build_site.validate(root)
   (root/'index.html').write_text('<p>ok</p>');(root/'source.swift').write_text('')
   with self.assertRaisesRegex(ValueError,'private source or evidence'):
    build_site.validate(root)
if __name__=='__main__':unittest.main()
