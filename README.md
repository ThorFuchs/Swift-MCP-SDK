# Swift MCP SDK developer portal source

This standalone, documentation-only source builds a static development-preview landing page. It uses Python's standard library and the installed native Swift-DocC compiler when reviewed product archives are supplied. It does not contain SDK source, symbol graphs, investigation packets, credentials or build logs.

Build from a clean checkout into a new directory:

```sh
python3 build_site.py --output /path/to/new/site
```

Product archives may be supplied as `--reference Product=/path/to/Product.doccarchive` only after review of the exact native renderer and archive. `--allow-reviewed-native-renderer` enables those explicitly supplied references; it is not itself a security approval. The builder transforms each archive under `/Swift-MCP-SDK/Product/`, preserves the native navigator index at the additional guide path, validates public output and refuses an existing output directory. The initial renderer-free preview needs no DocC archives.
