# Swift MCP SDK developer portal source

This standalone, documentation-only source builds a static development-preview landing page. It uses Python's standard library and the installed native Swift-DocC compiler when reviewed product archives are supplied. It does not contain SDK source, symbol graphs, investigation packets, credentials or build logs.

Build from a clean checkout into a new directory:

```sh
python3 build_site.py --output /path/to/new/site
```

Product archives may be supplied as `--reference Product=/path/to/Product.doccarchive` only after review of the exact native renderer and archive. `--allow-reviewed-native-renderer` enables those explicitly supplied references; it is not itself a security approval. The builder transforms each archive under `/Swift-MCP-SDK/Product/`, preserves the native navigator index at the additional guide path, validates public output and refuses an existing output directory. The initial renderer-free preview needs no DocC archives.

`MCPProtocol.docc/` contains the public-facing protocol catalog. The accompanying zero-context documentation-comment patch (apply with `git apply --unidiff-zero`) applies to SDK source commit `bc6c466071b39dcaac882942649c2581d29aacba`; it does not change declarations or implementation. The catalog deliberately omits internal qualification references. Generating a product reference still requires the corresponding native public symbol graph and review of the renderer.
