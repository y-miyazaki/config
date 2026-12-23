#!/usr/bin/env perl
use strict;
use warnings;
use File::Glob ':glob';

# Sync flow:
# 1) category-*.md: normalize rule title lines to "**ID (LEVEL): Title**"
# 2) common-checklist.md: regenerate mechanically from category headers + rules
# 3) instructions/*.instructions.md: replace Guidelines block with checklist content
#    (## in checklist -> ### under Guidelines)

my %map = (
  'agent-skills-review'   => '.apm/packages/common/.apm/instructions/agent-skills.instructions.md',
  'github-actions-review' => '.apm/packages/github-actions/.apm/instructions/github-actions-workflow.instructions.md',
  'go-review'             => '.apm/packages/go/.apm/instructions/go.instructions.md',
  'instructions-review'   => '.apm/packages/common/.apm/instructions/instructions.instructions.md',
  'python-review'         => '.apm/packages/python/.apm/instructions/python.instructions.md',
  'shell-script-review'   => '.apm/packages/shell-script/.apm/instructions/shell-script.instructions.md',
  'terraform-review'      => '.apm/packages/terraform/.apm/instructions/terraform.instructions.md',
);

# Category files excluded from always-on instructions Guidelines (still in review checklist).
# go-test / pytest instructions own TEST and TAP; pairing obligations live in Scope only (no ItemID).
my %instructions_category_excludes = (
  'go-review' => {
    'category-testing.md'             => 1,
    'category-test-anti-patterns.md' => 1,
  },
  'python-review' => {
    'category-testing.md' => 1,
  },
);

# Rule IDs excluded from synced Guidelines (still in review checklist).
# Pairing gates (TEST-00) belong in Scope prose, not numbered Guidelines bullets.
my %instructions_rule_excludes = (
  'shell-script-review' => {
    'TEST-00' => 1,
  },
);

sub rule_id_from_entry {
  my ($rule) = @_;
  my ($id) = $rule =~ /^([A-Z][A-Z0-9]*-[0-9]+[a-z]?)/;
  return $id;
}

sub is_excluded_rule_from_instructions {
  my ($skill, $rule) = @_;
  my $id = rule_id_from_entry($rule);
  return 0 if !defined $id;
  my $ex = $instructions_rule_excludes{$skill};
  return $ex && $ex->{$id};
}

sub is_excluded_from_instructions {
  my ($skill, $path) = @_;
  my ($base) = $path =~ m{([^/]+)$};
  return 0 if !defined $base;
  my $ex = $instructions_category_excludes{$skill};
  return $ex && $ex->{$base};
}

my %code_mod_guidelines = (
  'agent-skills-review' => [
    '- Automate deterministic checks (existence, quantitative, file presence) in skill `scripts/`; keep judgment-based checks in the review skill workflow.',
  ],
  'github-actions-review' => [
    '- Keep map keys alphabetically ordered per ORD-01 in companion github-actions-workflow rules (stem `github-actions-workflow`).',
  ],
  'go-review' => [
    '- When adding or changing behavior, add or update *_test.go files in the same change; follow companion Go Test rules (stem `go-test`) for test layout.',
  ],
  'instructions-review' => [
    '- Keep applyTo precise to distributed rule paths; use stem-based companion cross-links (G-03, G-04, G-05).',
    '- Do not embed always-run lint/validate recipes or "hooks handle it" skip explanations in always-on instructions.',
    '- When instruction files are updated, re-evaluate instruction quality against this file\'s STRUCT/TEST rules.',
  ],
  'python-review' => [
    '- When adding or changing behavior, add or update pytest tests in the same change; follow companion pytest rules (stem `pytest`) for test layout.',
  ],
  'shell-script-review' => [
    '- When adding or changing shell scripts or sourced libraries, add or update the paired Bats suite in the same change; follow the repository\'s established bats layout per companion Bats rules (stem `bats`).',
  ],
  'terraform-review' => [
    '- Keep argument keys inside resource/module/data/local blocks in Terraform style guide order (ORD-01).',
  ],
);

sub read_all {
  my ($f) = @_;
  open my $fh, '<', $f or die "open $f: $!\n";
  local $/;
  my $s = <$fh>;
  close $fh;
  return $s;
}

sub write_all {
  my ($f, $s) = @_;
  open my $fh, '>', $f or die "write $f: $!\n";
  print {$fh} $s;
  close $fh;
}

sub normalize_category_rule_line {
  my ($line, $lvl_ref) = @_;

  # Generic category style:
  # **ID: Title** or **ID (LEVEL): Title**
  if ($line =~ /^\*\*([A-Z][A-Z0-9]*-[0-9]+[a-z]?)(?: \((MUST|SHOULD|CAN)\))?:\s*(.*?)\*\*\s*$/) {
    my ($id, $cur, $title) = ($1, $2, $3);
    # A level written in the category file is the source of truth; the instructions level is the fallback
    my $level = $cur // $lvl_ref->{$id} // 'SHOULD';
    return "**$id ($level): $title**\n";
  }

  # agent-skills category style:
  # ## ID: Title
  if ($line =~ /^## ([A-Z][A-Z0-9]*-[0-9]+[a-z]?):\s*(.+?)\s*$/) {
    my ($id, $title) = ($1, $2);
    my $level = $lvl_ref->{$id} // 'SHOULD';
    return "**$id ($level): $title**\n";
  }

  return $line;
}

sub normalize_section_header {
  my ($header) = @_;
  $header =~ s/^\s+//;
  $header =~ s/\s+$//;
  # Keep semantic label but drop ordering index like "6. " for H3 consistency.
  $header =~ s/^\d+\.\s+//;
  return $header;
}

# STRUCT-05: domain rules first, Anti-Patterns last (before Code Modification Guidelines).
# category-anti-patterns.md sorts first alphabetically; defer AP files to the end.
sub is_anti_patterns_category_file {
  my ($path) = @_;
  my ($base) = $path =~ m{([^/]+)$};
  return defined $base && $base =~ /^category-(?:test-)?anti-patterns\.md$/;
}

sub order_category_files {
  my (@files) = @_;
  my (@domain, @ap);
  for my $f (@files) {
    if (is_anti_patterns_category_file($f)) {
      push @ap, $f;
    } else {
      push @domain, $f;
    }
  }
  return (sort @domain), (sort @ap);
}

# Skills that could not be synced; reported at the end so "sync completed" is never misleading
my @skipped;

sub skip_skill {
  my ($skill, $reason) = @_;
  push @skipped, "$skill: $reason";
  print STDERR "WARN: skipping $skill ($reason)\n";
}

for my $skill (sort keys %map) {
  my $instr = $map{$skill};
  # Extract package path from instruction file path (e.g., .apm/packages/common/.apm -> .apm/packages/common)
  # or determine ref_dir based on skill location
  my $ref_dir;
  if ($instr =~ m{^(.apm/packages/[^/]+)/\.apm/instructions/}) {
    $ref_dir = "$1/.apm/skills/$skill/references";
  } elsif ($instr =~ m{^\.apm/instructions/}) {
    $ref_dir = ".apm/skills/$skill/references";
  } else {
    next;
  }
  unless (-d $ref_dir) { skip_skill($skill, "references dir not found: $ref_dir"); next; }
  unless (-f $instr)   { skip_skill($skill, "instructions file not found: $instr"); next; }

  my %level_by_id;
  my $instr_txt = read_all($instr);
  while ($instr_txt =~ /\*\*([A-Z][A-Z0-9]*-[0-9]+[a-z]?) \((MUST|SHOULD|CAN)\)\*\*:/g) {
    $level_by_id{$1} = $2;
  }
  while ($instr_txt =~ /^- ([A-Z][A-Z0-9]*-[0-9]+[a-z]?) \((MUST|SHOULD|CAN)\):/gm) {
    $level_by_id{$1} = $2;
  }

  my @category_files = order_category_files(grep { -f $_ } bsd_glob("$ref_dir/category-*.md"));
  if (!@category_files) { skip_skill($skill, "no category-*.md in $ref_dir"); next; }

  my @parsed_categories;

  # 1) normalize category files with levels
  for my $cf (@category_files) {
    open my $in, '<', $cf or die "open $cf: $!\n";
    my @out;
    while (my $line = <$in>) {
      push @out, normalize_category_rule_line($line, \%level_by_id);
    }
    close $in;
    write_all($cf, join('', @out));

    open my $pin, '<', $cf or die "open $cf: $!\n";
    my @sections;
    my $current;
    while (my $line = <$pin>) {
      chomp $line;

      if ($line =~ /^#{1,2}\s+(.*)$/) {
        if (defined $current) {
          push @sections, $current;
        }
        $current = {
          header => $1,
          rules  => [],
        };
        next;
      }

      if ($line =~ /^\*\*([A-Z][A-Z0-9]*-[0-9]+[a-z]? \((?:MUST|SHOULD|CAN)\): .*?)\*\*$/) {
        next if !defined $current;
        push @{$current->{rules}}, {
          rule   => $1,
          checks => [],
        };
        next;
      }

      if ($line =~ /^Check:\s*(.+)$/) {
        next if !defined $current;
        next if !@{$current->{rules}};
        push @{$current->{rules}->[-1]->{checks}}, $1;
        next;
      }
    }
    close $pin;
    if (defined $current) {
      push @sections, $current;
    }
    push @parsed_categories, { file => $cf, sections => \@sections };
  }

  # 2) regenerate common-checklist.md
  my $checklist = "$ref_dir/common-checklist.md";
  unless (-f $checklist) { skip_skill($skill, "checklist not found: $checklist"); next; }

  my ($title) = split /\n/, read_all($checklist);
  my @out = ($title, '');

  for my $parsed (@parsed_categories) {
    for my $section (@{$parsed->{sections}}) {
      next if !@{$section->{rules}};
      push @out, '' if @out && $out[-1] ne '';
      push @out, "## " . normalize_section_header($section->{header}), '';
      push @out, map { "- " . $_->{rule} } @{$section->{rules}};
    }
  }

  # compact blank lines
  my @normalized;
  my $prev_blank = 0;
  for my $l (@out) {
    if ($l eq '') {
      next if $prev_blank;
      $prev_blank = 1;
      push @normalized, $l;
    } else {
      $prev_blank = 0;
      push @normalized, $l;
    }
  }
  push @normalized, '' if @normalized && $normalized[-1] ne '';
  write_all($checklist, join("\n", @normalized));

  # 3) replace Guidelines in instruction
  #    Emit ItemID + title only (no Check: children) to keep always-on instructions thin.
  #    Full Check/Why/Fix stay in category-*.md for review skills.
  my @guideline_lines;
  for my $parsed (@parsed_categories) {
    next if is_excluded_from_instructions($skill, $parsed->{file});
    for my $section (@{$parsed->{sections}}) {
      my @rules = grep { !is_excluded_rule_from_instructions($skill, $_->{rule}) } @{$section->{rules}};
      next if !@rules;
      push @guideline_lines, '' if @guideline_lines && $guideline_lines[-1] ne '';
      push @guideline_lines, "### " . normalize_section_header($section->{header}), '';
      push @guideline_lines, map { "- " . $_->{rule} } @rules;
    }
  }

  my $guideline_block = join("\n", @guideline_lines);
  $guideline_block =~ s/^\n+//;

  my $cmg_lines_ref = $code_mod_guidelines{$skill} // [];
  if (@{$cmg_lines_ref}) {
    $guideline_block .= "\n" if $guideline_block !~ /\n\z/;
    $guideline_block .= "\n### Code Modification Guidelines\n\n";
    $guideline_block .= join("\n", @{$cmg_lines_ref}) . "\n";
  }

  $guideline_block =~ s/\n+\z//;
  $guideline_block .= "\n";

  my $txt = read_all($instr);
  if ($txt =~ /\n## Guidelines\n.*?\n## Testing and Validation\n/s) {
    $txt =~ s/\n## Guidelines\n.*?\n## Testing and Validation\n/\n## Guidelines\n\n$guideline_block\n## Testing and Validation\n/s;
    write_all($instr, $txt);
  } else {
    skip_skill($skill, "no '## Guidelines' ... '## Testing and Validation' block in $instr");
  }
}

if (@skipped) {
  printf "sync completed with %d skipped skill(s): %s\n", scalar(@skipped), join('; ', @skipped);
} else {
  print "sync completed\n";
}
