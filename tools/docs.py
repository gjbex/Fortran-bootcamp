"""MkDocs hooks for the bootcamp's repository links and local equation renderer."""

import re
import sys
from pathlib import Path

from mkdocs.exceptions import PluginError
from mkdocs.structure.files import File


def on_files(files, config):
    # The SVG bundle embeds its own fonts and works under a Pages project path.
    prefix = Path(sys.prefix)
    if sys.platform == "win32":
        prefix /= "Library"
    bundle = prefix / "lib/mathjax/es5/tex-svg.js"
    files.append(File.generated(config, "assets/tex-svg.js", abs_src_path=str(bundle)))


def on_page_markdown(markdown, page, config, files):
    """Keep links outside docs/ usable in both the checkout and the published site."""
    root = Path(config.docs_dir).parent

    def repository_link(match):
        path, _, fragment = match[1].partition("#")
        target = (Path(page.file.abs_src_path).parent / path).resolve()
        if not target.exists() or not target.is_relative_to(root):
            raise PluginError(f"{page.file.src_uri}: invalid repository link {match[1]}")
        kind = "tree" if target.is_dir() else "blob"
        url = f"{config.repo_url}/{kind}/main/{target.relative_to(root).as_posix()}"
        return "](" + url + ("#" + fragment if fragment else "") + ")"

    return re.sub(r"\]\((\.\./[^)\s]+)\)", repository_link, markdown)
