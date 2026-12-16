package main

import (
	"bytes"
	"context"
	"errors"
	"io"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/urfave/cli/v3"

	"github.com/y-miyazaki/config/cmd/terraform/internal/registry"
	"github.com/y-miyazaki/config/cmd/terraform/internal/updater"
)

const testModule = `module "vpc" {
  source  = "acme/vpc/aws"
  version = "1.0.0"
}
`

type stubResolver struct{ version string }

func (s stubResolver) LatestEligible(_ context.Context, _ string, _ time.Duration) (string, error) {
	if s.version == "" {
		return "", registry.ErrNoEligibleVersion
	}
	return s.version, nil
}

// stubRunner pretends terraform works; the current plan differs from the baseline
// when changed is set.
type stubRunner struct{ changed bool }

func (stubRunner) Init(context.Context, string, ...string) (string, error)     { return "", nil }
func (stubRunner) Validate(context.Context, string) (string, error)            { return "", nil }
func (stubRunner) Plan(context.Context, string, ...string) (string, error)     { return "", nil }
func (s stubRunner) Show(_ context.Context, _, planFile string) (string, error) {
	if s.changed && strings.HasSuffix(planFile, ".terraform_current.plan") {
		return "changed", nil
	}
	return "same", nil
}

func newProject(t *testing.T) string {
	t.Helper()
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "main.tf"), []byte(testModule), 0o600); err != nil {
		t.Fatalf("setup: %v", err)
	}
	return dir
}

func TestRun(t *testing.T) {
	t.Parallel()

	tests := []struct {
		name       string
		args       func(dir string) []string
		deps       deps
		wantCode   int
		wantStdout string
		wantStderr string
		wantFile   string
	}{
		{
			name:       "check only lists modules",
			args:       func(d string) []string { return []string{"module_updater", "--check-only", d} },
			deps:       deps{resolver: stubResolver{}, runner: stubRunner{}},
			wantStdout: "Found: acme/vpc/aws (current: 1.0.0) in main.tf",
			wantFile:   `"1.0.0"`,
		},
		{
			name:       "dry run reports the update",
			args:       func(d string) []string { return []string{"module_updater", "-d", d} },
			deps:       deps{resolver: stubResolver{version: "2.0.0"}, runner: stubRunner{}},
			wantStdout: "[dry-run]",
			wantFile:   `"1.0.0"`,
		},
		{
			name:       "update with verified plan",
			args:       func(d string) []string { return []string{"module_updater", d} },
			deps:       deps{resolver: stubResolver{version: "2.0.0"}, runner: stubRunner{}},
			wantStdout: "Modules updated: 1",
			wantFile:   `"2.0.0"`,
		},
		{
			name:       "no plan mode skips terraform",
			args:       func(d string) []string { return []string{"module_updater", "--no-plan", "--min-release-age", "0", d} },
			deps:       deps{resolver: stubResolver{version: "2.0.0"}, runner: stubRunner{}},
			wantStdout: "(no plan mode)",
			wantFile:   `"2.0.0"`,
		},
		{
			name:       "plan difference fails the run and rolls back",
			args:       func(d string) []string { return []string{"module_updater", d} },
			deps:       deps{resolver: stubResolver{version: "2.0.0"}, runner: stubRunner{changed: true}},
			wantCode:   exitError,
			wantStdout: "Modules failed: 1",
			wantStderr: "1 module(s) failed to update",
			wantFile:   `"1.0.0"`,
		},
		{
			name:       "missing directory argument is a usage error",
			args:       func(string) []string { return []string{"module_updater"} },
			deps:       deps{resolver: stubResolver{}, runner: stubRunner{}},
			wantCode:   exitUsage,
			wantStderr: "exactly one terraform directory is required",
		},
		{
			name:       "invalid minimum age is a usage error",
			args:       func(d string) []string { return []string{"module_updater", "--min-release-age", "soon", d} },
			deps:       deps{resolver: stubResolver{}, runner: stubRunner{}},
			wantCode:   exitUsage,
			wantStderr: "invalid minimum release age",
		},
		{
			name:       "unreadable directory is a runtime error",
			args:       func(string) []string { return []string{"module_updater", "/nonexistent/terraform"} },
			deps:       deps{resolver: stubResolver{}, runner: stubRunner{}},
			wantCode:   exitError,
			wantStderr: "no such file",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			dir := newProject(t)
			var stdout, stderr bytes.Buffer
			code := run(context.Background(), tt.args(dir), &stdout, &stderr, tt.deps)
			if code != tt.wantCode {
				t.Fatalf("run() = %d, want %d (stderr: %s)", code, tt.wantCode, stderr.String())
			}
			if !strings.Contains(stdout.String(), tt.wantStdout) {
				t.Errorf("stdout = %q, want to contain %q", stdout.String(), tt.wantStdout)
			}
			if !strings.Contains(stderr.String(), tt.wantStderr) {
				t.Errorf("stderr = %q, want to contain %q", stderr.String(), tt.wantStderr)
			}
			if tt.wantFile != "" {
				b, err := os.ReadFile(filepath.Join(dir, "main.tf")) //nolint:gosec // G304 - the path is a test temp file
				if err != nil {
					t.Fatalf("read back: %v", err)
				}
				if !strings.Contains(string(b), tt.wantFile) {
					t.Errorf("main.tf = %q, want to contain %q", b, tt.wantFile)
				}
			}
		})
	}
}

func TestParseMinAge(t *testing.T) {
	t.Parallel()

	tests := []struct {
		name    string
		value   string
		want    time.Duration
		wantErr error
	}{
		{name: "days", value: "7d", want: 7 * 24 * time.Hour},
		{name: "zero days", value: "0d", want: 0},
		{name: "plain zero", value: "0", want: 0},
		{name: "hours", value: "72h", want: 72 * time.Hour},
		{name: "surrounding spaces", value: " 3d ", want: 3 * 24 * time.Hour},
		{name: "negative days", value: "-1d", wantErr: ErrInvalidMinAge},
		{name: "negative duration", value: "-5h", wantErr: ErrInvalidMinAge},
		{name: "not a number", value: "xd", wantErr: ErrInvalidMinAge},
		{name: "too many days", value: "99999d", wantErr: ErrInvalidMinAge},
		{name: "maximum days", value: "36500d", want: 36500 * 24 * time.Hour},
		{name: "one day over the maximum", value: "36501d", wantErr: ErrInvalidMinAge},
		{name: "empty", value: "", wantErr: ErrInvalidMinAge},
		{name: "garbage", value: "soon", wantErr: ErrInvalidMinAge},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			got, err := parseMinAge(tt.value)
			if tt.wantErr != nil {
				if !errors.Is(err, tt.wantErr) {
					t.Fatalf("parseMinAge(%q) error = %v, want %v", tt.value, err, tt.wantErr)
				}
				return
			}
			if err != nil {
				t.Fatalf("parseMinAge(%q) unexpected error: %v", tt.value, err)
			}
			if got != tt.want {
				t.Fatalf("parseMinAge(%q) = %v, want %v", tt.value, got, tt.want)
			}
		})
	}
}

func TestDefaultTimeout(t *testing.T) {
	t.Parallel()

	for _, f := range newApp(io.Discard, io.Discard, deps{}).Flags {
		if df, ok := f.(*cli.DurationFlag); ok && df.Name == "timeout" {
			if df.Value != 30*time.Minute {
				t.Fatalf("timeout default = %v, want %v", df.Value, 30*time.Minute)
			}
			return
		}
	}
	t.Fatal("timeout flag not found")
}

func TestCreateRunContext(t *testing.T) {
	t.Parallel()

	tests := []struct {
		name         string
		timeout      time.Duration
		wantDeadline bool
	}{
		{name: "zero disables the timeout", timeout: 0},
		{name: "negative disables the timeout", timeout: -time.Second},
		{name: "positive sets a deadline", timeout: time.Hour, wantDeadline: true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			ctx, cancel := createRunContext(context.Background(), tt.timeout)
			defer cancel()
			if _, ok := ctx.Deadline(); ok != tt.wantDeadline {
				t.Fatalf("createRunContext(%v) has deadline = %v, want %v", tt.timeout, ok, tt.wantDeadline)
			}
			if err := ctx.Err(); err != nil {
				t.Fatalf("createRunContext(%v) context already done: %v", tt.timeout, err)
			}
		})
	}
}

func TestPrintSummary(t *testing.T) {
	t.Parallel()

	tests := []struct {
		name string
		sum  updater.Summary
		want string
	}{
		{name: "empty", sum: updater.Summary{}, want: "\n📊 Update Summary\n  Total modules scanned: 0\n  Modules updated: 0\n  Modules failed: 0\n"},
		{
			name: "updated only",
			sum:  updater.Summary{Total: 2, Updated: []string{"a"}},
			want: "\n📊 Update Summary\n  Total modules scanned: 2\n  Modules updated: 1\n  Modules failed: 0\n\n✅ Updated modules:\n  - a\n",
		},
		{
			name: "failed only",
			sum:  updater.Summary{Total: 1, Failed: []string{"b"}},
			want: "\n📊 Update Summary\n  Total modules scanned: 1\n  Modules updated: 0\n  Modules failed: 1\n\n❌ Failed to update modules:\n  - b\n",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			var out strings.Builder
			printSummary(&out, &tt.sum)
			if out.String() != tt.want {
				t.Fatalf("printSummary() = %q, want %q", out.String(), tt.want)
			}
		})
	}
}
