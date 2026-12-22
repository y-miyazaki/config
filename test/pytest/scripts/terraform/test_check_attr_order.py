"""Tests for scripts/terraform/check_attr_order.py

- resource blocks: meta-arguments (count, for_each, provider, providers) first, then arguments, then nested blocks
  grouped by type, then lifecycle and depends_on; --meta-keys keeps region/tags-style keys first
- module, output and variable blocks follow their style-guide layouts; other block types are untouched
- locals are sorted only with alphabetical ordering; section comments or duplicate names skip a block
- without alphabetical ordering, ordinary arguments keep their order and are not a violation
- the parser treats strings, interpolation, heredocs, comments, multi-line values and CRLF correctly
- rewrites are idempotent and verified against lost lines; the CLI checks, fixes and skips .terraform caches
- fix writes atomically: the file mode is kept and a failed write leaves the original and no temporary file
"""

from __future__ import annotations

from pathlib import Path

import pytest
from helpers import load_module

tao = load_module("scripts/terraform/check_attr_order.py")


def run(text: str, meta_keys: bool = False, alphabetical: bool = True) -> tuple[str, list[str], list[str]]:
    return tao.process_text(text, meta_keys, alphabetical)


# Resource blocks


def test_meta_keys_option_keeps_region_first() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  region = "r"\n  alpha = 2\n  tags = {}\n  mid = 3\n}\n'
    out, changed, _ = run(src, meta_keys=True)
    assert out == 'resource "a" "b" {\n  region = "r"\n  alpha = 2\n  mid = 3\n  tags = {}\n  zeta = 1\n}\n'
    assert len(changed) == 1


def test_region_is_an_ordinary_argument_by_default() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  region = "r"\n  alpha = 2\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  alpha = 2\n  region = "r"\n  zeta = 1\n}\n'


def test_already_sorted_is_untouched() -> None:
    src = 'resource "a" "b" {\n  region = "r"\n  alpha = 2\n  tags = {}\n  zeta = 1\n}\n'
    out, changed, skipped = run(src, meta_keys=True)
    assert out == src
    assert (changed, skipped) == ([], [])


def test_nested_blocks_keep_order_and_follow_arguments() -> None:
    src = (
        'resource "a" "b" {\n  provisioner "local-exec" {\n    command = "x"\n  }\n  zeta = 1\n'
        "  lifecycle {\n    ignore_changes = [a]\n  }\n  alpha = 2\n}\n"
    )
    out, _, _ = run(src)
    assert out == (
        'resource "a" "b" {\n  alpha = 2\n  zeta = 1\n\n  provisioner "local-exec" {\n    command = "x"\n  }\n\n'
        "  lifecycle {\n    ignore_changes = [a]\n  }\n}\n"
    )


def test_tags_is_an_ordinary_argument() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  tags = {}\n  alpha = 1\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  alpha = 1\n  tags = {}\n  zeta = 1\n}\n'


def test_lifecycle_then_depends_on_go_last() -> None:
    src = (
        'resource "a" "b" {\n  depends_on = [x]\n  lifecycle {\n    prevent_destroy = true\n  }\n'
        "  ebs {\n    size = 1\n  }\n  alpha = 1\n}\n"
    )
    out, _, _ = run(src)
    assert out == (
        'resource "a" "b" {\n  alpha = 1\n\n  ebs {\n    size = 1\n  }\n\n'
        "  lifecycle {\n    prevent_destroy = true\n  }\n\n  depends_on = [x]\n}\n"
    )


def test_blocks_are_separated_except_consecutive_same_type() -> None:
    src = (
        'resource "a" "b" {\n  zeta = 1\n  provisioner "x" {\n    a = 1\n  }\n  provisioner "y" {\n    a = 2\n  }\n'
        "  ebs {\n    size = 1\n  }\n  alpha = 1\n}\n"
    )
    out, _, _ = run(src)
    assert out == (
        'resource "a" "b" {\n  alpha = 1\n  zeta = 1\n\n  provisioner "x" {\n    a = 1\n  }\n'
        '  provisioner "y" {\n    a = 2\n  }\n\n  ebs {\n    size = 1\n  }\n}\n'
    )


def test_blocks_already_ordered_get_normalized_separators() -> None:
    src = 'resource "a" "b" {\n  a = 1\n\n  ebs {\n    s = 1\n  }\n  nic {\n    s = 1\n  }\n}\n'
    out, changed, _ = run(src)
    assert len(changed) == 1
    assert "  }\n\n  nic {" in out
    src = 'resource "a" "b" {\n  provisioner "x" {\n    a = 1\n  }\n\n  provisioner "y" {\n    a = 2\n  }\n}\n'
    out, changed, _ = run(src)
    assert out == src.replace("}\n\n  provisioner", "}\n  provisioner")


def test_section_comment_block_with_correct_order_is_ok_despite_separators() -> None:
    src = (
        'resource "a" "b" {\n  # section\n\n  a = 1\n\n  provisioner "x" {\n    a = 1\n  }\n\n'
        '  provisioner "y" {\n    a = 2\n  }\n}\n'
    )
    assert run(src) == (src, [], [])


def test_correct_block_layout_is_untouched() -> None:
    src = (
        'resource "a" "b" {\n  a = 1\n\n  provisioner "x" {\n    a = 1\n  }\n  provisioner "y" {\n    a = 2\n  }\n\n'
        "  ebs {\n    s = 1\n  }\n}\n"
    )
    out, changed, _ = run(src)
    assert (out, changed) == (src, [])


def test_same_type_blocks_are_grouped_keeping_their_order() -> None:
    src = (
        'resource "a" "b" {\n  a = 1\n\n  provisioner "x" {\n    a = 1\n  }\n\n  ebs {\n    s = 1\n  }\n\n'
        '  provisioner "y" {\n    a = 2\n  }\n}\n'
    )
    out, changed, _ = run(src)
    assert len(changed) == 1
    assert out == (
        'resource "a" "b" {\n  a = 1\n\n  provisioner "x" {\n    a = 1\n  }\n  provisioner "y" {\n    a = 2\n  }\n\n'
        "  ebs {\n    s = 1\n  }\n}\n"
    )


def test_comment_above_block_keeps_separator_stable() -> None:
    src = 'resource "a" "b" {\n  a = 1\n\n  # about ebs\n  ebs {\n    s = 1\n  }\n}\n'
    out, changed, _ = run(src)
    assert (out, changed) == (src, [])


def test_head_meta_arguments_in_fixed_order() -> None:
    src = 'resource "a" "b" {\n  alpha = 1\n  providers = p\n  provider = q\n  # about count\n  count = 1\n  for_each = y\n}\n'
    out, _, _ = run(src)
    assert out == (
        'resource "a" "b" {\n  # about count\n  count = 1\n  for_each = y\n  provider = q\n  providers = p\n\n  alpha = 1\n}\n'
    )


def test_provider_is_a_meta_argument_and_goes_first() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  provider = aws.west\n  alpha = 2\n  count = 1\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  count = 1\n  provider = aws.west\n\n  alpha = 2\n  zeta = 1\n}\n'


def test_leading_comment_travels_with_argument() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  # about alpha\n  alpha = 2\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  # about alpha\n  alpha = 2\n  zeta = 1\n}\n'


def test_resource_source_and_version_are_ordinary_arguments() -> None:
    src = 'resource "a" "b" {\n  version = 1\n  alpha = 2\n  source = "s"\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  alpha = 2\n  source = "s"\n  version = 1\n}\n'


def test_block_header_with_trailing_comment_is_reordered() -> None:
    src = 'resource "a" "b" { # note\n  zeta = 1\n  alpha = 2\n}\n'
    out, changed, _ = run(src)
    assert out == 'resource "a" "b" { # note\n  alpha = 2\n  zeta = 1\n}\n'
    assert len(changed) == 1


@pytest.mark.parametrize(
    "src",
    [
        'resource "a" "b" {\n  # --- group ---\n\n  zeta = 1\n  alpha = 2\n}\n',
        'resource "a" "b" {\n  zeta = 1\n  alpha = 2\n  zeta = 3\n}\n',
    ],
    ids=["section-comment", "duplicate-argument"],
)
def test_resource_block_with_section_comment_or_duplicate_argument_is_skipped(src: str) -> None:
    out, changed, skipped = run(src)
    assert out == src
    assert changed == []
    assert len(skipped) == 1


def test_other_block_types_are_untouched() -> None:
    src = 'terraform {\n  zeta = 1\n  alpha = 2\n}\nprovider "p" {\n  region = "r"\n  alias = "a"\n}\n'
    out, changed, _ = run(src)
    assert out == src
    assert changed == []


# Module blocks


def test_module_layout() -> None:
    src = (
        'module "m" {\n  zeta = 1\n  region = "r"\n  version = "1"\n  providers = { aws = aws.west }\n'
        '  source = "s"\n  is_enabled = true\n  alpha = 2\n  for_each = x\n}\n'
    )
    out, _, _ = run(src, meta_keys=True)
    assert out == (
        'module "m" {\n  for_each = x\n  providers = { aws = aws.west }\n\n  source = "s"\n  version = "1"\n\n'
        '  is_enabled = true\n  region = "r"\n\n  alpha = 2\n  zeta = 1\n}\n'
    )


def test_module_lifecycle_and_depends_on_go_last() -> None:
    src = 'module "m" {\n  depends_on = [x]\n  zeta = 1\n  lifecycle {\n    prevent_destroy = true\n  }\n  source = "s"\n  alpha = 2\n}\n'
    out, _, _ = run(src)
    assert out == (
        'module "m" {\n  source = "s"\n\n  alpha = 2\n  zeta = 1\n\n  lifecycle {\n    prevent_destroy = true\n  }\n\n  depends_on = [x]\n}\n'
    )


# Output blocks


def test_output_follows_style_guide_order() -> None:
    src = (
        'output "o" {\n  depends_on = [x]\n  sensitive = true\n  value = v\n  extra = 1\n  description = "d"\n'
        "  type = string\n  precondition {\n    condition = true\n  }\n}\n"
    )
    out, changed, _ = run(src)
    assert len(changed) == 1
    assert out == (
        'output "o" {\n  type = string\n  description = "d"\n  value = v\n  sensitive = true\n  extra = 1\n\n'
        "  precondition {\n    condition = true\n  }\n\n  depends_on = [x]\n}\n"
    )


def test_correct_output_is_untouched() -> None:
    src = 'output "o" {\n  description = "d"\n  value = v\n  sensitive = true\n}\n'
    assert run(src) == (src, [], [])


def test_output_does_not_treat_count_or_region_specially() -> None:
    out, _, _ = run('output "o" {\n  value = v\n  region = r\n  description = "d"\n}\n')
    assert out == 'output "o" {\n  description = "d"\n  value = v\n  region = r\n}\n'


# Variable blocks


def test_variable_follows_style_guide_order() -> None:
    src = (
        'variable "v" {\n  sensitive = true\n  validation {\n    condition = true\n  }\n  default = 1\n'
        '  nullable = false\n  description = "d"\n  type = number\n}\n'
    )
    out, changed, _ = run(src)
    assert len(changed) == 1
    assert out == (
        'variable "v" {\n  type = number\n  description = "d"\n  default = 1\n  sensitive = true\n  nullable = false\n\n'
        "  validation {\n    condition = true\n  }\n}\n"
    )


def test_correct_variable_is_untouched() -> None:
    src = 'variable "v" {\n  type = string\n  description = "d"\n  default = "x"\n}\n'
    assert run(src) == (src, [], [])


def test_multiple_validation_blocks_stay_together() -> None:
    src = (
        'variable "v" {\n  description = "d"\n  type = number\n  validation {\n    condition = true\n  }\n'
        "  validation {\n    condition = false\n  }\n}\n"
    )
    out, _, _ = run(src)
    assert out == (
        'variable "v" {\n  type = number\n  description = "d"\n\n  validation {\n    condition = true\n  }\n'
        "  validation {\n    condition = false\n  }\n}\n"
    )


@pytest.mark.parametrize(
    "src",
    [
        'output "o" {\n  value = a\n  value = b\n}\n',
        'variable "v" {\n  type = a\n  type = b\n}\n',
        "locals {\n  a = 1\n  a = 2\n}\n",
    ],
    ids=["output", "variable", "locals"],
)
def test_block_with_duplicate_name_is_skipped(src: str) -> None:
    _, changed, skipped = run(src)
    assert (changed, len(skipped)) == ([], 1)


# Locals


def test_locals_are_sorted_with_alphabetical() -> None:
    out, changed, _ = run("locals {\n  zeta = 1\n  depends_on = 2\n  alpha = {\n    b = 1\n  }\n}\n")
    assert len(changed) == 1
    assert out == "locals {\n  alpha = {\n    b = 1\n  }\n  depends_on = 2\n  zeta = 1\n}\n"


def test_locals_header_without_space_is_sorted_as_locals() -> None:
    out, _, _ = run("locals{\n  zeta = 1\n  depends_on = 2\n  alpha = 3\n}\n")
    assert out == "locals{\n  alpha = 3\n  depends_on = 2\n  zeta = 1\n}\n"


def test_meta_keys_do_not_apply_to_locals() -> None:
    out, _, _ = run("locals {\n  zeta = 1\n  region = 2\n  alpha = 3\n}\n", meta_keys=True)
    assert out == "locals {\n  alpha = 3\n  region = 2\n  zeta = 1\n}\n"


@pytest.mark.parametrize(
    ("src", "alphabetical"),
    [("locals {\n  zeta = 1\n  alpha = 2\n}\n", False), ("locals {\n  alpha = 1\n  zeta = 2\n}\n", True)],
    ids=["unsorted-without-alphabetical", "already-sorted"],
)
def test_locals_are_untouched_without_alphabetical_or_when_sorted(src: str, alphabetical: bool) -> None:
    out, changed, _ = run(src, alphabetical=alphabetical)
    assert (out, changed) == (src, [])


def test_locals_with_section_comment_are_skipped() -> None:
    src = "locals {\n  # network\n\n  zeta = 1\n  alpha = 2\n}\n"
    out, changed, skipped = run(src)
    assert (out, changed, len(skipped)) == (src, [], 1)


# Default (non-alphabetical) ordering


def test_source_and_version_stay_after_meta_arguments_by_default() -> None:
    src = 'module "m" {\n  zeta = 1\n  version = "1"\n  source = "s"\n  count = 2\n  alpha = 2\n}\n'
    out, _, _ = run(src, alphabetical=False)
    assert out == 'module "m" {\n  count = 2\n\n  source = "s"\n  version = "1"\n\n  zeta = 1\n  alpha = 2\n}\n'


def test_order_of_ordinary_arguments_is_kept_without_alphabetical() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  alpha = 2\n  lifecycle {\n    prevent_destroy = true\n  }\n  count = 1\n}\n'
    out, _, _ = run(src, alphabetical=False)
    assert (
        out == 'resource "a" "b" {\n  count = 1\n\n  zeta = 1\n  alpha = 2\n\n  lifecycle {\n    prevent_destroy = true\n  }\n}\n'
    )


def test_unsorted_arguments_are_not_a_violation_without_alphabetical() -> None:
    src = 'resource "a" "b" {\n  zeta = 1\n  alpha = 2\n}\n'
    out, changed, _ = run(src, alphabetical=False)
    assert (out, changed) == (src, [])


def test_cli_alphabetical_option(tmp_path: Path) -> None:
    target = tmp_path / "main.tf"
    target.write_text('resource "a" "b" {\n  zeta = 1\n  alpha = 1\n}\n', encoding="utf-8")
    assert tao.main([str(target)]) == 0
    assert tao.main([str(target), "--alphabetical"]) == 1
    assert tao.main([str(target), "--alphabetical", "--fix"]) == 0
    assert target.read_text(encoding="utf-8") == 'resource "a" "b" {\n  alpha = 1\n  zeta = 1\n}\n'


# Parsing


def test_braces_in_strings_and_interpolation() -> None:
    src = 'resource "a" "b" {\n  zeta = "{ ${var.x} }"\n  alpha = "}"\n  mid = { a = "${b}" }\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  alpha = "}"\n  mid = { a = "${b}" }\n  zeta = "{ ${var.x} }"\n}\n'


def test_escaped_interpolation_does_not_open_interpolation() -> None:
    src = 'resource "a" "b" {\n  zeta = "$${literal"\n  alpha = 1\n}\nresource "c" "d" {\n  y = 1\n  x = 2\n}\n'
    out, changed, _ = run(src)
    assert len(changed) == 2
    assert 'resource "c" "d" {\n  x = 2\n  y = 1\n}' in out


def test_heredoc_body_is_opaque() -> None:
    src = 'resource "a" "b" {\n  zeta = <<-EOT\n    { not = "a block" }\n    alpha = 1\n  EOT\n  alpha = 2\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  alpha = 2\n  zeta = <<-EOT\n    { not = "a block" }\n    alpha = 1\n  EOT\n}\n'


def test_multiline_values_move_as_a_unit() -> None:
    src = 'resource "a" "b" {\n  zeta = [\n    1,\n    2,\n  ]\n  alpha = {\n    k = "v"\n  }\n}\n'
    out, _, _ = run(src)
    assert out == 'resource "a" "b" {\n  alpha = {\n    k = "v"\n  }\n  zeta = [\n    1,\n    2,\n  ]\n}\n'


def test_comment_containing_braces() -> None:
    out, _, _ = run('resource "a" "b" {\n  zeta = 1 # {\n  alpha = 2 // }\n}\n')
    assert out == 'resource "a" "b" {\n  alpha = 2 // }\n  zeta = 1 # {\n}\n'


def test_crlf_preserved() -> None:
    out, _, _ = run('resource "a" "b" {\r\n  zeta = 1\r\n  alpha = 2\r\n}\r\n')
    assert out == 'resource "a" "b" {\r\n  alpha = 2\r\n  zeta = 1\r\n}\r\n'


def test_condition_operators_are_not_attributes() -> None:
    out, _, _ = run('resource "a" "b" {\n  zeta = a == b ? 1 : 2\n  alpha = c\n}\n')
    assert out == 'resource "a" "b" {\n  alpha = c\n  zeta = a == b ? 1 : 2\n}\n'


# Verify and CLI


def test_rewrite_is_idempotent() -> None:
    src = 'module "m" {\n  zeta = 1\n  source = "s"\n  alpha = 2\n  depends_on = [x]\n}\n'
    once, _, _ = run(src)
    twice, changed, _ = run(once)
    assert once == twice
    assert changed == []
    assert tao.verify(src, once) is None


def test_verify_detects_lost_line() -> None:
    assert tao.verify("a = 1\nb = 2\n", "a = 1\n") is not None


def test_cli_check_and_fix(tmp_path: Path) -> None:
    target = tmp_path / "main.tf"
    target.write_text('resource "a" "b" {\n  zeta = 1\n  alpha = 2\n}\n', encoding="utf-8")
    assert tao.main([str(target), "--alphabetical"]) == 1
    assert "zeta = 1\n  alpha" in target.read_text(encoding="utf-8")
    assert tao.main([str(target), "--alphabetical", "--fix"]) == 0
    assert target.read_text(encoding="utf-8") == 'resource "a" "b" {\n  alpha = 2\n  zeta = 1\n}\n'
    assert tao.main([str(target), "--alphabetical"]) == 0


def test_cli_skips_terraform_cache_dir(tmp_path: Path) -> None:
    cached = tmp_path / ".terraform" / "modules" / "x"
    cached.mkdir(parents=True)
    (cached / "main.tf").write_text('resource "a" "b" {\n  z = 1\n  a = 2\n}\n', encoding="utf-8")
    assert tao.main([str(tmp_path), "--alphabetical"]) == 0


# Atomic write


def test_fix_keeps_file_mode_and_leaves_no_temporary_files(tmp_path: Path) -> None:
    target = tmp_path / "main.tf"
    target.write_text('resource "a" "b" {\n  zeta = 1\n  alpha = 2\n}\n', encoding="utf-8")
    target.chmod(0o640)
    assert tao.main([str(target), "--alphabetical", "--fix"]) == 0
    assert target.stat().st_mode & 0o777 == 0o640
    assert [entry.name for entry in tmp_path.iterdir()] == ["main.tf"]


def test_failed_write_leaves_original_untouched_and_cleans_up(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    target = tmp_path / "main.tf"
    original = 'resource "a" "b" {\n  zeta = 1\n  alpha = 2\n}\n'
    target.write_text(original, encoding="utf-8")

    def fail(*_args, **_kwargs):
        raise OSError("disk full")

    monkeypatch.setattr(Path, "replace", fail)
    with pytest.raises(OSError, match="disk full"):
        tao.write_atomically(target, "rewritten\n")
    assert target.read_text(encoding="utf-8") == original
    assert [entry.name for entry in tmp_path.iterdir()] == ["main.tf"]
