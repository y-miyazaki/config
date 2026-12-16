package updater

import (
	"bytes"
	"context"
	"errors"
	"io"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func discardLogger() *slog.Logger { return slog.New(slog.NewTextHandler(io.Discard, nil)) }

func TestUpdaterApplyReportsProgress(t *testing.T) {
	t.Parallel()

	const otherSource = "acme/net/aws"
	dir := writeProject(t, map[string]string{
		rootFile: vpcModule + strings.ReplaceAll(vpcModule, vpcSource, otherSource),
	})
	resolver := &fakeResolver{versions: map[string]string{vpcSource: "2.0.0", otherSource: "2.0.0"}}
	var out bytes.Buffer
	u := New(Options{Dir: dir, Env: "dev", NoPlan: true}, resolver, &fakeRunner{}, discardLogger(), &out)
	if _, err := u.Run(context.Background()); err != nil {
		t.Fatalf("Run() unexpected error: %v", err)
	}
	for _, want := range []string{"[1/2] Processing module: " + otherSource, "[2/2] Processing module: " + vpcSource} {
		if !strings.Contains(out.String(), want) {
			t.Errorf("Run() output missing %q\n%s", want, out.String())
		}
	}
}

func TestUpdaterApplyOneModuleNoLongerInFile(t *testing.T) {
	t.Parallel()

	const content = "# nothing here\n"
	dir := writeProject(t, map[string]string{rootFile: content})
	file := filepath.Join(dir, rootFile)
	u := New(Options{Dir: dir, Env: "dev", NoPlan: true}, &fakeResolver{}, &fakeRunner{}, discardLogger(), io.Discard)
	if err := u.setupBackupDir(); err != nil {
		t.Fatalf("setup: %v", err)
	}
	err := u.applyOne(context.Background(), vpcSource, &pendingModule{latest: "2.0.0", current: "1.0.0", files: []string{file}})
	if !errors.Is(err, ErrNoModuleMatched) {
		t.Fatalf("applyOne() error = %v, want %v", err, ErrNoModuleMatched)
	}
	if got := readFile(t, file); got != content {
		t.Fatalf("file after failed applyOne = %q, want %q", got, content)
	}
}

func TestUpdaterBackupNumbersFilesSequentially(t *testing.T) {
	t.Parallel()

	dir := writeProject(t, map[string]string{rootFile: vpcModule})
	file := filepath.Join(dir, rootFile)
	u := New(Options{Dir: dir, Env: "dev"}, &fakeResolver{}, &fakeRunner{}, discardLogger(), io.Discard)
	if err := u.setupBackupDir(); err != nil {
		t.Fatalf("setup: %v", err)
	}
	for _, want := range []string{"001_main.tf.bak", "002_main.tf.bak"} {
		got, err := u.backup(file)
		if err != nil {
			t.Fatalf("backup() unexpected error: %v", err)
		}
		if filepath.Base(got) != want {
			t.Fatalf("backup() = %q, want base name %q", got, want)
		}
		if content := readFile(t, got); content != vpcModule {
			t.Fatalf("backup content = %q, want %q", content, vpcModule)
		}
	}
}

func TestUpdaterBackupLockFiles(t *testing.T) {
	t.Parallel()

	const lock = "# lock\n"
	dir := writeProject(t, map[string]string{rootFile: vpcModule, lockFileName: lock})
	file := filepath.Join(dir, rootFile)
	u := New(Options{Dir: dir, Env: "dev"}, &fakeResolver{}, &fakeRunner{}, discardLogger(), io.Discard)
	if err := u.setupBackupDir(); err != nil {
		t.Fatalf("setup: %v", err)
	}
	backups := make(map[string]string)
	if err := u.backupLockFiles([]string{file}, backups); err != nil {
		t.Fatalf("backupLockFiles() unexpected error: %v", err)
	}
	got := backups[filepath.Join(dir, lockFileName)]
	if got == noBackup {
		t.Fatalf("backupLockFiles() recorded no backup for an existing lock file: %v", backups)
	}
	if content := readFile(t, got); content != lock {
		t.Fatalf("lock backup content = %q, want %q", content, lock)
	}
}

func TestUpdaterCleanupBackupRoot(t *testing.T) {
	t.Parallel()

	tests := []struct {
		name         string
		otherRestore bool
		wantKept     bool
	}{
		{name: "empty backup root is removed silently"},
		{name: "backup root with an earlier restore point is kept and logged", otherRestore: true, wantKept: true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			dir := t.TempDir()
			var logs bytes.Buffer
			logger := slog.New(slog.NewTextHandler(&logs, &slog.HandlerOptions{Level: slog.LevelDebug}))
			u := New(Options{Dir: dir, Env: "dev"}, &fakeResolver{}, &fakeRunner{}, logger, io.Discard)
			if err := u.setupBackupDir(); err != nil {
				t.Fatalf("setup: %v", err)
			}
			root := filepath.Dir(u.backupDir)
			if tt.otherRestore {
				if err := os.Mkdir(filepath.Join(root, "older"), 0o750); err != nil {
					t.Fatalf("setup: %v", err)
				}
			}
			logs.Reset()
			u.cleanup()
			if _, err := os.Stat(u.backupDir); !errors.Is(err, os.ErrNotExist) {
				t.Errorf("backup dir still exists after cleanup: %v", err)
			}
			if got := strings.Contains(logs.String(), "Backup root kept"); got != tt.wantKept {
				t.Errorf("cleanup() logged \"Backup root kept\" = %v, want %v\n%s", got, tt.wantKept, logs.String())
			}
			_, err := os.Stat(root)
			if gotKept := err == nil; gotKept != tt.wantKept {
				t.Errorf("backup root kept = %v, want %v", gotKept, tt.wantKept)
			}
		})
	}
}

func TestUpdaterTerraformFilesSkipsOtherEntries(t *testing.T) {
	t.Parallel()

	tests := []struct {
		name      string
		recursive bool
		want      []string
	}{
		{name: "flat", want: []string{"main.tf"}},
		{name: "recursive", recursive: true, want: []string{"main.tf", filepath.Join("sub", "x.tf")}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			dir := writeProject(t, map[string]string{
				"main.tf":                     vpcModule,
				"notes.txt":                   "x",
				"dir.tf/inner.txt":            "x",
				"sub/x.tf":                    vpcModule,
				"sub/readme.md":               "x",
				".terraform/mod/hidden.tf":    vpcModule,
				".terraform/mod/also-skip.md": "x",
			})
			u := New(Options{Dir: dir, Env: "dev", Recursive: tt.recursive}, &fakeResolver{}, &fakeRunner{}, discardLogger(), io.Discard)
			files, err := u.terraformFiles()
			if err != nil {
				t.Fatalf("terraformFiles() unexpected error: %v", err)
			}
			got := make([]string, 0, len(files))
			for _, f := range files {
				rel, relErr := filepath.Rel(dir, f)
				if relErr != nil {
					t.Fatalf("Rel() unexpected error: %v", relErr)
				}
				got = append(got, rel)
			}
			if len(got) != len(tt.want) {
				t.Fatalf("terraformFiles() = %v, want %v", got, tt.want)
			}
			for _, w := range tt.want {
				found := false
				for _, g := range got {
					found = found || g == w
				}
				if !found {
					t.Fatalf("terraformFiles() = %v, want %v", got, tt.want)
				}
			}
		})
	}
}
