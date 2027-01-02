# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

[Full diff](https://github.com/y-miyazaki/config/compare/ca4de6c3dfd808a603dd09d3cf2881b8bf9f335a...0ab4f003e9311234773ed38d801b9143bbf99afb)

### Added

- (scripts) add Go release script and ECS log retention ([9215474](https://github.com/y-miyazaki/config/commit/921547453773e7ae5358d9a75fdf267888f365ac))
- (loop) keep the loop state on the loop-state branch ([7cee9c3](https://github.com/y-miyazaki/config/commit/7cee9c3852e9ce0711e065f9b556ac3ce90c6791))

### Fixed

- (scripts) report a missing release tag ([2b9c6ab](https://github.com/y-miyazaki/config/commit/2b9c6ab3ea0441dce117df570647fe1b6260ab0b))

### Changed

- (scripts) state that config-only paths are not in distributed copies ([bf847f4](https://github.com/y-miyazaki/config/commit/bf847f457fd9a6a4d7022aa10e7e144bbc921bf3))
- add Terraform CD guard and Slack notification inputs ([1b7ba55](https://github.com/y-miyazaki/config/commit/1b7ba55204bb076e5f2baeb7ef0958385b392409))
- update shared settings ([2e90af7](https://github.com/y-miyazaki/config/commit/2e90af7fae77c3e080d438982e25a6d83a480c84))
- fix drift in loop state branch descriptions, add setup and layout notes ([fff007e](https://github.com/y-miyazaki/config/commit/fff007e89f45fa75a8230e3544deda1945cedbfb))
- loop-automated update (attempt 1) (#1761) ([6ba972f](https://github.com/y-miyazaki/config/commit/6ba972fe8c2424c068e35842f9471e54041a925c))
- (renovate) remove platformAutomerge configuration ([59565f0](https://github.com/y-miyazaki/config/commit/59565f0c285dc7803921f3864bb797b8c18ddc68))
- update AI agent configuration permissions for additional commands ([d5e1870](https://github.com/y-miyazaki/config/commit/d5e1870e6564802d15a11cc26b90d963108bc007))
- (ci) update apm version and lockfile ([d088218](https://github.com/y-miyazaki/config/commit/d088218832338902046bbd48f2b0db9d4562af66))
- update agent checker models to claude-opus-5 and fix YAML formatting ([92589d3](https://github.com/y-miyazaki/config/commit/92589d39d238f73a663deb358a2ac74ceaeb5a51))
- (ci) update apm lockfile ([ffa4659](https://github.com/y-miyazaki/config/commit/ffa4659a65e93a9b1bd625a52414424b17f29107))
- (ci) update mise lockfile ([a9036e1](https://github.com/y-miyazaki/config/commit/a9036e14c7a82fb891fa7b71942c9d263e44511a))

#### Dependencies

- (github-actions-tool-version) Update dependency pnpm to v12.31.0 (#1767) ([25bb700](https://github.com/y-miyazaki/config/commit/25bb70043f8c6cdf9123cf5248083e3b7d14bff1))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.51.3 (#1766) ([0913e88](https://github.com/y-miyazaki/config/commit/0913e88c548c912868cd6e26b21a40eb5bc601c5))
- (github-actions-tool-version) Update dependency renovate to v45.51.3 (#1765) ([53fa59c](https://github.com/y-miyazaki/config/commit/53fa59ce40ecb7141f42fe7f1c912eef6335497a))
- (github-actions-tool-version) Update mise to v2026.12.17 (#1763) ([359ca81](https://github.com/y-miyazaki/config/commit/359ca81a352f2c26306b04baa7747358c6267660))
- (go) Update module github.com/urfave/cli/v3 to v3.16.3 (#1764) ([9209c9c](https://github.com/y-miyazaki/config/commit/9209c9c044081102ba8e31485aafef6382a93e1e))
- (github-actions-tool-version) Update gremlins to v0.10.2 (#1760) ([7b74773](https://github.com/y-miyazaki/config/commit/7b74773da046b68fc51913e1b924afe6fc4dd216))
- (apm-mcp) Update dependency mcp-proxy to v0.15.4 (#1762) ([93788e0](https://github.com/y-miyazaki/config/commit/93788e0eaef7a76ba54648fa3535adc1a1a752b0))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.51.1 (#1759) ([3099eee](https://github.com/y-miyazaki/config/commit/3099eeea0c07174369e6af2fd9c438e03efed2c3))
- (github-actions-tool-version) Update dependency renovate to v45.51.1 (#1758) ([dcae422](https://github.com/y-miyazaki/config/commit/dcae4226dcf90df510710f987d8c4c950707ed9b))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.3 (#1669) ([b649738](https://github.com/y-miyazaki/config/commit/b6497380180b881c924503dc15dacad3591c08d2))
- (github-actions-tool-version) Update mise to v2026.12.11 (#1668) ([34e4561](https://github.com/y-miyazaki/config/commit/34e456102b01e46cc9e954cf349f058a888fca52))
- (ruff) Update ruff to v0.17.8 (#1666) ([4bc100f](https://github.com/y-miyazaki/config/commit/4bc100f4019ebc196cfe9f9795b0fecfcb6fa0c1))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.39.2 (#1665) ([94a331b](https://github.com/y-miyazaki/config/commit/94a331b016aaec86ff289f787d26fc0f3c7fb629))
- (mise) Update dependency aqua to v2.66.2 (#1664) ([fb1aaf1](https://github.com/y-miyazaki/config/commit/fb1aaf11eff44785fcff9778d8df4a00428e1c1f))
- (github-actions-official) Update actions/upload-pages-artifact action to v5.0.1 (#1663) ([7517682](https://github.com/y-miyazaki/config/commit/751768241bd8a089a23c221d0a8fbc6313ea5065))
- (mise) Update module go:github.com/go-gremlins/gremlins/cmd/gremlins to v0.9.2 (#1657) ([942a178](https://github.com/y-miyazaki/config/commit/942a178aff977abc47e5ff7947e7eec5bc39a2a2))
- (mise) Update dependency aqua:cli/cli to v2.108.0 (#1660) ([6b5610c](https://github.com/y-miyazaki/config/commit/6b5610c2d2de166c76c8b1d0aa4f08972a578fa4))
- (mise) Update dependency pnpm to v12.30.1 (#1662) ([3fa2f86](https://github.com/y-miyazaki/config/commit/3fa2f863d2b7ab7cbde1ad511180aaf0c5eb51c5))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.14 (#1661) ([df77bc4](https://github.com/y-miyazaki/config/commit/df77bc4ae98f43cf77c2ea135d5943f79b0c27c9))
- (uv) Update uv to v0.13.17 (#1659) ([18aa26b](https://github.com/y-miyazaki/config/commit/18aa26b44429060d489d70006ea2019425d4f019))
- (pre-commit-config-tool-version) Update dependency sqlfluff/sqlfluff to v4.6.1 (#1658) ([a12714e](https://github.com/y-miyazaki/config/commit/a12714e4eb79c4c71b9ddbeeb37b387062b186af))

## [1.12.38] - 2026-12-31

### Added

- (loop) take trusted code from the default branch, not state_branch ([73f5f38](https://github.com/y-miyazaki/config/commit/73f5f38e49335edd423ce0d1be74646c20fb9eed))
- (loop) set the daily cost caps on the callers ([7e8acc0](https://github.com/y-miyazaki/config/commit/7e8acc06dfc13aced29222a664f9ec288dee01d3))

### Changed

- align pins to v1.12.38 (914aa2d) ([d70553a](https://github.com/y-miyazaki/config/commit/d70553a05cfbe814b7fd312bb661f9a0253397fd))
- finalize all pins v1.12.38 (3b7303f) ([914aa2d](https://github.com/y-miyazaki/config/commit/914aa2d19c9514891d705d28ce38da74db1a1f58))
- pin all to release v1.12.38 (9beeb5b) ([3b7303f](https://github.com/y-miyazaki/config/commit/3b7303f384b7fe6ff383a4aafad19915abc0d63a))
- pin all to v1.12.38 (73f5f38) ([9beeb5b](https://github.com/y-miyazaki/config/commit/9beeb5b894350dffd4d445300974241767d7a440))

## [1.12.37] - 2026-12-31

### Added

- **BREAKING:** (loop) take the daily caps from caller inputs ([e51b7a9](https://github.com/y-miyazaki/config/commit/e51b7a9f4497ead4d4710c58aee77848c2ff85c2))
- (skills) check workflow runs in github-renovate-merge ([76e63f7](https://github.com/y-miyazaki/config/commit/76e63f7134fe48e5a7dc7248fcdb6ad44ac145ec))

### Fixed

- suggest apm install --no-frozen when the frozen install fails ([97851cd](https://github.com/y-miyazaki/config/commit/97851cded5876a22206e4ff10ef371d67aaf79f5))

### Changed

- align pins to v1.12.37 (b9e8670) ([d1a2155](https://github.com/y-miyazaki/config/commit/d1a21555565d81fc6f785b35f17e73b6248e74e3))
- finalize all pins v1.12.37 (d4c9113) ([b9e8670](https://github.com/y-miyazaki/config/commit/b9e86706accaa6414587e1a71730c4f8fbb18910))
- pin all to release v1.12.37 (f811a34) ([d4c9113](https://github.com/y-miyazaki/config/commit/d4c911350d2e14096432c8f3e0d52d1aa1278002))
- pin all to v1.12.37 (e51b7a9) ([f811a34](https://github.com/y-miyazaki/config/commit/f811a34d51a47639c41111089978dc06dadf1609))
- save the cloud environment setup and track its mise version with Renovate ([88e8e91](https://github.com/y-miyazaki/config/commit/88e8e91a836f23a72da0db0b5d538561744e1823))
- (github-renovate-merge) sync lock file and installed skill copies ([c20a952](https://github.com/y-miyazaki/config/commit/c20a952fbf14e2564e2f8995568281fb73a8ac57))
- fix drift in default agent edit denylist description ([895dfe8](https://github.com/y-miyazaki/config/commit/895dfe8569480ce924841098c944563889d28642))

#### Dependencies

- (apm) Update apm to v1.0.1 (#1743) ([4012f09](https://github.com/y-miyazaki/config/commit/4012f0948fc028d7aeb64d9b746284580f4d6c71))
- (deps) update dependency org.postgresql:postgresql to v42.7.15 (#1756) ([63e530a](https://github.com/y-miyazaki/config/commit/63e530a4b87c96d355ff0857d94480b4775a8bc0))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.50.1 (#1757) ([febb777](https://github.com/y-miyazaki/config/commit/febb7778f793f83dcabd46e067f1f1fa1bf50692))
- (github-actions-tool-version) Update claude-code to v2.1.358 (#1754) ([bfe3bf0](https://github.com/y-miyazaki/config/commit/bfe3bf05a84b4fbb66cd6ce573801f78cdb7e666))
- (deps) update dependency org.postgresql:postgresql to v42.7.12 [security] (#1725) ([04cb4c8](https://github.com/y-miyazaki/config/commit/04cb4c88cd9b029aa689fb586c9aba79272146e4))
- (github-actions-tool-version) Update dependency renovate to v45.50.1 (#1755) ([7fbc171](https://github.com/y-miyazaki/config/commit/7fbc171827fa7aec860f479ebf4f79ff6a1a273a))
- (github-actions) Update jdx/mise-action action to v5.7.0 (#1751) ([778967f](https://github.com/y-miyazaki/config/commit/778967f42beeb719c772c0e4d286714a6edcea65))
- (github-actions-tool-version) Update dependency renovate to v45.50.0 (#1750) ([1cb7ff6](https://github.com/y-miyazaki/config/commit/1cb7ff6f2926fd58a87ebd0c90ddf2756c4c38eb))
- (github-actions) Update codecov/codecov-action action to v7.2.0 (#1747) ([967e0c2](https://github.com/y-miyazaki/config/commit/967e0c2f4b0dd83796a5950725d544fa18ef160e))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.50.0 (#1753) ([b02c879](https://github.com/y-miyazaki/config/commit/b02c87987abd5086e379e02f014763833e3b101d))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.49.13 (#1749) ([4bab347](https://github.com/y-miyazaki/config/commit/4bab347d4043e4a9428a572190a64fe99d29ae8d))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.49.12 (#1746) ([e4fa76b](https://github.com/y-miyazaki/config/commit/e4fa76b6746ed08712059846e6b7841a49f29e48))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.8 (#1748) ([f31562b](https://github.com/y-miyazaki/config/commit/f31562b0a3ee67c1901c854a2af3da8cf2c3faf3))
- (github-actions-tool-version) Update dependency renovate to v45.49.13 (#1744) ([27f7070](https://github.com/y-miyazaki/config/commit/27f70703ac626fd6e10c977319ec55e463736c7b))
- (github-actions-tool-version) Update mise to v2026.12.16 (#1745) ([ea71d84](https://github.com/y-miyazaki/config/commit/ea71d840092e59e57e17a7b173d29643f51f235f))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.49.6 (#1742) ([e1f59aa](https://github.com/y-miyazaki/config/commit/e1f59aa75f04379762372619babb9d133fe53857))
- (github-actions-tool-version) Update dependency renovate to v45.49.6 (#1741) ([c36cd61](https://github.com/y-miyazaki/config/commit/c36cd6126d5ede932a644afa71cdb4c52c739f3f))
- (deps) update dependency com.amazon.redshift:redshift-jdbc42 to v2.3.1 (#1739) ([6ec3d5e](https://github.com/y-miyazaki/config/commit/6ec3d5ec68419473e7f53df5c5cf937bbdfa9c4e))
- (deps) update dependency com.mysql:mysql-connector-j to v26 (#1734) ([247ed45](https://github.com/y-miyazaki/config/commit/247ed450f43f59582d16f433d6dbe19285a3829f))

## [1.12.36] - 2026-12-30

### Added

- (ci) add automated checksum updater for SchemaSpy JARs on Renovate branches ([fa45831](https://github.com/y-miyazaki/config/commit/fa4583192e2a3327802d83d5f1b90d371ea58099))
- (loop) add case-insensitive path matching and expand denylists for devcontainer and mise configs ([58f3494](https://github.com/y-miyazaki/config/commit/58f3494fd48811cc3a3dadd7e00f44cfe5678a64))

### Fixed

- (ci) update SchemaSpy JAR checksums on security update branches ([1df04c5](https://github.com/y-miyazaki/config/commit/1df04c5c92328e364fe3bd8d9554361a7690812e))

### Changed

- align pins to v1.12.36 (2adf40e) ([2497c60](https://github.com/y-miyazaki/config/commit/2497c604ea4acc02b78290ca44173eafbe7b37fd))
- finalize all pins v1.12.36 (a8a1c32) ([2adf40e](https://github.com/y-miyazaki/config/commit/2adf40e618adf15f58f5b8596a2b5126dccdf699))
- pin all to release v1.12.36 (58c8c0b) ([a8a1c32](https://github.com/y-miyazaki/config/commit/a8a1c32be23333becb36b812e774325d0caee892))
- pin all to v1.12.36 (40577e2) ([58c8c0b](https://github.com/y-miyazaki/config/commit/58c8c0b063d6877b8f174f7bbaf0cae91676ab3d))
- (go-mutation) use --threshold-mutant-coverage ([40577e2](https://github.com/y-miyazaki/config/commit/40577e2c423872cfeae6a163935636d450ed7622))
- (renovate) use Google's Maven Central mirror for SchemaSpy JARs ([349bd12](https://github.com/y-miyazaki/config/commit/349bd125d242a2154d9aeb805872abbb384e2740))
- fix drift in loop token resolution fallback ([54967d9](https://github.com/y-miyazaki/config/commit/54967d9dd9bb869f70df380d4f20fe71f4466684))

#### Dependencies

- (github-actions-tool-version) Update gremlins to v0.10.1 (#1733) ([170d2d1](https://github.com/y-miyazaki/config/commit/170d2d1a7e8625a91f43937d20c27f3eb6f39ad3))
- (mise) Update dependency aqua:aws/aws-sam-cli to v1.176.0 (#1738) ([84ee58d](https://github.com/y-miyazaki/config/commit/84ee58d7016d6eb33a3b213997026542b4e27b52))
- (deps) update dependency com.amazon.redshift:redshift-jdbc42 to v2.2.2 [security] (#1728) ([16c9908](https://github.com/y-miyazaki/config/commit/16c990855d15872efdc239f02e5b32d045ef0f36))
- (deps) update schemaspy-jars (#1729) ([24a7c98](https://github.com/y-miyazaki/config/commit/24a7c9865b446c6ea36dc33cbbe8313035c36f19))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.49.5 (#1737) ([6ee9d6f](https://github.com/y-miyazaki/config/commit/6ee9d6fb12843f5e7815cba3bc775278758778f4))
- (github-actions-tool-version) Update dependency renovate to v45.49.5 (#1736) ([e074c1d](https://github.com/y-miyazaki/config/commit/e074c1d1cad064696ee3390eb351c5cbfeadac44))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.49.4 (#1721) ([d747281](https://github.com/y-miyazaki/config/commit/d747281dd1cb29b3fd8bc4a72b5ea001b894596d))
- (github-actions-tool-version) Update dependency renovate to v45.49.4 (#1716) ([6efd491](https://github.com/y-miyazaki/config/commit/6efd491dbc77e1ef75495f0f1886be2eb86b916b))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.7 (#1727) ([6884ce7](https://github.com/y-miyazaki/config/commit/6884ce701167411d5ce45f490f62b32d1f6e4b7c))
- (goreleaser) Update goreleaser to v2.20.7 (#1732) ([11262d6](https://github.com/y-miyazaki/config/commit/11262d67bbf9283d75976d543e7b0fd493ae89a7))
- (go) Update module github.com/urfave/cli/v3 to v3.16.2 (#1726) ([8efd04b](https://github.com/y-miyazaki/config/commit/8efd04b72b0a6f03c843b584f709516a82950cc2))
- (github-actions-tool-version) Update mise to v2026.12.15 (#1731) ([5de3a32](https://github.com/y-miyazaki/config/commit/5de3a32745a581ca137c970b528a92ec75b6a79d))
- (aqua) Update aqua to v2.66.7 (#1730) ([30327fa](https://github.com/y-miyazaki/config/commit/30327fada4114a2a2546abc064b1dfa35e3e39dc))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.19 (#1723) ([6989031](https://github.com/y-miyazaki/config/commit/69890319bd603b94bf3607176a3c771473fffd6e))

## [1.12.35] - 2026-12-29

### Fixed

- コード一括見直しで見つけた不具合と記載のずれを修正 (#1722) ([66a64cd](https://github.com/y-miyazaki/config/commit/66a64cd62431d623d03498b39f5cb84a79e14b25))

### Changed

- align pins to v1.12.35 (bf697a3) ([0145001](https://github.com/y-miyazaki/config/commit/0145001e98fcf76bf3d5f5335af0c58d510f82d5))
- finalize all pins v1.12.35 (5d39b54) ([bf697a3](https://github.com/y-miyazaki/config/commit/bf697a3864dbb3abad6e060b60a351d9709e79a8))
- pin all to release v1.12.35 (e42877a) ([5d39b54](https://github.com/y-miyazaki/config/commit/5d39b54dd1d2ff6fdcad376f1fbef358bc6bc7c9))
- pin all to v1.12.35 (aa221d9) ([e42877a](https://github.com/y-miyazaki/config/commit/e42877a5a0251a07d37279149fc15111b73af5e8))
- (aws-terraform) include builds directory in plan artifact and restore before apply ([aa221d9](https://github.com/y-miyazaki/config/commit/aa221d9dd13a5dc03c97c79c158a463b6342ccd9))
- fix drift in renovate, specification and loop engineering docs ([7693d3b](https://github.com/y-miyazaki/config/commit/7693d3ba8a67a9a0ef90160cc08c9b5eb098f428))
- (github-renovate-merge) update lock file and skill references after dependency dashboard removal ([a1dd6aa](https://github.com/y-miyazaki/config/commit/a1dd6aa46e5a7045171a4b266fb70a44734224d8))
- (github-renovate-merge) remove dependency dashboard interaction instructions ([81727f9](https://github.com/y-miyazaki/config/commit/81727f94fe59b9e214d408d9559dd03453eee9c8))
- (github-renovate-merge) instruct reading public upstream sources as web pages ([2617eb9](https://github.com/y-miyazaki/config/commit/2617eb92b1098824a8eb21773a2991eb81f27cd8))

#### Dependencies

- (deps) configure concurrent and hourly limits in renovate config ([8e7844d](https://github.com/y-miyazaki/config/commit/8e7844d36b73df34dce7e6d06216a187b6264e4c))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.47.4 (#1720) ([2d3ba20](https://github.com/y-miyazaki/config/commit/2d3ba2098adcc168383d3e54468c47c2e6505bce))

## [1.12.34] - 2026-12-29

### Added

- (skills) merge through a gated script in github-renovate-merge ([8eb9b8f](https://github.com/y-miyazaki/config/commit/8eb9b8f5c4b6a89fe2607e5805386a04c82bd021))
- (skills) add github-renovate-merge skill (#1705) ([ee67d49](https://github.com/y-miyazaki/config/commit/ee67d490599644d9162d0b2a7fa78410c0e76af8))
- (skills) update github skills, agent library loaders, and documentation ([f567010](https://github.com/y-miyazaki/config/commit/f567010566eb34bcdd9f0bd1740ef0832e10f1e8))
- add MAX_BUDGET_USD support and update Claude model to sonnet-5-6 across evaluation configs ([debd272](https://github.com/y-miyazaki/config/commit/debd2729cfb6782b30835516369962555742d623))

### Fixed

- (ci-nodejs) install corepack when Node.js does not bundle it (#1717) ([89e8445](https://github.com/y-miyazaki/config/commit/89e8445bc652cafaddfed9ceb8d3e6d83a54bb22))
- (skills) define unknown mergeability and late PRs in github-renovate-merge ([6f5cd3b](https://github.com/y-miyazaki/config/commit/6f5cd3b367b9de68e0e76263608b2ae733e3b58b))
- (skills) close remaining decision gaps in github-renovate-merge ([224be8d](https://github.com/y-miyazaki/config/commit/224be8df85010e7c5c7e58148e146c5c588ae27c))
- (skills) resolve hold and rebase ambiguities in github-renovate-merge (#1710) ([c9bd9da](https://github.com/y-miyazaki/config/commit/c9bd9da40d7a8e3298ab0d496c53e9167c75560e))

### Changed

- align pins to v1.12.34 (2b8fd87) ([7d4fe56](https://github.com/y-miyazaki/config/commit/7d4fe56cc5318613e555111142da2d471d141565))
- finalize all pins v1.12.34 (b804ed0) ([2b8fd87](https://github.com/y-miyazaki/config/commit/2b8fd876031b41e9de7ff80cb861dfe33eb25a1b))
- pin all to release v1.12.34 (47b775a) ([b804ed0](https://github.com/y-miyazaki/config/commit/b804ed06cf00c3edec15c4e8e74e35c3d5cdcd99))
- pin all to v1.12.34 (69c66a7) ([47b775a](https://github.com/y-miyazaki/config/commit/47b775aa330e4d9bbdd9937f8d491d6ab827663b))
- (ci) use pnpm instead of npm global installs and Corepack (#1719) ([53078f2](https://github.com/y-miyazaki/config/commit/53078f25f63945fb0d5ea0a1c06002c27c85dfb2))
- (apm) sync github-renovate-merge ([0003b95](https://github.com/y-miyazaki/config/commit/0003b957d505752336b023b912a1f0a243d817af))
- (apm) sync github-renovate-merge ([10645f3](https://github.com/y-miyazaki/config/commit/10645f31ec133381f21e9b7df1f7855f0f704ef0))
- loop-automated update (attempt 1) (#1711) ([ea6dd27](https://github.com/y-miyazaki/config/commit/ea6dd278588798f856f91cc839c60fe32bcac42f))
- (apm) sync github-renovate-merge ([f257710](https://github.com/y-miyazaki/config/commit/f257710fefd7dfbed5251a7753f97b33d5fd56ca))
- (tech-debt) technical debt report (loop-tech-debt) (#1702) ([2655689](https://github.com/y-miyazaki/config/commit/2655689419b8c2392ba1e3d6000fd2c5082215ea))
- (docs-updater) automated documentation update (loop-docs-updater) (#1704) ([80a9785](https://github.com/y-miyazaki/config/commit/80a978512eb8e0d555d46523fffddd1de55267ba))
- loop-automated update (attempt 1) (#1707) ([b2174f5](https://github.com/y-miyazaki/config/commit/b2174f5a23d5b3bc861607bb39a30f6b4d83b13b))
- update dependency pins, renovate config, and loop caller CLI versions ([1dcf63d](https://github.com/y-miyazaki/config/commit/1dcf63db475246cb54a74e19d0529ba75b29cabc))
- add on-ci-python to loop-ci-sweeper triggers in design doc ([b29bc8f](https://github.com/y-miyazaki/config/commit/b29bc8f7e5d81ff5ce64b1717ddff4fc6c52adf3))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.47.3 (#1718) ([a5f869a](https://github.com/y-miyazaki/config/commit/a5f869a8f8a87e5b08eb5aaa588ef166ccf8ba48))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.6 (#1715) ([be49698](https://github.com/y-miyazaki/config/commit/be4969846e8a09b7b36d7a9091d95a3bbc3d2966))
- (go) Update module github.com/urfave/cli/v3 to v3.16.1 (#1714) ([c77b9b8](https://github.com/y-miyazaki/config/commit/c77b9b85b555c8017ceb96fb96d5a337b75bf9e5))
- (apm-mcp) Update dependency mcp-proxy to v0.15.3 (#1713) ([e814be1](https://github.com/y-miyazaki/config/commit/e814be12878f62e29d45695412e16a72f75084ad))
- (github-actions-tool-version) Update dependency renovate to v45.45.3 (#1712) ([c20d50b](https://github.com/y-miyazaki/config/commit/c20d50ba28694f879e1787daa9d1211e673b1d86))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.45.3 (#1709) ([e1353a3](https://github.com/y-miyazaki/config/commit/e1353a32cc4fb164681c31ab2ec65d58ad932e81))
- (github-actions-tool-version) Update dependency renovate to v45.45.2 (#1708) ([d7d16c9](https://github.com/y-miyazaki/config/commit/d7d16c9202956ac299070eb94991887ef35a52ed))
- (github-actions-tool-version) Update dependency renovate to v45.45.0 (#1706) ([4d514ad](https://github.com/y-miyazaki/config/commit/4d514ad42d15f71bf4bcde94c52b5a2168c4a1ee))
- (mise) Update dependency python to v3.14.11 (#1703) ([44e0b7b](https://github.com/y-miyazaki/config/commit/44e0b7bf75d70a1b00c077010ded16a39b607aac))
- (deps) update pinned VS Code extensions (openvsx) (#1698) ([16ae25d](https://github.com/y-miyazaki/config/commit/16ae25d933dbc2f8a1653d405f0fe3ecb41ac76f))
- (deps) update pinned VS Code extensions (marketplace) (#1697) ([ba3e756](https://github.com/y-miyazaki/config/commit/ba3e75640bb11d0116309166d46e294f8492b37b))
- (mise) Update dependency aqua:go-swagger/go-swagger to v0.38.0 (#1695) ([8ee8a9e](https://github.com/y-miyazaki/config/commit/8ee8a9edd855cf19f97b4261c795da3f260b17f2))
- (deps) update pinned Claude Code plugin marketplaces (#1699) ([400ff6e](https://github.com/y-miyazaki/config/commit/400ff6e5be94b05b7468c1dfaf528042dfa74f3a))
- (mise) Update dependency aqua:jdx/usage to v7.7.0 (#1696) ([7054377](https://github.com/y-miyazaki/config/commit/70543770dc936d9d43ed2f50a47a4f65ccfde3b7))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.44.5 (#1694) ([e1826a9](https://github.com/y-miyazaki/config/commit/e1826a9b63a142e533ff5eac8a2023ea66862c6f))
- (github-actions-tool-version) Update dependency renovate to v45.44.5 (#1693) ([c58df68](https://github.com/y-miyazaki/config/commit/c58df68707c939625a75808dbe516f8fc61150bf))
- (mise) Update dependency aqua:j178/prek to v0.6.2 (#1701) ([fa97642](https://github.com/y-miyazaki/config/commit/fa97642f35a210af28e6ff5ebe8874e82e38a26a))
- (github-actions-tool-version) Update dependency aws/session-manager-plugin to v1.2.936.0 (#1700) ([796ecc0](https://github.com/y-miyazaki/config/commit/796ecc06b82a5d46082baaeed30fe32e0080cfb6))
- (go) Update module github.com/urfave/cli/v3 to v3.16.0 (#1684) ([935e458](https://github.com/y-miyazaki/config/commit/935e45849200317b6a100fe3a72fbe950d043bd5))

## [1.12.33] - 2026-12-27

### Changed

- align pins to v1.12.33 (0ce18d6) ([4c7eb2f](https://github.com/y-miyazaki/config/commit/4c7eb2f2cb716aa1bc8d226894d55c2d5155c512))
- finalize all pins v1.12.33 (d7d2bb9) ([0ce18d6](https://github.com/y-miyazaki/config/commit/0ce18d67dc2cf592a7fd1494762c5411415b5207))
- pin all to release v1.12.33 (ae772b6) ([d7d2bb9](https://github.com/y-miyazaki/config/commit/d7d2bb919fab67273311b67adcf3d6ccb343d693))
- pin all to v1.12.33 (004cfd0) ([ae772b6](https://github.com/y-miyazaki/config/commit/ae772b6752e422bf3f21504d0544bce1403c787d))

#### Dependencies

- (github-actions) Update golangci/golangci-lint-action action to v10 (#1692) ([004cfd0](https://github.com/y-miyazaki/config/commit/004cfd0351f090caa60d58858db33d7726d361b5))
- (mise) Update dependency github:microsoft/waza to v0.42.9 (#1690) ([e17c132](https://github.com/y-miyazaki/config/commit/e17c1323895df1523f99bd74483f0fa668bdc8e1))
- (mise) Update dependency aqua to v2.66.6 (#1689) ([724c867](https://github.com/y-miyazaki/config/commit/724c8679e621be3c3d4baf924b73ed4a7f2648cb))
- (github-actions-tool-version) Update module golang.org/x/vuln to v1.11.0 (#1691) ([ad53aad](https://github.com/y-miyazaki/config/commit/ad53aad0bff8d67a08cda3527e40c3182ba924d5))

## [1.12.32] - 2026-12-27

### Fixed

- (skills) improve git file handling, validation scripts, and error management ([6bb9e31](https://github.com/y-miyazaki/config/commit/6bb9e313ab02a26f3ab3c70ed88fa6ab9adf361a))

### Changed

- align pins to v1.12.32 (8de0d2b) ([11caf7d](https://github.com/y-miyazaki/config/commit/11caf7de5f407f38a84f9b1ce57105cf731bd344))
- finalize all pins v1.12.32 (c55bb66) ([8de0d2b](https://github.com/y-miyazaki/config/commit/8de0d2b4db878797fea2aa04b2fb54892ec93d45))
- pin all to release v1.12.32 (0bffe5c) ([c55bb66](https://github.com/y-miyazaki/config/commit/c55bb66326811703f8176b6ec446ccaf5fa8e149))
- pin all to v1.12.32 (2a8128a) ([0bffe5c](https://github.com/y-miyazaki/config/commit/0bffe5cb7d44dd16a4152db8e3cd038aea98b1a6))
- (claude) remove defaultMode from settings ([f1c01fe](https://github.com/y-miyazaki/config/commit/f1c01fe028266c7740ed3fe1f09d97f59bd1a377))

#### Dependencies

- (github-actions-tool-version) Update mise to v2026.12.14 (#1688) ([2a8128a](https://github.com/y-miyazaki/config/commit/2a8128ada0d163e7e7ca34cd2ed9946129efe56f))
- (mise) Update dependency aqua:protocolbuffers/protobuf/protoc to v37.1 (#1686) ([cda1e67](https://github.com/y-miyazaki/config/commit/cda1e6776a6fc15ea57b9c40b214783db4ed719e))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.5 (#1678) ([b33ec97](https://github.com/y-miyazaki/config/commit/b33ec974f4e45313632c533d235375e0a2139bad))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.129 (#1679) ([0d74444](https://github.com/y-miyazaki/config/commit/0d74444f464b972f6a262dce51ab4ebbf2c2e5ad))
- (mise) Update dependency aqua:jdx/usage to v7.6.1 (#1680) ([bf9f1b7](https://github.com/y-miyazaki/config/commit/bf9f1b7ef132211244d155d3c22c3ab31651bd13))
- (github-actions-tool-version) Update dependency python to v3.15.3 (#1265) ([49839dc](https://github.com/y-miyazaki/config/commit/49839dc6fd80b62471370b3d6d66eb792663aeed))
- (markdownlint-cli2) Update dependency npm:markdownlint-cli2 to v0.25.0 (#1685) ([6352c44](https://github.com/y-miyazaki/config/commit/6352c44090f11170a1f4ac466c8d860f2b1c614e))
- (mise) Update module go:github.com/go-delve/delve/cmd/dlv to v1.28.0 (#1687) ([86e2401](https://github.com/y-miyazaki/config/commit/86e24018bd278a4b6944bafa9ce42d3776da0efa))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.44.2 (#1681) ([8aafff0](https://github.com/y-miyazaki/config/commit/8aafff0c468dca032c76dfc9cc6f6d2324076f4a))
- (github-actions-tool-version) Update dependency renovate to v45.44.3 (#1682) ([2c9cf93](https://github.com/y-miyazaki/config/commit/2c9cf93460aaf2695ad211f574dcd1bc034c0b33))
- (github-actions) Update actions/create-github-app-token action to v3.5.0 (#1683) ([ff7bda3](https://github.com/y-miyazaki/config/commit/ff7bda334093c52f94f952684fd31b7edc676b3f))

## [1.12.31] - 2026-12-26

### Changed

- align pins to v1.12.31 (c01560b) ([de63563](https://github.com/y-miyazaki/config/commit/de6356358082f65e5fff187534669b219e06c646))
- finalize all pins v1.12.31 (0515761) ([c01560b](https://github.com/y-miyazaki/config/commit/c01560bea16c19d884ceedad1cbda4af8576bc22))
- pin all to release v1.12.31 (4fc8255) ([0515761](https://github.com/y-miyazaki/config/commit/051576136c0aee3212088510cabc2e09ef178ec4))
- pin all to v1.12.31 (c540c04) ([4fc8255](https://github.com/y-miyazaki/config/commit/4fc82551fb3ffd811c9e9bf5c5e55a954a409bbb))
- add review instructions and guidelines for review limits and loop verification ([c540c04](https://github.com/y-miyazaki/config/commit/c540c04a69d5881dc7d896bd7f51474acb2c8499))
- loop-automated update (attempt 1) (#1673) ([e00341e](https://github.com/y-miyazaki/config/commit/e00341e7e33bb53876d712dc51b3095aae2ca7a8))

#### Dependencies

- (mise) Update dependency github:microsoft/waza to v0.42.8 (#1670) ([8cfdea2](https://github.com/y-miyazaki/config/commit/8cfdea265673e38bb7da549f41e0391f1b8637a6))
- (apm-mcp) Update dependency mcp-server-fetch to v2026.12.18 (#1676) ([b54fd2b](https://github.com/y-miyazaki/config/commit/b54fd2bb7046471db711a46de099563381095a4b))
- (github-actions-tool-version) Update mise to v2026.12.12 (#1677) ([926954f](https://github.com/y-miyazaki/config/commit/926954fff503fa3817c96932bea71e50e8480712))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.43.2 (#1667) ([5675f4e](https://github.com/y-miyazaki/config/commit/5675f4eb7353a4d7763338ae08571815a468d59c))
- (uv) Update uv to v0.14.0 (#1672) ([1b9411a](https://github.com/y-miyazaki/config/commit/1b9411a005e0dc819cf7b06360b3408ccc3f97b2))
- (mise) Update dependency aqua:air-verse/air to v1.68.0 (#1674) ([e07617a](https://github.com/y-miyazaki/config/commit/e07617a8dd1ed7029fcdfc30617a7a4088277788))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.15 (#1675) ([f9ae458](https://github.com/y-miyazaki/config/commit/f9ae4589594b5d84c6a14f32694318f0cbbdfdf1))

## [1.12.30] - 2026-12-26

### Added

- (hooks) enhance review-gate to track full diff reviews and running background tasks ([5484429](https://github.com/y-miyazaki/config/commit/54844293945d9df8157781d28402ad3e793fd450))

### Changed

- align pins to v1.12.30 (e10eb5b) ([4a3a821](https://github.com/y-miyazaki/config/commit/4a3a8210bb6f0874d6aa4fadd64eb71fe26195b5))
- finalize all pins v1.12.30 (8446be6) ([e10eb5b](https://github.com/y-miyazaki/config/commit/e10eb5b60c74a087e51459c1db2414ccd0d7c8e8))
- pin all to release v1.12.30 (ad781a4) ([8446be6](https://github.com/y-miyazaki/config/commit/8446be64b65457c3d2f87bedc778c1342799d42e))
- pin all to v1.12.30 (5484429) ([ad781a4](https://github.com/y-miyazaki/config/commit/ad781a41d01e472b6481310c21a648bac74e5fdb))

#### Dependencies

- (semgrep) Update semgrep to v1.190.0 (#1671) ([c456ef0](https://github.com/y-miyazaki/config/commit/c456ef03ba78458992c2e85ca3d3b2fce0beb8e2))

## [1.12.29] - 2026-12-24

### Added

- (ci) add Python mutation testing workflow and tools ([06a34cc](https://github.com/y-miyazaki/config/commit/06a34ccfa0294a6496891bfac0a6107d24e495b5))
- (loop) enhance error handling and validation in loop actions ([0ffeade](https://github.com/y-miyazaki/config/commit/0ffeaded1a198239f2f56803711f71778968529a))

### Changed

- align pins to v1.12.29 (04a0393) ([ee2206e](https://github.com/y-miyazaki/config/commit/ee2206e63027d6a1ec2ebb74a744ffea8b1bbf8f))
- finalize all pins v1.12.29 (e78d5ef) ([04a0393](https://github.com/y-miyazaki/config/commit/04a0393187300956755713d4723758ed1e78f3ed))
- pin all to release v1.12.29 (f08960e) ([e78d5ef](https://github.com/y-miyazaki/config/commit/e78d5efc5a365ecf40f4d8c311b8d815a73178e5))
- pin all to v1.12.29 (e1d1cab) ([f08960e](https://github.com/y-miyazaki/config/commit/f08960e454b1de5de0c4ea0334bd7aff391adcac))
- (agents) require "Remaining" section in completion state ([e1d1cab](https://github.com/y-miyazaki/config/commit/e1d1cab687e650b28e6e85f5fbf3d7dc52e3c5fc))
- (ci) update apm lockfile and version to 1.0.0 ([71b18bb](https://github.com/y-miyazaki/config/commit/71b18bb3796c206031de2ed3513212f2a6fd145f))
- (ci) update apm lockfile ([31764df](https://github.com/y-miyazaki/config/commit/31764dfef89be45fe07b8f5be2b6375440dc2716))
- add caveman Claude plugin and update github-actions skill references ([9e8ed59](https://github.com/y-miyazaki/config/commit/9e8ed59e05859a090349aa03bb39be9f48427fde))
- (ci) update apm lockfile ([a457be0](https://github.com/y-miyazaki/config/commit/a457be0e6f7dc5de7d2a0e698bd31f24ef0cf2f7))
- (ci) update mise lockfile ([aa16164](https://github.com/y-miyazaki/config/commit/aa16164f2e0f4bb7b0f294005ee902efa46dfa49))
- (ci) update apm lockfile ([c5c79d0](https://github.com/y-miyazaki/config/commit/c5c79d02b8dc9a7edb80819d416cdfffe5027783))
- update claude CLI pin and agent skill references ([3d96bd2](https://github.com/y-miyazaki/config/commit/3d96bd26246a49ec0b2fe0a5c928c8d892ffd7bd))

#### Dependencies

- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.351 (#1653) ([7d49a15](https://github.com/y-miyazaki/config/commit/7d49a1581434a7f9ace1f91a964ce1e109a0985c))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.2 (#1655) ([2219ca2](https://github.com/y-miyazaki/config/commit/2219ca212f7e7b2ad4abbe41c534ae024cb6b726))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.128 (#1656) ([1214413](https://github.com/y-miyazaki/config/commit/12144137ad594a3bdc52c2c2863597035d373bea))
- (github-actions-tool-version) Update mise to v2026.12.10 (#1654) ([851bbe9](https://github.com/y-miyazaki/config/commit/851bbe9f95b07e2341e1318ae102167d49c3d0e2))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.13 (#1652) ([1e643b7](https://github.com/y-miyazaki/config/commit/1e643b701e5e3ba387eb842cd29e490609a1a102))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.12 (#1651) ([29fe2e2](https://github.com/y-miyazaki/config/commit/29fe2e20961ab19eb3c1c296f16652c17bb3a456))

## [1.12.28] - 2026-12-23

### Fixed

- (loop) drop checker criteria that need the maker report, which the checker never receives ([7e16cae](https://github.com/y-miyazaki/config/commit/7e16caed06f6099816002427cf80735bfe61839d))

### Changed

- align pins to v1.12.28 (40c0990) ([f89aab6](https://github.com/y-miyazaki/config/commit/f89aab696dbf7e08ce98a0bc5706365e1c54b2d6))
- finalize all pins v1.12.28 (dfa6798) ([40c0990](https://github.com/y-miyazaki/config/commit/40c0990f23434118585624c5833ffff20a19a1d5))
- pin all to release v1.12.28 (9e50aaa) ([dfa6798](https://github.com/y-miyazaki/config/commit/dfa67989f41e09e7f87a2b6b6dcf5bffbf76ac92))
- pin all to v1.12.28 (d7a093b) ([9e50aaa](https://github.com/y-miyazaki/config/commit/9e50aaa60bd566025d43c648d47aec8d570d47d5))
- (claude) add gh run workflow and git stash permissions to settings ([d7a093b](https://github.com/y-miyazaki/config/commit/d7a093bdab8a54619d88ff99e8e17b3cec859192))
- treat HTTP 429 as alive in markdown-link-check ([3ade8b2](https://github.com/y-miyazaki/config/commit/3ade8b20049055d465545735f3b0c70c8d46e4fe))
- loop-automated update (attempt 1) (#1650) ([266e570](https://github.com/y-miyazaki/config/commit/266e57091b6cdcfe2edec08929cdf480d11f9fed))
- (loop) restore the refactor budget to 1 run/day ([4207a9e](https://github.com/y-miyazaki/config/commit/4207a9e3668a2788210714720b15c0d49fb2fdd5))
- (loop) reset the refactor breaker and allow 4 runs/day to verify the loop fixes ([7afb0ec](https://github.com/y-miyazaki/config/commit/7afb0ec30ecad184d18aa21aa68418e1ebf0d7c7))
- (loop) temporarily allow 3 refactor runs/day to verify the loop fixes ([69a0e89](https://github.com/y-miyazaki/config/commit/69a0e895ad33f9079ea9e2a404514b8e044a43a0))

## [1.12.27] - 2026-12-23

### Fixed

- (loop-execute) close the report-format rejection once the deterministic report check passes ([5172136](https://github.com/y-miyazaki/config/commit/5172136c07089a0e6b37edff829de84448581190))

### Changed

- align pins to v1.12.27 (144e357) ([ed2d902](https://github.com/y-miyazaki/config/commit/ed2d9029dec5fb8db3c655e7f9db52f24fb6bd38))
- finalize all pins v1.12.27 (2a470d2) ([144e357](https://github.com/y-miyazaki/config/commit/144e35782752101c55dca88dabd1d4ee903dbfc6))
- pin all to release v1.12.27 (cd3d0e3) ([2a470d2](https://github.com/y-miyazaki/config/commit/2a470d2f2e22ee52d1978fafd15f125e44a85c92))
- pin all to v1.12.27 (1d0d4b3) ([cd3d0e3](https://github.com/y-miyazaki/config/commit/cd3d0e3eff270d8629731b68673ee68a978885ba))
- sync refactor skill copies after the detect review fixes ([1d0d4b3](https://github.com/y-miyazaki/config/commit/1d0d4b3fe2aab19a70e9ae3faa050137d6a008aa))
- (loop) temporarily allow 2 refactor runs/day to verify the detect fix ([c7d360f](https://github.com/y-miyazaki/config/commit/c7d360f0e4e30768bde0a3833baa7c7d05be0762))
- (loop) temporarily allow 2 refactor runs/day to verify the detect fix ([209209a](https://github.com/y-miyazaki/config/commit/209209a3df5368174bb4d76d422c2df770bc5c34))

## [1.12.26] - 2026-12-23

### Fixed

- (refactor) skip binary files, one duplication hint per file pair, cap hints per kind ([837e86d](https://github.com/y-miyazaki/config/commit/837e86d6086c6caad31c7667127d3e92c1204c48))

### Changed

- align pins to v1.12.26 (01b77fc) ([4e8dea0](https://github.com/y-miyazaki/config/commit/4e8dea09bb770432679895b86ba6fab997366581))
- finalize all pins v1.12.26 (bdde3d2) ([01b77fc](https://github.com/y-miyazaki/config/commit/01b77fc5a0efd5f42562aad6e80905b36a81715c))
- pin all to release v1.12.26 (d27c9aa) ([bdde3d2](https://github.com/y-miyazaki/config/commit/bdde3d244bf2184f986f15ba19a01bca2470837e))
- pin all to v1.12.26 (837e86d) ([d27c9aa](https://github.com/y-miyazaki/config/commit/d27c9aa70dbd0b9014a02560f902e7b5d85fbb80))

## [1.12.25] - 2026-12-23

### Fixed

- (loop-detect) run a custom detect script with --scope all on an integration target's first run ([746af9d](https://github.com/y-miyazaki/config/commit/746af9d2e47964b426f3a4ed5c80f2f9b6535581))

### Changed

- align pins to v1.12.25 (002f96b) ([f1efbb3](https://github.com/y-miyazaki/config/commit/f1efbb3b9172db52fe378607a1f8081f2ed7622e))
- finalize all pins v1.12.25 (a5945e0) ([002f96b](https://github.com/y-miyazaki/config/commit/002f96b38d9a932b22225e4ec7c61a35362fd8e1))
- pin all to release v1.12.25 (2bc6d17) ([a5945e0](https://github.com/y-miyazaki/config/commit/a5945e0abf96e6692392d798d677d25c47a2bf02))
- pin all to v1.12.25 (746af9d) ([2bc6d17](https://github.com/y-miyazaki/config/commit/2bc6d171102a885fabae3c0f508a9530949072e3))
- configure MCP servers and update changelog schema documentation ([f0ef12e](https://github.com/y-miyazaki/config/commit/f0ef12ec6749dc865fa24f347922ec254ee30620))
- loop-automated update (attempt 1) (#1649) ([d95b1f5](https://github.com/y-miyazaki/config/commit/d95b1f53c17c19a18dd7fbabe05317fd620c9c3e))

## [1.12.24] - 2026-12-23

### Changed

- align pins to v1.12.24 (f569bf5) ([8d2b2ac](https://github.com/y-miyazaki/config/commit/8d2b2ac00322f635280fcb853bd4d2ea75438328))
- finalize all pins v1.12.24 (a5ef5ce) ([f569bf5](https://github.com/y-miyazaki/config/commit/f569bf5feaae1d9caf10bde264c164db6e13827e))
- pin all to release v1.12.24 (6594370) ([a5ef5ce](https://github.com/y-miyazaki/config/commit/a5ef5cef791cdc5566d7b08e9c595cc2dd70da05))
- pin all to v1.12.24 (86565e2) ([6594370](https://github.com/y-miyazaki/config/commit/6594370bb9f45dc3cd7a418aff625354d5ac687b))
- (release) share rebase_onto_origin and rebase in the lock script ([86565e2](https://github.com/y-miyazaki/config/commit/86565e2ff169672b99fe4d933f2be783dd9a2cd8))

## [1.12.23] - 2026-12-23

### Fixed

- (release) retry the pre-pin rebase after aborting a failed one ([ffc703b](https://github.com/y-miyazaki/config/commit/ffc703b477c595ca7089833af10cf186bb07e3ad))
- (changelog) tell the maker which tools it has ([43bcfe1](https://github.com/y-miyazaki/config/commit/43bcfe1aa26adeed35f4d465fe68e0cc43fa3291))

### Changed

- align pins to v1.12.23 (b3f3954) ([3a8f937](https://github.com/y-miyazaki/config/commit/3a8f9370dbbb6613a5668968b1810faeb974ee5e))
- finalize all pins v1.12.23 (b965218) ([b3f3954](https://github.com/y-miyazaki/config/commit/b3f3954e5f3555001b6bf406b50b4dd23f67e02e))
- pin all to release v1.12.23 (dd16a87) ([b965218](https://github.com/y-miyazaki/config/commit/b965218fda95299250f6cfac88db6c2182cd41e4))
- pin all to v1.12.23 (ffc703b) ([dd16a87](https://github.com/y-miyazaki/config/commit/dd16a87d1bb9f6898cb3bc602424f14dd32815fc))
- (ci) update mise lockfile ([4fc6f07](https://github.com/y-miyazaki/config/commit/4fc6f07fa684ec40b7f9ad502402818ed469fee6))

#### Dependencies

- (uv) Update uv to v0.13.16 (#1647) ([3ca0faf](https://github.com/y-miyazaki/config/commit/3ca0faf0165947725dea1ab5a97298eb7130de8c))
- (github-actions) Update jdx/mise-action action to v5.6.2 (#1645) ([798278a](https://github.com/y-miyazaki/config/commit/798278a24f88f8db9ab01cb99491188ae00526cb))
- (mise) Update dependency claude to v2.1.348 (#1636) ([ac618b6](https://github.com/y-miyazaki/config/commit/ac618b614ed2f059d3625cb25f6dc8a56d7653b4))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.1 (#1640) ([6152937](https://github.com/y-miyazaki/config/commit/615293784263800c8235122122cd26b28870ba39))

## [1.12.22] - 2026-12-23

### Added

- (release) rebase before pinning and allow git rebase ([f1ed7df](https://github.com/y-miyazaki/config/commit/f1ed7dfa61aebcbc043cf2ebaead5667cf09868d))

### Fixed

- (changelog) shrink loop detect payload and let maker use jq ([cfbdac3](https://github.com/y-miyazaki/config/commit/cfbdac3d69d9573e391f44c828261a6239a35f0e))

### Changed

- align pins to v1.12.22 (97a526a) ([c32e667](https://github.com/y-miyazaki/config/commit/c32e66783a08f66aad0f815b8e3d7518b8497e7f))
- finalize all pins v1.12.22 (9de7b83) ([97a526a](https://github.com/y-miyazaki/config/commit/97a526a87b26dacb9baf03b4e0792d6a1542933f))
- pin all to release v1.12.22 (399edd2) ([9de7b83](https://github.com/y-miyazaki/config/commit/9de7b83cdef12726229413219a29253cd8a18691))
- pin all to v1.12.22 (f1ed7df) ([399edd2](https://github.com/y-miyazaki/config/commit/399edd29a8dc799f4d9aaa6251bbe7d994c95ed0))

#### Dependencies

- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.348 (#1635) ([88c5949](https://github.com/y-miyazaki/config/commit/88c59490aab82bbc3635ecc70197c5395ea2bf6c))
- (mise) Update dependency aqua:ko-build/ko to v0.19.2 (#1642) ([228020e](https://github.com/y-miyazaki/config/commit/228020e07dded6b49dbc8172f45d783c1f3b65ee))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.127 (#1641) ([6960002](https://github.com/y-miyazaki/config/commit/6960002ed3115e212d8623de3f2281d63d2c3f62))
- (go) Update module github.com/zclconf/go-cty to v1.20.1 (#1639) ([618c064](https://github.com/y-miyazaki/config/commit/618c06463a7f9f59d81260201d0a66e15ebce836))
- (github-actions) Update aws-actions/configure-aws-credentials action to v6.3.3 (#1638) ([f00216e](https://github.com/y-miyazaki/config/commit/f00216e381c18cc94ce622e8341790fc4297de57))
- (github-actions-tool-version) Update mise to v2026.12.9 (#1637) ([f5cd35a](https://github.com/y-miyazaki/config/commit/f5cd35a38ab850668753de88773dd730afe099c6))

## [1.12.21] - 2026-12-23

### Fixed

- (changelog) skip tags older than the oldest documented version in detect ([b7bb8a9](https://github.com/y-miyazaki/config/commit/b7bb8a9ab58c925ffc23757401a3b4395443eef7))

### Changed

- align pins to v1.12.21 (7254e79) ([05649dd](https://github.com/y-miyazaki/config/commit/05649dd7a688fc6f71bf37e12dfcc9e6f3e032a5))
- finalize all pins v1.12.21 (97674ae) ([7254e79](https://github.com/y-miyazaki/config/commit/7254e7996fe8a7e2b2d7cbedd4a41b2e0b13407f))
- pin all to release v1.12.21 (510e293) ([97674ae](https://github.com/y-miyazaki/config/commit/97674aec90b938efcf56d446b9120057296c73a7))
- pin all to v1.12.21 (b7bb8a9) ([510e293](https://github.com/y-miyazaki/config/commit/510e293830fe4e3ce066b2aeb3ee7d33eae4191f))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.38.0 (#1643) ([e113042](https://github.com/y-miyazaki/config/commit/e1130426691c1718bdb527ad0a066e3eb8f138c4))
- (mise) Update dependency aqua:air-verse/air to v1.67.7 (#1634) ([ce3cf48](https://github.com/y-miyazaki/config/commit/ce3cf48bb5ff08e099ed7bce57d97b787b03038e))

## [1.12.20] - 2026-12-23

### Added

- (skill-tuner) bump version to v1.2.0 and update measurement and rubric workflow reference docs ([4c39e71](https://github.com/y-miyazaki/config/commit/4c39e7147a066ea2abf0794510cea46451a5eb53))

### Changed

- align pins to v1.12.20 (aa73e4b) ([de29bd9](https://github.com/y-miyazaki/config/commit/de29bd9faee4fcdb9612147c20140730e669a324))
- finalize all pins v1.12.20 (3cdad1a) ([aa73e4b](https://github.com/y-miyazaki/config/commit/aa73e4b92c299d98331ee121e194db9b50366885))
- pin all to release v1.12.20 (fcad28d) ([3cdad1a](https://github.com/y-miyazaki/config/commit/3cdad1a4aaa72c06aba7d892def0b74af006b048))
- pin all to v1.12.20 (4c39e71) ([fcad28d](https://github.com/y-miyazaki/config/commit/fcad28d6d0e44427edee13e8535d0f4e276a2f48))
- (ci) update apm lockfile ([497262f](https://github.com/y-miyazaki/config/commit/497262fcb4e7df5c03369cb3cee82b20e071af39))
- loop-automated update (attempt 1) (#1632) ([80f0140](https://github.com/y-miyazaki/config/commit/80f014017423931c2d347031196d52c4faab423b))

#### Dependencies

- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.11 (#1633) ([e81d5e3](https://github.com/y-miyazaki/config/commit/e81d5e3daab90ad71d27a31a7f23697b6dd4d5f9))

## [1.12.19] - 2026-12-22

### Added

- (tech-debt) update report schema, severity tracking, and dismissal rules ([cf6efbf](https://github.com/y-miyazaki/config/commit/cf6efbf353ccaf4256e2f0d5d52d4014abf7275f))
- (skill-tuner) add automated verdict generation and reporting ([3c935b1](https://github.com/y-miyazaki/config/commit/3c935b14be6fdd0ed8692dbd36d724aa89dc98e9))
- (install) add support for Python project installation with ruff and pytest ([a9603f2](https://github.com/y-miyazaki/config/commit/a9603f2d959c6ceaec9a88bc6ed4b46986631abe))
- (test) add pytest support with python package and hook ([3ffed8f](https://github.com/y-miyazaki/config/commit/3ffed8f8a9effbf24d42fc88409b7bb78d3794ce))
- (lint) add ruff linter and formatter support with python-hooks ([3290092](https://github.com/y-miyazaki/config/commit/32900925dc94d52a980462a06b9ab528655ea96e))

### Fixed

- (test) unset GITHUB_EVENT_PATH in detect_pr_revise.bats setup ([66b1d9c](https://github.com/y-miyazaki/config/commit/66b1d9cac91d83d3c5a3ce80c5ef5aef6428a12b))

### Changed

- align pins to v1.12.19 (95423e6) ([cd186e3](https://github.com/y-miyazaki/config/commit/cd186e3f3ba6cb51c26d34d8076578438eaf99c5))
- finalize all pins v1.12.19 (1343fd5) ([95423e6](https://github.com/y-miyazaki/config/commit/95423e6021ad777a08fe91d961abd5605a024f64))
- pin all to release v1.12.19 (0164cbe) ([1343fd5](https://github.com/y-miyazaki/config/commit/1343fd51c0e66817bd04ed4ee166cc2a9ee56690))
- pin all to v1.12.19 (cf6efbf) ([0164cbe](https://github.com/y-miyazaki/config/commit/0164cbef3c82f49f0761f86cf92775ea891b87aa))
- (ci) update mise lockfile ([30e331b](https://github.com/y-miyazaki/config/commit/30e331bde0c70e616ce97f1f9752c54a4f4f18b3))
- (mcp) configure mcp servers in .mcp.json ([15326bb](https://github.com/y-miyazaki/config/commit/15326bbc5a7a0aac457f9df37d9f859750c2cadc))
- (ci) update mise lockfile ([ad605ae](https://github.com/y-miyazaki/config/commit/ad605aecfaea4c3873ea2b51af6fb229e0bf0a8f))
- loop-automated update (attempt 1) (#1631) ([b6c140f](https://github.com/y-miyazaki/config/commit/b6c140f54b10809abe78b75e719cb04e32708961))

#### Dependencies

- (mise) Update dependency claude to v2.1.347 (#1627) ([bea749d](https://github.com/y-miyazaki/config/commit/bea749d76688104c4f1baadb6bece5d9b0e5a00c))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.126 (#1626) ([ceafb75](https://github.com/y-miyazaki/config/commit/ceafb753c38fe44d28834351e7b8bc3caea8f882))
- (mise) Update dependency aqua:aws/aws-cli to v2.44.0 (#1628) ([175f4cb](https://github.com/y-miyazaki/config/commit/175f4cb5e64f490a785cbefa44053006c0d53fa6))
- (mise) Update module go:github.com/go-gremlins/gremlins/cmd/gremlins to v0.9.0 (#1629) ([6c92252](https://github.com/y-miyazaki/config/commit/6c9225225e6e15fa568a50bef5876a79785f8cb2))

## [1.12.18] - 2026-12-22

### Added

- (env) configure uv as a global mise tool alongside node ([6922789](https://github.com/y-miyazaki/config/commit/69227893a615ee8e899152ab56ba8a1521330d3d))

### Fixed

- (loop) disable review gate and grant verifier skill root access to claude agent ([dd148c5](https://github.com/y-miyazaki/config/commit/dd148c51b568c00c5c85dcfb9ca0fe470445f0a1))

### Changed

- align pins to v1.12.18 (de6fa4c) ([773a75b](https://github.com/y-miyazaki/config/commit/773a75b7b249338dc91bf1226f15800b07d20aec))
- finalize all pins v1.12.18 (8945b36) ([de6fa4c](https://github.com/y-miyazaki/config/commit/de6fa4cb25527a1a462db71226ce96cd120f7c03))
- pin all to release v1.12.18 (ffe0730) ([8945b36](https://github.com/y-miyazaki/config/commit/8945b361e0b0f05dc69dc81ceb685d2b083a2ed1))
- pin all to v1.12.18 (9107ed8) ([ffe0730](https://github.com/y-miyazaki/config/commit/ffe073022dd887c0313ca93bf7ff63f8cff78b49))
- (deps) update pinned VS Code extensions (openvsx) (#1620) ([4bd80a6](https://github.com/y-miyazaki/config/commit/4bd80a6fd896cb1c5907e55f634e8c55f2e3b9bf))
- (deps) update pinned VS Code extensions (marketplace) (#1619) ([85a1721](https://github.com/y-miyazaki/config/commit/85a172122baef851687b0892d609ecf46fc1dac3))
- (deps) update pinned Claude Code plugin marketplaces (#1618) ([54da456](https://github.com/y-miyazaki/config/commit/54da4569dacf38b8abfa0fe6eb87563c4994ea11))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.35.2 (#1630) ([e43a007](https://github.com/y-miyazaki/config/commit/e43a007b43d6beed9ba38300ff734d690b9791c1))
- (github-actions-tool-version) Update mise to v2026.12.8 (#1625) ([05a6f5a](https://github.com/y-miyazaki/config/commit/05a6f5a7898ffd681aed094dec5c379d48264017))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.347 (#1623) ([22bc60e](https://github.com/y-miyazaki/config/commit/22bc60e0f33793229444e7db1754b33cc28bba74))
- (github-actions) Update github/codeql-action action to v4.39.7 (#1624) ([c3a9c18](https://github.com/y-miyazaki/config/commit/c3a9c18f50b03752b37255841cfa2f7ccc0f21b8))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.32.5 (#1622) ([da833b7](https://github.com/y-miyazaki/config/commit/da833b7b5614348bf10e29467d3b57e5071fb580))
- (mise) Update dependency npm:prettier to v3.10.3 (#1621) ([3f4fad1](https://github.com/y-miyazaki/config/commit/3f4fad1675ec2cf600907f0ecc26c20dae67bb61))
- (mise) Update dependency aqua:go-swagger/go-swagger to v0.37.0 (#1614) ([cf9cdc6](https://github.com/y-miyazaki/config/commit/cf9cdc6d295eceb62e2c6d44da278c8e2d0a40b8))
- (mise) Update dependency aqua:air-verse/air to v1.67.6 (#1616) ([4f718d8](https://github.com/y-miyazaki/config/commit/4f718d893db09b24bf7046b1630659667f6edccc))
- (github-actions) Update jdx/mise-action action to v5.6.1 (#1617) ([b8d3781](https://github.com/y-miyazaki/config/commit/b8d378118e585e5c6bfd1a651c8d78ec9ebc887a))
- (go) Update module github.com/urfave/cli/v3 to v3.15.2 (#1615) ([e8b273b](https://github.com/y-miyazaki/config/commit/e8b273b80169642f2d3ad0cf032e8ed9b2ecb65d))

## [1.12.17] - 2026-12-21

### Changed

- align pins to v1.12.17 (b484703) ([be68386](https://github.com/y-miyazaki/config/commit/be683863cd5a84bbdb5b28a8a07ab4fa6b00ef84))
- finalize all pins v1.12.17 (5946101) ([b484703](https://github.com/y-miyazaki/config/commit/b484703b06acf3764e0baa3547f31b0f4914bb8e))
- pin all to release v1.12.17 (2ee7da3) ([5946101](https://github.com/y-miyazaki/config/commit/5946101ef8d6d54d98b97d90d36462be7653e719))
- pin all to v1.12.17 (553848e) ([2ee7da3](https://github.com/y-miyazaki/config/commit/2ee7da3eca7b0c0b6b3fcdc6dce3ae99f9f0c41a))
- add environment input to update-pins workflows and update callers ([553848e](https://github.com/y-miyazaki/config/commit/553848ef82a9c2b791860cf4f727341430dc7353))
- (report) refine Japanese translation details and table formatting in report documents ([1a800b5](https://github.com/y-miyazaki/config/commit/1a800b55f2717f94187297d7924fba28076d829f))
- (report) translate report documents into Japanese and add language rule to CLAUDE.md ([d7a76f4](https://github.com/y-miyazaki/config/commit/d7a76f4bf054cdf687945cd3d0b17964954de6c3))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.32.2 (#1613) ([673eced](https://github.com/y-miyazaki/config/commit/673eced912fb5ec420272136919130a38d6a3f7f))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.32.1 (#1612) ([863a4c4](https://github.com/y-miyazaki/config/commit/863a4c4b11280a9d7629fdb7ac5ddd084febadee))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.32.0 (#1611) ([663afc5](https://github.com/y-miyazaki/config/commit/663afc51b23dd7c8b5488a00efb2353627b1a4bb))

## [1.12.16] - 2026-12-20

### Changed

- align pins to v1.12.16 (0a663c6) ([a68fa86](https://github.com/y-miyazaki/config/commit/a68fa86ae51595eb2ee7bb62a2217beb70e485ca))
- finalize all pins v1.12.16 (8a77dba) ([0a663c6](https://github.com/y-miyazaki/config/commit/0a663c6afd5515d366a57eb1c490a8514d2efee3))
- pin all to release v1.12.16 (ae2aa14) ([8a77dba](https://github.com/y-miyazaki/config/commit/8a77dba79a7f29e382b96b5c7a939136ee4985de))
- pin all to v1.12.16 (25d7d0e) ([ae2aa14](https://github.com/y-miyazaki/config/commit/ae2aa1480d530791d5d915c2c0a2fde76cbe855e))
- add non-root user to test server Dockerfile and skip devcontainer Dockerfile in Trivy config ([25d7d0e](https://github.com/y-miyazaki/config/commit/25d7d0eee306e5f7272d43393cdf34264498e0a5))

## [1.12.15] - 2026-12-20

### Changed

- align pins to v1.12.15 (62fb65e) ([1b1e14d](https://github.com/y-miyazaki/config/commit/1b1e14daa0bb3a8e3ba8701b3f016acdc2f26cc8))
- finalize all pins v1.12.15 (32a6ee0) ([62fb65e](https://github.com/y-miyazaki/config/commit/62fb65e73dca2fd536176b5a6b0b4bdb955bf07e))
- pin all to release v1.12.15 (0f3e929) ([32a6ee0](https://github.com/y-miyazaki/config/commit/32a6ee0cc0cd6e15164f785adb124895d4b073ee))
- pin all to v1.12.15 (df04b87) ([0f3e929](https://github.com/y-miyazaki/config/commit/0f3e929e130b9842580c5da822765acdcfe21db3))
- (report) fix URL case in AWS messaging service comparison ([9fdb4cd](https://github.com/y-miyazaki/config/commit/9fdb4cd9e8a90a4d4a60281bf8661600a2f16974))

## [1.12.14] - 2026-12-20

### Changed

- pin all to v1.12.14 (0448d7d) ([e04280b](https://github.com/y-miyazaki/config/commit/e04280b99b1453c338ce45f1b98eccc36367ecf9))
- (ci) update mise lockfile ([16d2b99](https://github.com/y-miyazaki/config/commit/16d2b9982558809fe4b0b2fa490c4418035091b6))
- (ci) update apm lockfile ([d84ba92](https://github.com/y-miyazaki/config/commit/d84ba924dce8f6944f54c1d7836f780988eb7930))
- (secrets) migrate from gitleaks/detect-secrets to betterleaks ([8529d8c](https://github.com/y-miyazaki/config/commit/8529d8c23ea0123f369b9e5ca5001eeb6c0c6472))
- (report) refresh tool and AWS service comparisons (2026-12-20) ([dfeddb2](https://github.com/y-miyazaki/config/commit/dfeddb2ee6598580b6f1859e82eaaadafea68d07))
- document context-mode and Headroom combination trial in token optimization matrix ([257cc94](https://github.com/y-miyazaki/config/commit/257cc9478d0ddc828475c00f5b6dbae8b5fa6f4b))
- update guidelines and references across CLAUDE.md files ([3bdf77f](https://github.com/y-miyazaki/config/commit/3bdf77f5062d32a51421c63f6b2777607e97dc0b))
- (loop) document design invariant for loops reading untrusted text and add workflow guidelines ([6b82739](https://github.com/y-miyazaki/config/commit/6b82739fe1323c955209875ba8a79fcd6081a16d))
- (loop) expand disallowedTools in tests for case-insensitive gh api HTTP methods ([09cc890](https://github.com/y-miyazaki/config/commit/09cc890d2cd1f238370cdd9fec31d09ed994d960))
- (loop) remove .github/** from ci-sweeper agent_edit_allowlist to prevent workflow edits ([375318b](https://github.com/y-miyazaki/config/commit/375318bf04fad3c99cf8ad676df994859a95a7ff))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.30.12 (#1610) ([9ede6f2](https://github.com/y-miyazaki/config/commit/9ede6f2793b0190210df6b40afc205de3c6a8a84))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.30.9 (#1609) ([165be06](https://github.com/y-miyazaki/config/commit/165be06940f8ff6d651f2a6901da4564138b1bf9))

## [1.12.13] - 2026-12-19

### Changed

- align pins to v1.12.13 (d4f57eb) ([e09fbbd](https://github.com/y-miyazaki/config/commit/e09fbbd47e3a7fe356a6a09a6d7cab840599e758))
- finalize all pins v1.12.13 (c45f523) ([d4f57eb](https://github.com/y-miyazaki/config/commit/d4f57eb17513050a32611db15d82fb9c3792f1c0))
- pin all to release v1.12.13 (9719288) ([c45f523](https://github.com/y-miyazaki/config/commit/c45f5235d5e8c673d877514aa746d74842b4cf4f))
- pin all to v1.12.13 (8444fda) ([9719288](https://github.com/y-miyazaki/config/commit/971928894255030d588eb2383180d7a729c4b06b))
- (loop) add husky, pre-commit, vscode, and kiro configs to execution denylist ([8444fda](https://github.com/y-miyazaki/config/commit/8444fda51959ccc780c1804f344553385a5bc096))
- (security) formalize security decision classes, harden workflow permissions, and use release-install for CLI tools ([27a8d90](https://github.com/y-miyazaki/config/commit/27a8d909e685a9d2375fed8d7d4cb35e40a0862e))
- (ci) update mise lockfile ([7531dab](https://github.com/y-miyazaki/config/commit/7531dab0f8b06be4cde336a2c79d35d6107e5805))
- (loop) update state [skip ci] ([e2ed0a8](https://github.com/y-miyazaki/config/commit/e2ed0a82bba6f324f6de61de387d1fd35ec29ab8))
- (loop) disallow validation script execution for untrusted-text loops ([8be25ab](https://github.com/y-miyazaki/config/commit/8be25abe145c80ed17795ad6ea09b63d7d037a38))
- (loop) update state [skip ci] ([e1f7e69](https://github.com/y-miyazaki/config/commit/e1f7e69b8072f93fc04140104b09a95457d83797))
- align pins to v1.12.12 (ca4de6c) ([5b6e6ac](https://github.com/y-miyazaki/config/commit/5b6e6ac3d68c430a0334e94b9765bd2ad6f58255))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.30.6 (#1608) ([44d0fec](https://github.com/y-miyazaki/config/commit/44d0fec2a420cc3acc8fb1d39c65dd71724e1405))
- (uv) Update uv to v0.13.15 (#1607) ([f78af56](https://github.com/y-miyazaki/config/commit/f78af56633408615888f2c667fabc17a998db330))
- (github-actions-tool-version) Update mise to v2026.12.7 (#1606) ([978d266](https://github.com/y-miyazaki/config/commit/978d266e1339ddb4c0a424e056bb45d46fa5438e))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.30.3 (#1605) ([5b63dc4](https://github.com/y-miyazaki/config/commit/5b63dc4a2ad79f02cbaa9cd5bc4f9c57bd9cdba7))

## [1.12.12] - 2026-12-19

### Added

- (loop) add agent tool denylist to prevent editing skill validation scripts ([01291bb](https://github.com/y-miyazaki/config/commit/01291bb1a62d54b305685cfcaa4b151f339d258c))

### Changed

- finalize all pins v1.12.12 (f9349e1) ([ca4de6c](https://github.com/y-miyazaki/config/commit/ca4de6c3dfd808a603dd09d3cf2881b8bf9f335a))
- pin all to release v1.12.12 (606e74c) ([f9349e1](https://github.com/y-miyazaki/config/commit/f9349e173ee7838df2b30dc507573d4ea72c02ab))
- pin all to v1.12.12 (01291bb) ([606e74c](https://github.com/y-miyazaki/config/commit/606e74c57c04d72f4de069918bbd4ff77a206280))
- (loop) update state [skip ci] ([241bdd2](https://github.com/y-miyazaki/config/commit/241bdd2ab33b13a2d9c5108d31fd2881abb35ea0))
- align pins to v1.12.11 (eaf7a04) ([321d6c5](https://github.com/y-miyazaki/config/commit/321d6c5024d92ec065b44dea9db652cb4e870b22))

## [1.12.11] - 2026-12-19

### Added

- (ci) add renovate configuration validation workflow and remove go validation from loop agents ([f56716b](https://github.com/y-miyazaki/config/commit/f56716b70541a7ff9c44e49e7545f78b6a43bf9f))

### Changed

- finalize all pins v1.12.11 (36ce8bb) ([eaf7a04](https://github.com/y-miyazaki/config/commit/eaf7a04e7da08c05fdbef28324db0334b1a51518))
- pin all to release v1.12.11 (dd73450) ([36ce8bb](https://github.com/y-miyazaki/config/commit/36ce8bb83f4fb0fcb2f63cda7077572f7690083e))
- pin all to v1.12.11 (f56716b) ([dd73450](https://github.com/y-miyazaki/config/commit/dd7345046c7a0b997d1e65f68e0b09cc25ceaa4a))
- (loop) update state [skip ci] ([d187cae](https://github.com/y-miyazaki/config/commit/d187caeda15d213aeaae442a8417fb3e2c84f4c6))
- align pins to v1.12.10 (efdec89) ([d561df7](https://github.com/y-miyazaki/config/commit/d561df7cc48b764fa26479f768c4422078ec70d0))

## [1.12.10] - 2026-12-19

### Added

- (loop) isolate checker instruction files in a clean worktree and harden security configs ([c9b5a46](https://github.com/y-miyazaki/config/commit/c9b5a46662960495997701b2d3b7908ca04b920e))
- (loop) enhance security, verification, and filtering across actions and skills ([a1c687b](https://github.com/y-miyazaki/config/commit/a1c687b961d3cedc1a5fe3d1eb20f082c7e19ea2))

### Fixed

- (loop) improve log sanitization, build cache usage, and checker execution ([da58109](https://github.com/y-miyazaki/config/commit/da5810926249dd137a97397ec161faeda7cf0d39))
- (security) block case-insensitive variants of gh api write methods in agent rules ([4eab074](https://github.com/y-miyazaki/config/commit/4eab074d7c385fb883af9e6db96dbb181c1db6e3))
- (security) redact sensitive data across issues, reviews, and schemaspy parameters ([f517f95](https://github.com/y-miyazaki/config/commit/f517f9562e3f53b52daf20974c37f436c8461db5))
- (hooks) add `--` argument terminator to hook scripts and add bats tests ([a5e7f65](https://github.com/y-miyazaki/config/commit/a5e7f6583fd32192ea9ace7d4d32810106e4e240))

### Changed

- finalize all pins v1.12.10 (159c14d) ([efdec89](https://github.com/y-miyazaki/config/commit/efdec894d1f66b643208c3027586a60bd0d31d0a))
- pin all to release v1.12.10 (03fc67e) ([159c14d](https://github.com/y-miyazaki/config/commit/159c14d435c11a74e0f49917d556a5a731c848f0))
- pin all to v1.12.10 (da58109) ([03fc67e](https://github.com/y-miyazaki/config/commit/03fc67e38682219914633d5de17a1d2d46ed837e))
- (claude) add more gh api command patterns to ask permissions ([6fa3389](https://github.com/y-miyazaki/config/commit/6fa3389521a4e006d7a352eb344944bec644721d))
- (pre-commit) freeze pre-commit hooks to commit SHAs across configs ([ef00f62](https://github.com/y-miyazaki/config/commit/ef00f6280f1d013d0855b29816c0c6e67cf3aee0))
- (pre-commit) downgrade pre-commit-hooks rev to v5.0.0 ([a5a7085](https://github.com/y-miyazaki/config/commit/a5a7085e15b344bf669ada558c7725278473104d))
- (ci) update mise lockfile ([d4c45a6](https://github.com/y-miyazaki/config/commit/d4c45a6f2648e7f5395921fdda2a953dffafdbb2))
- (docker) pin mise installation to release asset with SHA256 checksum verification and update pre-commit hooks to use SHA-pinned revisions ([64d5f47](https://github.com/y-miyazaki/config/commit/64d5f476a206a77728902fd5a7e8b57348244a2a))
- (ci) add caching for Go and Node.js workflows ([d62a6be](https://github.com/y-miyazaki/config/commit/d62a6be1f20a3d36339a532ad8b4fc6786507540))
- (ci) update mise lockfile ([a920208](https://github.com/y-miyazaki/config/commit/a9202083ea45ee204df0551d0a122ad0ba6982f2))
- (loop) update state [skip ci] ([d3f16f5](https://github.com/y-miyazaki/config/commit/d3f16f5622afc069382dda11861a57c21174dcae))
- (ci) update apm lockfile ([23f7428](https://github.com/y-miyazaki/config/commit/23f742853caef71929093619926692fe2d1d39ba))
- (loop) update state [skip ci] ([8e91b99](https://github.com/y-miyazaki/config/commit/8e91b99448a1b52bb8a081586f59b4d7a6c6c578))
- (ci) update mise lockfile ([7ec0cbc](https://github.com/y-miyazaki/config/commit/7ec0cbc6618f607617e4190e9b1a11613d94efbb))
- fixed settings. ([cdd0a2f](https://github.com/y-miyazaki/config/commit/cdd0a2f8c8f16ac6b4bcabde90e331beb193aa84))
- (loop) update state [skip ci] ([1ee4dd6](https://github.com/y-miyazaki/config/commit/1ee4dd6244a4e7026ab2fbb39ef5056c2aa71320))
- (ci) update mise lockfile ([8b503a3](https://github.com/y-miyazaki/config/commit/8b503a3df111ff09c9ce70ba54a1e2c5771f7666))
- align pins to v1.12.9 (20694f2) ([1447b0d](https://github.com/y-miyazaki/config/commit/1447b0d5cdfb99f62f822d0f346c44d3d6adec4d))

#### Dependencies

- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.30.2 (#1603) ([b7d4b3d](https://github.com/y-miyazaki/config/commit/b7d4b3d1afb2883763d5f61c9a589356f7edfc5a))
- (pre-commit-config-tool-version) Update dependency antonbabenko/pre-commit-terraform to v1.110.0 (#1602) ([af76493](https://github.com/y-miyazaki/config/commit/af76493d7aed806d23287eb01136235ecf98ff5c))
- (mise) Update dependency aqua:cli/cli to v2.107.0 (#1600) ([8485428](https://github.com/y-miyazaki/config/commit/84854287e72c9befcd2d9ac71c54ac661d2bf4c9))
- (mise) Update dependency aqua:grpc/grpc-go/protoc-gen-go-grpc to v1.86.0 (#1601) ([274780e](https://github.com/y-miyazaki/config/commit/274780e088d1a1bf332e51a1bf3ac4a5ae7abe54))
- (mise) Update dependency aqua:aws/aws-sam-cli to v1.175.0 (#1599) ([40f4dce](https://github.com/y-miyazaki/config/commit/40f4dce8d929cb5812b45dc121fd843bc8c9b19d))
- (go) Update module github.com/urfave/cli/v3 to v3.15.0 (#1598) ([edde09d](https://github.com/y-miyazaki/config/commit/edde09d723f2159adda4dab0accd0ae6f089071a))
- (uv) Update uv to v0.13.14 (#1597) ([016d5d5](https://github.com/y-miyazaki/config/commit/016d5d5193a82345a25587f706e98260c9856d14))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.125 (#1593) ([90d5c46](https://github.com/y-miyazaki/config/commit/90d5c46973b0320c1ddc8ba1ba5954d60db8711e))
- (mise) Update dependency github:microsoft/waza to v0.42.5 (#1595) ([4f7ea80](https://github.com/y-miyazaki/config/commit/4f7ea802af3f972d5fc425e5b3f24b8ff23d1cf4))
- (mise) Update dependency claude to v2.1.346 (#1594) ([ac1db4d](https://github.com/y-miyazaki/config/commit/ac1db4d2f0c4f5b5ae6c3fed01204c8b86f7d5b2))
- (mise) Update dependency pnpm to v11.29.1 (#1596) ([e8086b3](https://github.com/y-miyazaki/config/commit/e8086b3b60f6b9a3339db7e70c3eca69953225fe))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.346 (#1587) ([5cca420](https://github.com/y-miyazaki/config/commit/5cca420049eb160b19f2dc6885a64ddc9e8310cb))
- (github-actions) Update github/codeql-action action to v4.39.6 (#1577) ([51d2cc0](https://github.com/y-miyazaki/config/commit/51d2cc08d31099fc22b16468d851b72c2db5b61c))
- (mise) Update dependency pipx:headroom-ai to v0.46.0 (#1582) ([11796f9](https://github.com/y-miyazaki/config/commit/11796f96bb703a423a4d28636acc59054f936adb))
- (github-actions) Update aws-actions/amazon-ecr-login action to v2.2.1 (#1592) ([b54f8b0](https://github.com/y-miyazaki/config/commit/b54f8b02480d894259f9df9b9c9e77413229a8ec))
- (mise) Update dependency aqua:protocolbuffers/protobuf/protoc to v37 (#1585) ([bb38754](https://github.com/y-miyazaki/config/commit/bb38754a2f54a18b98cd10840f3ff6f9ce655d4e))
- (mise) Update dependency github:DeusData/codebase-memory-mcp to v0.13.0 (#1581) ([f41b57b](https://github.com/y-miyazaki/config/commit/f41b57b575d662fb46ccfb0e0c7c379cb7d9e7ec))
- (apm) Update apm to v0.40.1 (#1591) ([ce63054](https://github.com/y-miyazaki/config/commit/ce63054018ea4cc43a078ebec21c4e5b0078a66d))
- (apm-mcp) Update dependency mcp-server-fetch to v2026.12.11 (#1590) ([acc3f47](https://github.com/y-miyazaki/config/commit/acc3f473b26be5e35675bd263e47e52e579fd5ca))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.7 (#1589) ([dfe5ec3](https://github.com/y-miyazaki/config/commit/dfe5ec392701dd326dbf4e6bfa133717e992b2f5))
- (goreleaser) Update goreleaser to v2.20.6 (#1588) ([f54e9d2](https://github.com/y-miyazaki/config/commit/f54e9d2f9beaa1d4b5a2298b28e10283b2b2eb0b))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.9 (#1586) ([def616f](https://github.com/y-miyazaki/config/commit/def616f1f625c3c6225d64cc674d6524c793317f))
- (semgrep) Update semgrep to v1.189.0 (#1584) ([535f007](https://github.com/y-miyazaki/config/commit/535f007190a2de78266fc63630d279a4389337ab))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.25.3 (#1583) ([0c6d134](https://github.com/y-miyazaki/config/commit/0c6d134819906c9e1a269a651c522581a3aa621a))
- (golangci-lint) Update golangci-lint to v2.16.0 (#1580) ([c2fbe85](https://github.com/y-miyazaki/config/commit/c2fbe8564cf3d9e83c04a0fda1ab1f05ce791e32))
- (mise) Update dependency aqua:grpc/grpc-go/protoc-gen-go-grpc to v1.85.1 (#1579) ([4819034](https://github.com/y-miyazaki/config/commit/48190348aa3d893b07e4d15462eb7f08944c432c))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.124 (#1578) ([8c4c9f0](https://github.com/y-miyazaki/config/commit/8c4c9f03c788edade2f36eb5a52093f72a225284))
- (github-actions-tool-version) Update mise to v2026.12.6 (#1576) ([15579ff](https://github.com/y-miyazaki/config/commit/15579ff783ff8651e36c647591bdb1af910d7c5f))
- (mise) Update dependency aqua:jdx/usage to v7.6.0 (#1569) ([8733648](https://github.com/y-miyazaki/config/commit/87336483c750f8dbd879d5c6cf126b42c34b6b3f))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.5 (#1566) ([7c0d84f](https://github.com/y-miyazaki/config/commit/7c0d84f1d490d084882a272c1bc8e8d9bb0360f4))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.341 (#1570) ([b6eb506](https://github.com/y-miyazaki/config/commit/b6eb5060cec6cc67dd9cf82c4690d2f822cae455))
- (github-actions) Update aquaproj/aqua-installer action to v4.2.1 (#1574) ([af4d899](https://github.com/y-miyazaki/config/commit/af4d899f3a15a42c025c8923fe220728f2d1f974))

## [1.12.9] - 2026-12-17

### Changed

- finalize all pins v1.12.9 (ac25abe) ([20694f2](https://github.com/y-miyazaki/config/commit/20694f21b02aafe2b5f1985133006b7ac984d1d7))
- pin all to release v1.12.9 (03d90e8) ([ac25abe](https://github.com/y-miyazaki/config/commit/ac25abe120a3ffb16f9f53764d957805fe6835e5))
- pin all to v1.12.9 (8d25b97) ([03d90e8](https://github.com/y-miyazaki/config/commit/03d90e8cc706870bd58cefc7a4e01d82495087e3))
- (install) unify install_go.sh and install_terraform.sh into install.sh with REPO_REF pinning ([8d25b97](https://github.com/y-miyazaki/config/commit/8d25b97735a282220e7dd164172a541e9e1ca66a))
- (skills) update test-gap interactive scoped apply task and lockfile ([0fbb22c](https://github.com/y-miyazaki/config/commit/0fbb22c861070ba109d0b4998563b1a77480b862))
- (ci) update mise lockfile ([9dea59d](https://github.com/y-miyazaki/config/commit/9dea59de2fd9871fa07db3af288773ef5ef75c5c))
- (loop) update state [skip ci] ([7aff2cb](https://github.com/y-miyazaki/config/commit/7aff2cb3dff8cca02a32713561a831b8edc81b15))
- (skills) refine references, checklists, and troubleshooting across agent skills ([5bd82a0](https://github.com/y-miyazaki/config/commit/5bd82a0ceb478f8c7895eef694e523ed1e326b58))
- (loop) update state [skip ci] ([463f25b](https://github.com/y-miyazaki/config/commit/463f25ba5b1c8f1911b47278aa6fc3a507572582))
- align pins to v1.12.8 (7ea41a9) ([7a2ff6f](https://github.com/y-miyazaki/config/commit/7a2ff6ff15832e741c6452b295969ff8245cac0a))

#### Dependencies

- (mise) Update dependency claude to v2.1.341 (#1575) ([8f678e4](https://github.com/y-miyazaki/config/commit/8f678e45dfec3bdf73290bffb6aae65c2869ecac))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.24.7 (#1573) ([fe7e99c](https://github.com/y-miyazaki/config/commit/fe7e99cfaf949c26b96d78ff3b3de6e28e9bbe3a))
- (mise) Update dependency github:microsoft/waza to v0.42.4 (#1572) ([94d6fbe](https://github.com/y-miyazaki/config/commit/94d6fbeb0abb5aec9cb36e16bba103eed0f6c47b))
- (github-actions-tool-version) Update dependency golang/go to v1.27.5 (#1571) ([98aa7e8](https://github.com/y-miyazaki/config/commit/98aa7e899500ef3496f01b2893e90d24580dbb4b))

## [1.12.8] - 2026-12-16

### Added

- (test-gap) enhance test-gap skill with coverage ranking, mutation proof, and required seams ([cdefc84](https://github.com/y-miyazaki/config/commit/cdefc848da69ff51d77da35ae39ff74bf8b5c07c))

### Changed

- finalize all pins v1.12.8 (00b7fb5) ([7ea41a9](https://github.com/y-miyazaki/config/commit/7ea41a9f9ff9628ee2d1e08707d9d861d22c1017))
- pin all to release v1.12.8 (a230aa0) ([00b7fb5](https://github.com/y-miyazaki/config/commit/00b7fb5556adbebc32304961445a6b819942c6e6))
- pin all to v1.12.8 (cdefc84) ([a230aa0](https://github.com/y-miyazaki/config/commit/a230aa08bad16ef768caca84c5de683c5dade7cb))
- fixed settings. ([dae0466](https://github.com/y-miyazaki/config/commit/dae046627560ec0b8d895eb0f5ef15c855542362))
- (loop) update state [skip ci] ([f8fef61](https://github.com/y-miyazaki/config/commit/f8fef616bedbdc71ab2165a068fdd76f428dcf30))
- align pins to v1.12.7 (5b2b4ce) ([6df2af9](https://github.com/y-miyazaki/config/commit/6df2af92d510b854e6c7e97a69a2ed176b6c7277))

## [1.12.7] - 2026-12-16

### Added

- (test-gap) support processing multiple targets per run in test-gap skill and workflow ([39bc084](https://github.com/y-miyazaki/config/commit/39bc084a1443211385170eec303b82c02f23c58a))

### Changed

- finalize all pins v1.12.7 (dc66681) ([5b2b4ce](https://github.com/y-miyazaki/config/commit/5b2b4ce5162b9281f8314b47b8f941653bbd4dec))
- pin all to release v1.12.7 (772a22e) ([dc66681](https://github.com/y-miyazaki/config/commit/dc6668179347e26bb6718d276be1ffdec08fdeb1))
- pin all to v1.12.7 (39bc084) ([772a22e](https://github.com/y-miyazaki/config/commit/772a22e93af466da55222f72ab6707ca41e80958))
- fixed settings. ([20ff799](https://github.com/y-miyazaki/config/commit/20ff799116b79c3b0ad1ddb447d2030c25c73af9))
- (ci) update mise lockfile ([f1c0aec](https://github.com/y-miyazaki/config/commit/f1c0aecebe7150a19bc916cf190d513f63a8a889))
- (ci) update mise lockfile ([561f7d8](https://github.com/y-miyazaki/config/commit/561f7d83a3e66994214572b0404cc0433dae64cf))
- align pins to v1.12.6 (1722592) ([d239eac](https://github.com/y-miyazaki/config/commit/d239eacc3b13bdf4b75d621b14e833b4225ae0cc))

#### Dependencies

- (mise) Update dependency claude to v2.1.340 (#1568) ([4c2d601](https://github.com/y-miyazaki/config/commit/4c2d6015ebd7fdddc750adfb0c3222bd98049ac9))

## [1.12.6] - 2026-12-16

### Added

- (ci) add Go mutation testing workflow and coverage thresholds ([1e1a480](https://github.com/y-miyazaki/config/commit/1e1a48099b3d98372d7b10830b288a1c39850a35))

### Changed

- finalize all pins v1.12.6 (27d5c1e) ([1722592](https://github.com/y-miyazaki/config/commit/1722592a5b3ce8361acc44685d5c68fb21600f3e))
- pin all to release v1.12.6 (25cb42c) ([27d5c1e](https://github.com/y-miyazaki/config/commit/27d5c1ecba22db25b1f3ac75bb0fbc39de7f3ba7))
- pin all to v1.12.6 (1e1a480) ([25cb42c](https://github.com/y-miyazaki/config/commit/25cb42c6a34f6f207bc5bfaf4a51a0a215586015))
- (ci) update mise lockfile ([6c17d9d](https://github.com/y-miyazaki/config/commit/6c17d9db018335d6ff5d7f8e745e5e43f723fabd))
- (loop) update state [skip ci] ([0002dd7](https://github.com/y-miyazaki/config/commit/0002dd75624c8d9e2ab0387e7cd43545b74f48ef))
- (loop) update state [skip ci] ([30374d7](https://github.com/y-miyazaki/config/commit/30374d7c47a6d8c424d18c1f1b62f435d4eaed38))
- (ci) update apm lockfile ([fc55c29](https://github.com/y-miyazaki/config/commit/fc55c295c1619919eff8d98476f4407c152ff586))
- (cmd/terraform) downgrade Go version to 1.27.4 in go.mod ([65cd025](https://github.com/y-miyazaki/config/commit/65cd0257ec164338af9e5ab20ae26011c44df7ff))
- fixed settings. ([b6e9cfe](https://github.com/y-miyazaki/config/commit/b6e9cfe212338b0a0b110fa07791745db3602e0e))
- align pins to v1.12.5 (13a388b) ([7b6fc5c](https://github.com/y-miyazaki/config/commit/7b6fc5ca9c742ebd4ba975dce786a8bceb2e421b))

#### Dependencies

- (mise) Update dependency aqua:github/copilot-cli to v1.0.123 (#1567) ([bdeef3b](https://github.com/y-miyazaki/config/commit/bdeef3b285cc77affe7c69e022b5444c934d0582))
- (apm) Update apm to v0.40.0 (#1565) ([b591aeb](https://github.com/y-miyazaki/config/commit/b591aeb6c3991e0926473ef36e5b6ba812335355))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.20.7 (#1564) ([cdaa4ec](https://github.com/y-miyazaki/config/commit/cdaa4ec2cb0af318c8c02934f89fd73b460beb89))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.8 (#1563) ([8ad4342](https://github.com/y-miyazaki/config/commit/8ad4342e9de79c1c651bdebe3ba0da59b05d1758))

## [1.12.5] - 2026-12-15

### Added

- (skills) enhance scope filtering and update agent skills configuration and documentation ([6d3a20b](https://github.com/y-miyazaki/config/commit/6d3a20b2744654d1cceb1f259427f6c0f868ed8f))
- (skill-tuner) enhance evaluation logic, docs, and add terraform review fixtures ([19fd64d](https://github.com/y-miyazaki/config/commit/19fd64d4918e2ac56084e3d12189cf25bf2c76f9))

### Changed

- finalize all pins v1.12.5 (4b132e1) ([13a388b](https://github.com/y-miyazaki/config/commit/13a388ba597bab83c536452c7d38973be361230c))
- pin all to release v1.12.5 (c0bd70a) ([4b132e1](https://github.com/y-miyazaki/config/commit/4b132e1dd8abf381813165d36bc078e7e32aa17d))
- pin all to v1.12.5 (5f51bd4) ([c0bd70a](https://github.com/y-miyazaki/config/commit/c0bd70a4006b9dbc5ed563a3fcba4a5b88d628f5))
- (scripts) replace string here-strings with process substitution in shell scripts and configure MCP servers ([5f51bd4](https://github.com/y-miyazaki/config/commit/5f51bd4584fe12ca34fea0d64cf65421ccfbf14d))
- (ci) update mise lockfile ([273ead4](https://github.com/y-miyazaki/config/commit/273ead445ac2d187276fe6c6edf43419013896ba))
- (ci) update mise lockfile ([704382b](https://github.com/y-miyazaki/config/commit/704382b514afb2c0e7772e0434caa3f82aab3ad8))
- (skill-tuner) refine documentation and guidelines for measurement, fixtures, and workflow ([37f718f](https://github.com/y-miyazaki/config/commit/37f718f409eac711c6965e7dde4cc13e81c328ea))
- (loop) update state [skip ci] ([a3cace9](https://github.com/y-miyazaki/config/commit/a3cace99bd0989fd03344e8c423d45400a943b29))
- (loop) update state [skip ci] ([5f5d20a](https://github.com/y-miyazaki/config/commit/5f5d20a7d3e2554068d72a47e7582562e3fa4780))
- (ci) update apm lockfile ([1c44d8e](https://github.com/y-miyazaki/config/commit/1c44d8e8fc20b42c1a53a72f5ae084fa1a44cfb6))
- (loop) update state [skip ci] ([a435c30](https://github.com/y-miyazaki/config/commit/a435c3059fe9f80916e28e01f1a2a3bccd996bc9))
- (loop) update state [skip ci] ([bcbe3db](https://github.com/y-miyazaki/config/commit/bcbe3db2492bb4d73cb71684aed6d4c1e364dd4c))
- (loop) update state [skip ci] ([e92e1dc](https://github.com/y-miyazaki/config/commit/e92e1dc815ef13d16b8e604f56b11482ebd66d4a))
- (mcp) remove aws-documentation-mcp-server configuration and docs ([6599b04](https://github.com/y-miyazaki/config/commit/6599b04bc297c8995de6283ec0edcdcf4d5d3c6d))
- (env) move runtime environment flags from bashrc to devcontainer configs ([22401e2](https://github.com/y-miyazaki/config/commit/22401e21751c6871c332d3a324e9a1464e612416))
- (ci) update mise lockfile ([c016b4c](https://github.com/y-miyazaki/config/commit/c016b4cb59d22e7ecd6b0637a257014787d4af08))
- (loop) update state [skip ci] ([542e16c](https://github.com/y-miyazaki/config/commit/542e16c43146fba7784d35d0075d4d2f296c08f2))
- fixed settings. ([ba38e8c](https://github.com/y-miyazaki/config/commit/ba38e8cf154d381ecac2b4ade146ff513bacc8d6))
- (ci) update apm lockfile ([04cddd4](https://github.com/y-miyazaki/config/commit/04cddd40f20cfc8d281876452a968232f1823dc3))
- align pins to v1.12.4 (28ac393) ([644ea0f](https://github.com/y-miyazaki/config/commit/644ea0f5bb577ec677b4df14eae2b177d461f31a))

#### Dependencies

- (github-actions-tool-version) Update Node.js to v24.24.0 (#1558) ([030d1a4](https://github.com/y-miyazaki/config/commit/030d1a49ec29e2b6d32eeb0fe3c46401d113d6ec))
- (github-actions) Update aquaproj/aqua-installer action to v4.2.0 (#1559) ([1b56920](https://github.com/y-miyazaki/config/commit/1b569206c91938cb48e7d269e05a6cc61adf4ee8))
- (github-actions) Update jdx/mise-action action to v5.6.0 (#1560) ([0ec4ccb](https://github.com/y-miyazaki/config/commit/0ec4ccbd3e0827ab9b74d383875e642d570b2d17))
- (mise) Update module go:golang.org/x/tools/gopls to v0.25.0 (#1561) ([4b87bf6](https://github.com/y-miyazaki/config/commit/4b87bf64c1f345cb003527f3ee0809a6ca8002f0))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.339 (#1554) ([fb100d9](https://github.com/y-miyazaki/config/commit/fb100d9072c18627ab8aa1acb3350bfa98ce712b))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.20.3 (#1562) ([2ed79f2](https://github.com/y-miyazaki/config/commit/2ed79f293dd722487ea965b5ec32ebecbff00821))
- (mise) Update dependency github:microsoft/waza to v0.42.3 (#1557) ([ec5d43e](https://github.com/y-miyazaki/config/commit/ec5d43e1a72195baaca2de8dc9800f87ca26f426))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.4 (#1556) ([2e4fb83](https://github.com/y-miyazaki/config/commit/2e4fb837446bd58ecfe5f7c8191e43996dfe22e4))
- (github-actions-tool-version) Update mise to v2026.12.5 (#1555) ([529b766](https://github.com/y-miyazaki/config/commit/529b766b0e002dc8c2d93945fb6a90f3874030d3))
- (mise) Update dependency claude to v2.1.339 (#1553) ([f7255da](https://github.com/y-miyazaki/config/commit/f7255da1626694373f81a1dea670b53f91300400))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.122 (#1552) ([693ba0f](https://github.com/y-miyazaki/config/commit/693ba0f3451c689eb109b1f5913997dfbc332124))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.7 (#1551) ([f7bc6f3](https://github.com/y-miyazaki/config/commit/f7bc6f327ac7343b2e00941bafdbf379c54b22ae))
- (mise) Update dependency aqua:air-verse/air to v1.67.5 (#1550) ([9686603](https://github.com/y-miyazaki/config/commit/9686603b17a6ccaa66544d12ccaa10840b53154c))
- (github-actions-tool-version) Update mise to v2026.12.4 (#1549) ([c576127](https://github.com/y-miyazaki/config/commit/c57612746b0f9abde2b343f0c384fdfeea9722c7))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.6 (#1548) ([0756fc3](https://github.com/y-miyazaki/config/commit/0756fc30b3a1195f1d0700bc63d1fa84f9215a78))
- (apm-mcp) Update dependency mcp-server-fetch to v2026.12.5 (#1545) ([553f3bb](https://github.com/y-miyazaki/config/commit/553f3bbcb6621c7ab3465eaf667f65bc9894ff8c))

## [1.12.4] - 2026-12-13

### Changed

- finalize all pins v1.12.4 (d6e533c) ([28ac393](https://github.com/y-miyazaki/config/commit/28ac3938c5b7cde230117225db7e139f936e94e5))
- pin all to release v1.12.4 (3c57272) ([d6e533c](https://github.com/y-miyazaki/config/commit/d6e533c22f4a8ebe14030d3b600fd83bcaec6627))
- pin all to v1.12.4 (b7e8a68) ([3c57272](https://github.com/y-miyazaki/config/commit/3c57272c61d3bd8447f40bcddbafb3b997af9042))
- (loop) update state [skip ci] ([317ee6c](https://github.com/y-miyazaki/config/commit/317ee6c28414a10a78ce01ec4124c20a0e64a903))
- (devcontainer) reorganize devcontainer configuration naming to use explicit default and minimal variants ([a065f8f](https://github.com/y-miyazaki/config/commit/a065f8fd2eabad4056766417cc6b75712bda6852))
- (loop) update state [skip ci] ([dce7ef4](https://github.com/y-miyazaki/config/commit/dce7ef42554a8e4a5271da113c146db187904377))
- (loop) update state [skip ci] ([8b225dd](https://github.com/y-miyazaki/config/commit/8b225ddb4a9952a1fe8d3a7b6eedf1b87d395d6e))
- (loop) update state [skip ci] ([dad5f0e](https://github.com/y-miyazaki/config/commit/dad5f0e31d2cc8e3d23e9af1964bfa0b56d4f785))
- (ci) update mise lockfile ([b55f8a9](https://github.com/y-miyazaki/config/commit/b55f8a94257df9ad2fefeb5494af938f38695f04))
- fixed settings. ([cec2e3b](https://github.com/y-miyazaki/config/commit/cec2e3bb449cc51e1d5225a5294194afce38b671))
- (devcontainer) comment out even-better-toml extension and format runArgs in examples ([8d9fd2e](https://github.com/y-miyazaki/config/commit/8d9fd2ec726381be3f18b4cc27c91c6ca1b2fb6c))
- (loop) update state [skip ci] ([49fa61a](https://github.com/y-miyazaki/config/commit/49fa61a0bdce02ffbbf34c773fa44664065a6eae))
- (loop) update state [skip ci] ([1156626](https://github.com/y-miyazaki/config/commit/115662680ed05b3e278c98e4a0fafe6f1d83ee82))
- (ci) update mise lockfile ([c3889a0](https://github.com/y-miyazaki/config/commit/c3889a03dd194a984fd61d5b7d4c5309c3266951))
- (extensions) include additional devcontainer config files in extension auditing and updates ([8d371ce](https://github.com/y-miyazaki/config/commit/8d371ce6a66f887ad21f803a2bd422d9f4ab028a))
- (rules) remove blank lines from checklist sections across rules and packages ([0726899](https://github.com/y-miyazaki/config/commit/0726899942faa12807ac141d399baa6c037ac820))
- (ci) update mise lockfile ([f873217](https://github.com/y-miyazaki/config/commit/f8732172d13a89e7f7d92a13b7bdef4c675994b5))
- (loop) update state [skip ci] ([a86ac05](https://github.com/y-miyazaki/config/commit/a86ac053b8ced816f31958daaa630082867e8bd6))
- (loop) update state [skip ci] ([0c72a8d](https://github.com/y-miyazaki/config/commit/0c72a8d056e16ab7f3ebba1b9e42c55b15fbd649))
- (loop) update state [skip ci] ([af42928](https://github.com/y-miyazaki/config/commit/af42928439e110a27993d66734a6d7c650a98142))
- (loop) update state [skip ci] ([3429f3c](https://github.com/y-miyazaki/config/commit/3429f3c4491bd3a01d630cbbad6ceb4dfde27b39))
- (rules) add spacing and formatting improvements to rule guidelines ([61161ef](https://github.com/y-miyazaki/config/commit/61161efe83e26a150e952dd7035a084af43296f3))
- (loop) update state [skip ci] ([ff58f95](https://github.com/y-miyazaki/config/commit/ff58f95df78e16d32b1c221d824ccf808be8f829))
- (rules) update security and testing rules and clean up checklists ([fd70191](https://github.com/y-miyazaki/config/commit/fd7019142ab9c00bb13498c204f303ce9080ec72))
- (loop) update state [skip ci] ([3f4d136](https://github.com/y-miyazaki/config/commit/3f4d136dc5dd70c26129894aa7e8c19ab80ac556))
- (loop) update state [skip ci] ([1976731](https://github.com/y-miyazaki/config/commit/19767315e2100fe5affe5f547a3ff4fcd80a7b96))
- (skills) remove security guidelines chapter across instructions and reviews ([08e6dc6](https://github.com/y-miyazaki/config/commit/08e6dc68ec15810eed1ff4cd02ab328df1a14fd5))
- (skills) streamline review rules and clean up guidelines ([9d83c07](https://github.com/y-miyazaki/config/commit/9d83c07f7b4a6fd223dba66dff59fde2a09bcc54))
- (ci) update mise lockfile ([6cc211d](https://github.com/y-miyazaki/config/commit/6cc211d04d57cb75de416bf91e395dd74f3a4d94))
- (ci) update mise lockfile ([dadea80](https://github.com/y-miyazaki/config/commit/dadea80d27a3c245cc86da06c28a957c86d58aae))
- (loop) update state [skip ci] ([fe1890f](https://github.com/y-miyazaki/config/commit/fe1890f9e220b43d1bebdb23869a2153b0a5c992))
- fixed settings. ([ae2241d](https://github.com/y-miyazaki/config/commit/ae2241d57f8e1312d49938b42d9592c66b859f20))
- (ci) update mise lockfile ([4e57933](https://github.com/y-miyazaki/config/commit/4e57933554659696aa8d4db73db7d769487fb0c5))
- align pins to v1.12.3 (d74eff8) ([f48baa3](https://github.com/y-miyazaki/config/commit/f48baa3fc2330df895063abf364245ffd74d8ac9))

#### Dependencies

- (goreleaser) Update goreleaser to v2.20.5 (#1547) ([b0d4f97](https://github.com/y-miyazaki/config/commit/b0d4f97fe3f575c9ee02b946294b72c2121dabe5))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.121 (#1544) ([d7b3763](https://github.com/y-miyazaki/config/commit/d7b3763bef29121ad7ff3bed3eebbf25081e247a))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.4 (#1538) ([22c20d4](https://github.com/y-miyazaki/config/commit/22c20d496474405a8a206b57b166e683d6e81fc5))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.3 (#1543) ([42b359d](https://github.com/y-miyazaki/config/commit/42b359df24ef86c27a42842fe81bdc03806d6b4c))
- (github-actions-tool-version) Update mise to v2026.12.3 (#1542) ([99faf20](https://github.com/y-miyazaki/config/commit/99faf20c7fa9f6bb0fb1a11eabdb785498d995e0))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.337 (#1541) ([b38ce48](https://github.com/y-miyazaki/config/commit/b38ce487e08c0c81507200e9aea98eef9694e40a))
- (uv) Update uv to v0.13.13 (#1540) ([9bc4b61](https://github.com/y-miyazaki/config/commit/9bc4b61d2bd71a27f5ea6770514ec8c6d8dd8ff2))
- (mise) Update dependency claude to v2.1.337 (#1539) ([2e6bb53](https://github.com/y-miyazaki/config/commit/2e6bb530d507d2e59076eb389cb2019504df4cc9))
- (goreleaser) Update goreleaser to v2.20.4 (#1537) ([6c480dd](https://github.com/y-miyazaki/config/commit/6c480dd9487d1caac658e494047b221927109cb0))
- (semgrep) Update semgrep to v1.188.0 (#1536) ([1cfadde](https://github.com/y-miyazaki/config/commit/1cfadde1460b2d94cffb3b5db0218ab88be37c57))
- (mise) Update dependency aqua:cli/cli to v2.106.1 (#1535) ([f12d59e](https://github.com/y-miyazaki/config/commit/f12d59ea59ae627e27abc5cf977d19b4c3df9a01))

## [1.12.3] - 2026-12-11

### Added

- (mise) add install-extension task for external CLI extensions ([60fdfd8](https://github.com/y-miyazaki/config/commit/60fdfd8c2e0aa62a3ce8717adacc1f7d62ac3cef))
- (ci) add workflow for updating Claude Code plugin marketplaces and enhance documentation ([2958275](https://github.com/y-miyazaki/config/commit/2958275635947d0ca60ac1be294d20dc9bea8060))

### Fixed

- correct indentation in validate.sh and init_sops_kms.sh, and adjust parentheses in repo_paths.bats ([a72c1b0](https://github.com/y-miyazaki/config/commit/a72c1b0a8e2c3323c255a4262326bac458afa111))

### Changed

- finalize all pins v1.12.3 (ef4a624) ([d74eff8](https://github.com/y-miyazaki/config/commit/d74eff8da84e0d5986b1e778f66893c932790559))
- pin all to release v1.12.3 (14647fa) ([ef4a624](https://github.com/y-miyazaki/config/commit/ef4a6246addad175678eca38c0cd57cdb88d6ba7))
- pin all to v1.12.3 (1d37ba8) ([14647fa](https://github.com/y-miyazaki/config/commit/14647fa685f7ae48ab15cb1f4cc489f583394be4))
- (ci) update mise lockfile ([52b0aba](https://github.com/y-miyazaki/config/commit/52b0abadc2d6d1dc7f854d1ddffa15ca846d9d64))
- (ci) update mise lockfile ([0609598](https://github.com/y-miyazaki/config/commit/060959828c319398fec658897aa42d76d33e1b36))
- (ci) update apm lockfile ([17ca4b5](https://github.com/y-miyazaki/config/commit/17ca4b5e52214b8a27a667d613a7562abf2f64d3))
- update CHANGELOG with recent fixes, enhancements, and dependency updates ([400b92f](https://github.com/y-miyazaki/config/commit/400b92f230b32d7c38b769e93f67c12739632d89))
- (ci) update mise lockfile ([51f332a](https://github.com/y-miyazaki/config/commit/51f332a0ab794c2bb0410f70ded8c8e28938d8d5))
- enhance Go test scripts to report unpaired changed files without corresponding tests; update documentation for clarity ([90488f5](https://github.com/y-miyazaki/config/commit/90488f54dd4d900edead7a44deb18c0197176d4a))
- (ci) update mise lockfile ([d34e08b](https://github.com/y-miyazaki/config/commit/d34e08ba70d9f0fbb21bba28b655f096a23890e1))
- (loop) update state [skip ci] ([be9d2b8](https://github.com/y-miyazaki/config/commit/be9d2b89f888d98844a5e6ae34b2e3de4b94b6ba))
- fixed settings. ([d8b76c2](https://github.com/y-miyazaki/config/commit/d8b76c23be25f9d85f467acdceb7225773668dd0))
- align pins to v1.12.2 (9b82ebc) ([efc7c5f](https://github.com/y-miyazaki/config/commit/efc7c5f86704cc428ce7501b06adb2fac45a4a02))

#### Dependencies

- (mise) Update dependency github:microsoft/waza to v0.42.2 (#1524) ([1d37ba8](https://github.com/y-miyazaki/config/commit/1d37ba88a135bcbe63b052174888655b70e57bb0))
- (github-actions) Update actions/setup-node action to v7.2.0 (#1527) ([06a3c7c](https://github.com/y-miyazaki/config/commit/06a3c7c5547e0f4ccc714411e878b29b80dce478))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.336 (#1519) ([ea733ac](https://github.com/y-miyazaki/config/commit/ea733acd4c3daf176745aa18bcd66eccd54ae9a9))
- (mise) Update dependency claude to v2.1.336 (#1523) ([b2af222](https://github.com/y-miyazaki/config/commit/b2af222eef94e42611ff2d0ba1f5eb91395f1825))
- (mise) Update dependency npm:prettier to v3.10.2 (#1525) ([3805b18](https://github.com/y-miyazaki/config/commit/3805b18b65e05a8d5f3c9428d7aec1cc7cf13ecb))
- (mise) Update dependency aqua:bufbuild/buf to v1.76.0 (#1529) ([7d022c0](https://github.com/y-miyazaki/config/commit/7d022c0b8529161fe59b4ead7bf40493582d2f73))
- (mise) Update dependency npm:cspell to v10.7.0 (#1531) ([e46e7a8](https://github.com/y-miyazaki/config/commit/e46e7a83640fbc9ca96b0d92333161cb3f028a66))
- (mise) Update dependency aqua:koalaman/shellcheck to v0.12.0 (#1530) ([2f1e215](https://github.com/y-miyazaki/config/commit/2f1e215686c2c7d22a363e6ad2f7e3922089bc80))
- (github-actions) Update reviewdog/action-shellcheck action to v1.36.0 (#1528) ([1faa14f](https://github.com/y-miyazaki/config/commit/1faa14f6cb07b8ba21fe8cbed5553e6951c4c89f))
- (pre-commit-config-tool-version) Update dependency sqlfluff/sqlfluff to v4.6.0 (#1533) ([d45b89a](https://github.com/y-miyazaki/config/commit/d45b89a95a271e33db5bcc97b7dac9de530a7201))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.14.1 (#1532) ([75ef15e](https://github.com/y-miyazaki/config/commit/75ef15edb4e133919d524a1ed377bdb8f185d97a))
- (pre-commit-config-tool-version) Update dependency antonbabenko/pre-commit-terraform to v1.109.6 (#1526) ([aaaf41b](https://github.com/y-miyazaki/config/commit/aaaf41b42b3ef9c55e8a11baf3666a3036466ca4))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.120 (#1522) ([1af195e](https://github.com/y-miyazaki/config/commit/1af195e957b7a34420a507a5a647d61cfd045493))
- (github-actions) Update astral-sh/setup-uv action to v10.4.2 (#1521) ([24a6eff](https://github.com/y-miyazaki/config/commit/24a6eff2969ab0b4eca3a47c09806f399a74a589))
- (github-actions-tool-version) Update mise to v2026.12.2 (#1520) ([c42acc2](https://github.com/y-miyazaki/config/commit/c42acc2fcbd6354f01bf00ae656a5aa721d7c0ef))
- (ecspresso) Update ecspresso to v3.0.1 (#1516) ([1ad7da7](https://github.com/y-miyazaki/config/commit/1ad7da76a7df6edfb61fefd21f2468cef9217636))
- (apm-mcp) Update dependency awslabs.aws-pricing-mcp-server to v1.1.3 (#1518) ([d5e2da8](https://github.com/y-miyazaki/config/commit/d5e2da8703571c0d37c9259c6b30cbe5cc86cbb2))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.3 (#1517) ([69f39ca](https://github.com/y-miyazaki/config/commit/69f39ca13e7f29f136ccb0ddb835229191c1e7e0))
- (apm) Update apm to v0.39.4 (#1515) ([6dd92fa](https://github.com/y-miyazaki/config/commit/6dd92fa36910b4de96e41c8be178777986796cc5))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.119 (#1514) ([8086572](https://github.com/y-miyazaki/config/commit/808657297ef384eee2542c6dcabef01145289151))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.2 (#1513) ([ee21d00](https://github.com/y-miyazaki/config/commit/ee21d00d32aabce4ffe3c421d45225f0b3e5138e))

## [1.12.2] - 2026-12-09

### Changed

- align pins to v1.12.2 (9b82ebc) ([efc7c5f](https://github.com/y-miyazaki/config/commit/efc7c5f86704cc428ce7501b06adb2fac45a4a02))
- finalize all pins v1.12.2 (4ab5882) ([9b82ebc](https://github.com/y-miyazaki/config/commit/9b82ebc60914c05f631ebed67b0b60d4b96276bc))
- pin all to release v1.12.2 (41d4603) ([4ab5882](https://github.com/y-miyazaki/config/commit/4ab58822967a38d91052d57db750d413fede5a98))
- pin all to v1.12.2 (4f76ee2) ([41d4603](https://github.com/y-miyazaki/config/commit/41d46034c4fcc220c70451b915a243e592fefb0e))
- (ci) update mise lockfile ([0023c60](https://github.com/y-miyazaki/config/commit/0023c60c7bf865e8006842367dfeb26bd2492be3))
- (ci) update mise lockfile ([605e97f](https://github.com/y-miyazaki/config/commit/605e97f6c7e3b45944c5873ddadaed2fab16806b))
- (ci) update mise lockfile ([25f2e8c](https://github.com/y-miyazaki/config/commit/25f2e8cd0ed9a87179a45f76c880279d534b1ed7))

#### Dependencies

- (mise) Update dependency aqua:jdx/usage to v7.5.0 (#1508) ([4f76ee2](https://github.com/y-miyazaki/config/commit/4f76ee238573ce9210440f4fd99b9ee0f8c5c676))
- (apm) Update apm to v0.39.3 (#1498) ([775121f](https://github.com/y-miyazaki/config/commit/775121f9e9510b3863675ef7670315c0c9e3c8de))
- (mise) Lock file maintenance (#1512) ([41072a7](https://github.com/y-miyazaki/config/commit/41072a7591988eab06a720de5a76f716bd3d34fd))
- (trivy) Update trivy to v0.77.0 (#1511) ([391a44b](https://github.com/y-miyazaki/config/commit/391a44b2281d65457487a0781ca645b1a6ddc55c))
- (github-actions) Update jdx/mise-action action to v5.5.0 (#1507) ([8857c1f](https://github.com/y-miyazaki/config/commit/8857c1fca11d18f9e5371c878d5e47fc414c81a3))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.11.2 (#1510) ([3558518](https://github.com/y-miyazaki/config/commit/3558518cff9598e65b42d87afcfa41d862161c25))
- (mise) Update dependency aqua:mvdan/sh to v3.15.0 (#1509) ([9ca9ee7](https://github.com/y-miyazaki/config/commit/9ca9ee701822685ca76d362ee6719348f5db73c0))
- (github-actions-tool-version) Update mise to v2026.12.0 (#1506) ([8aa700e](https://github.com/y-miyazaki/config/commit/8aa700e4288fdfc79758b9530696e7d241e1be49))
- (uv) Update uv to v0.13.12 (#1505) ([2c60e8b](https://github.com/y-miyazaki/config/commit/2c60e8bde79b4a529785d7890999561a9ff99c68))
- (mise) Update dependency claude to v2.1.334 (#1504) ([8232929](https://github.com/y-miyazaki/config/commit/82329296f86a0e660b36ef2ed56d2b29f01c257b))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.1 (#1503) ([410e370](https://github.com/y-miyazaki/config/commit/410e370cccdd3c7a2b2e443382559bd222b04f37))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.118 (#1502) ([80b153c](https://github.com/y-miyazaki/config/commit/80b153cf60280d087910442b31013df288399c60))
- (github-actions-tool-version) Update ecschedule to v0.21.3 (#1501) ([62529da](https://github.com/y-miyazaki/config/commit/62529dadb7e9036232bb0bb5c68f7f05c15571fd))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.334 (#1499) ([6720c9b](https://github.com/y-miyazaki/config/commit/6720c9b836bd7c286d743d4a1972373310d02f4d))

## [1.12.1] - 2026-12-09

### Changed

- align pins to v1.12.1 (04d2c06) ([061ce3f](https://github.com/y-miyazaki/config/commit/061ce3f972c5a079609a7ce72e8aae76c88518db))
- finalize all pins v1.12.1 (2d25ddb) ([04d2c06](https://github.com/y-miyazaki/config/commit/04d2c065fb58f38c6eb15c25791f43308b2d28eb))
- pin all to release v1.12.1 (b7be91f) ([2d25ddb](https://github.com/y-miyazaki/config/commit/2d25ddbf6bb1467e780d27a64481ac1ddc4da432))
- pin all to v1.12.1 (82532f0) ([b7be91f](https://github.com/y-miyazaki/config/commit/b7be91f1ab69976e4a9f10ed51b25f227a102392))
- (ci) update tool checksums and add script for automated updates ([82532f0](https://github.com/y-miyazaki/config/commit/82532f059728af2b27db19a1b03713e2ceece81c))
- (ci) update apm lockfile ([3cdcc18](https://github.com/y-miyazaki/config/commit/3cdcc1801ce5ed4525451e9b83eb60ab4ca805e8))
- (ci) update mise lockfile ([ba29cf5](https://github.com/y-miyazaki/config/commit/ba29cf5a611142593046a4352bc4e0c9063a0355))

#### Dependencies

- (github-actions) Update astral-sh/setup-uv action to v10.4.1 (#1500) ([3de371a](https://github.com/y-miyazaki/config/commit/3de371aeb25a6c6a4933ae147f6a1539caa2570e))
- (apm-mcp) Update dependency mcp-proxy to v0.15.2 (#1497) ([9dd34db](https://github.com/y-miyazaki/config/commit/9dd34db8b9f635b45db0898feeea31340ed95be7))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.6.6 (#1496) ([03fc40f](https://github.com/y-miyazaki/config/commit/03fc40f0be12690d48e788db40a15a09da97575b))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.9.2 (#1495) ([5961994](https://github.com/y-miyazaki/config/commit/59619947132f32b765dc9d0fb6afb02674dedc37))
- (mise) Update dependency aqua:aws/aws-cli to v2.43.0 (#1493) ([9bae4f6](https://github.com/y-miyazaki/config/commit/9bae4f62b19040af19e882eb726eda6d564f0a11))
- (mise) Lock file maintenance (#1494) ([8a9593c](https://github.com/y-miyazaki/config/commit/8a9593c9aa07d977e7c950caf640accb3a526492))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.6.3 (#1492) ([b6001e6](https://github.com/y-miyazaki/config/commit/b6001e6aefb560c2049f595f3f1489c2c1c61faa))
- (github-actions-tool-version) Update dependency @anthropic-ai/claude-code to v2.1.333 (#1489) ([e243bbe](https://github.com/y-miyazaki/config/commit/e243bbe711c3ccb2432127a21329d355a3d30fc9))
- (github-actions) Update aws-actions/configure-aws-credentials action to v6.3.2 (#1490) ([4f63d18](https://github.com/y-miyazaki/config/commit/4f63d1876904b0903fbd3ce7249478d65bed1657))
- (mise) Update dependency claude to v2.1.333 (#1491) ([5af01a1](https://github.com/y-miyazaki/config/commit/5af01a1f90e22a9bff036bf946fd7ed4ab1d5156))

## [1.12.0] - 2026-12-08

### Changed

- align pins to v1.12.0 (705e4c1) ([ade2d9f](https://github.com/y-miyazaki/config/commit/ade2d9f8351b9d0dca1d9e2c9664fa917e677e36))
- finalize all pins v1.12.0 (d44ed46) ([705e4c1](https://github.com/y-miyazaki/config/commit/705e4c1cffd57a2a7450ca61f99dc5f78fee1183))
- pin all to release v1.12.0 (33ceaa7) ([d44ed46](https://github.com/y-miyazaki/config/commit/d44ed462623eef468a3e3a3a0d18ef6d5f00fb24))
- pin all to v1.12.0 (37991a1) ([33ceaa7](https://github.com/y-miyazaki/config/commit/33ceaa74c3a23c2ee48ebef826bdd9a72e83121b))
- enhance AWS service control validation and ECS definitions scanning ([37991a1](https://github.com/y-miyazaki/config/commit/37991a1c170b0f3e5dbd2bc6833a4e1a246f59a1))
- clean up mise.lock and update CLAUDE documentation for workflow rules ([07fb360](https://github.com/y-miyazaki/config/commit/07fb3605eb27b03db1087d4ae7146e13e82a5389))
- (ci) update mise lockfile ([424270d](https://github.com/y-miyazaki/config/commit/424270d62c2fd0a9f2c2edfedf680c4f531c22f4))

#### Dependencies

- (apm-mcp) Update dependency awslabs.aws-documentation-mcp-server to v1.2.8 (#1488) ([1b5f45d](https://github.com/y-miyazaki/config/commit/1b5f45dd1847535b1d07edefddaa7b3fe0a65751))
- (pre-commit-config-tool-version) Update dependency renovatebot/pre-commit-hooks to v45.6.1 (#1487) ([3e4d9c9](https://github.com/y-miyazaki/config/commit/3e4d9c989a8f8b924783dd9722212cae5b15cfa0))
- (github-actions-tool-version) Update mise to v2026.11.16 (#1486) ([a5baac8](https://github.com/y-miyazaki/config/commit/a5baac8519c3597b69361c5cee22129552362296))
- (apm) Update apm to v0.39.2 (#1485) ([251e616](https://github.com/y-miyazaki/config/commit/251e616a95e8a0edb5207c3e1c5e274d105a2842))

## [1.11.10] - 2026-12-07

### Changed

- align pins to v1.11.10 (eba9b52) ([be8526e](https://github.com/y-miyazaki/config/commit/be8526e33f3667cd31381af36c01c0b47729a68e))
- finalize all pins v1.11.10 (e50be83) ([eba9b52](https://github.com/y-miyazaki/config/commit/eba9b5202b11c8af9542571ea05d10e47304dc54))
- pin all to release v1.11.10 (6cbfdca) ([e50be83](https://github.com/y-miyazaki/config/commit/e50be8376591d3f4820a28f3b5248125f688f747))
- pin all to v1.11.10 (4a037b3) ([6cbfdca](https://github.com/y-miyazaki/config/commit/6cbfdca218a79bcb5d840b0a2edcadc908d4c96c))
- (loop) refactor library loading and enhance function documentation ([4a037b3](https://github.com/y-miyazaki/config/commit/4a037b377aa9549ce406ecd71f24c6dcef0d566e))
- (gitleaks) add patterns for Terraform variable files and .terraform directories ([ecf5f45](https://github.com/y-miyazaki/config/commit/ecf5f452c9b9a57fcc337b647177b04f75daeb1b))
- (loop) require minimum BATS version 1.5.0 and enhance error logging ([a5cda98](https://github.com/y-miyazaki/config/commit/a5cda98bfe379948cffc0aad1a2d0aafd65e3937))
- (tests) remove redundant test and update test descriptions ([fbef707](https://github.com/y-miyazaki/config/commit/fbef707d4973b1485f112866f4e5d242ddb79534))

#### Dependencies

- (mise) Update dependency aqua:aws/aws-cli to v2.42.7 (#1484) ([64fa556](https://github.com/y-miyazaki/config/commit/64fa5566a748d32af06820a8976b0a339551808a))

## [1.11.9] - 2026-12-07

### Changed

- align pins to v1.11.9 (60d1c7a) ([bc9cfb4](https://github.com/y-miyazaki/config/commit/bc9cfb4a3adde1cc4ddbb4c4cf9744931945f432))
- finalize all pins v1.11.9 (1ff45d2) ([60d1c7a](https://github.com/y-miyazaki/config/commit/60d1c7a61a6285f4bb684687fdf7a99efcb83a04))
- pin all to release v1.11.9 (ce40a98) ([1ff45d2](https://github.com/y-miyazaki/config/commit/1ff45d2a820ce6efd1399bdb99f74d9a1d185b45))
- pin all to v1.11.9 (ec7207a) ([ce40a98](https://github.com/y-miyazaki/config/commit/ce40a9886cad6af093cb58f70de1f46bac40026b))
- (loop) enhance verifier_context handling by preventing large values from affecting child processes and improving context output management ([ec7207a](https://github.com/y-miyazaki/config/commit/ec7207a4bf114f40e215d5c5f075e50c50ab535e))
- align pins to v1.11.8 (36abca9) ([a202425](https://github.com/y-miyazaki/config/commit/a202425e030c8141e0f866c0bc432bee2c86bf81))

## [1.11.8] - 2026-12-07

## [1.11.7] - 2026-12-07

## [1.11.6] - 2026-12-03

## [1.11.5] - 2026-12-02

## [1.11.4] - 2026-11-30

## [1.11.3] - 2026-11-30

## [1.11.2] - 2026-11-29

## [1.11.1] - 2026-11-29

## [1.11.0] - 2026-11-29

## [1.10.5] - 2026-11-28

## [1.10.4] - 2026-11-28

## [1.10.3] - 2026-11-27

## [1.10.2] - 2026-11-27

## [1.10.1] - 2026-11-25

## [1.10.0] - 2026-11-25

## [1.9.16] - 2026-11-23

## [1.9.15] - 2026-11-20

## [1.9.14] - 2026-11-18

## [1.9.13] - 2026-11-17

## [1.9.12] - 2026-11-15

## [1.9.11] - 2026-11-15

## [1.9.10] - 2026-11-13

## [1.9.9] - 2026-11-12

## [1.9.8] - 2026-11-11

## [1.9.7] - 2026-11-11

## [1.9.6] - 2026-11-11

## [1.9.5] - 2026-11-11

## [1.9.4] - 2026-11-11

## [1.9.3] - 2026-11-10

## [1.9.2] - 2026-11-05

## [1.9.1] - 2026-10-30

## [1.9.0] - 2026-10-28

## [1.8.125] - 2026-10-18

## [1.8.124] - 2026-10-18

## [1.8.123] - 2026-10-18

### Added

- (loop) one delivery value, unified Meta and footer, single-post loop messages (#1015) ([35d7eae](https://github.com/y-miyazaki/config/commit/35d7eae213e20f11415032f5e8fdaf367f2350bc))
- (loop) add github-pr-review loop (first-pass evidence-backed PR review) (#989) ([8a2352d](https://github.com/y-miyazaki/config/commit/8a2352d373da9713a8ab6ba891f7fe53089fa7a5))
- (apm) add prettier hook to common-hooks packages (#991) ([da95ff7](https://github.com/y-miyazaki/config/commit/da95ff7a28915005657c32faca210342227cb885))

### Fixed

- (apm) run shfmt and prettier hooks after Edit as well as Write (#992) ([b9f136a](https://github.com/y-miyazaki/config/commit/b9f136a2a77366f2b7d8bf6f2b5f873381cb2ffa))

### Changed

- align pins to v1.8.123 (327f577) ([03671a8](https://github.com/y-miyazaki/config/commit/03671a852c31b83e9d728d3e7b17a53fa3a5e91f))
- finalize all pins v1.8.123 (af9324d) ([327f577](https://github.com/y-miyazaki/config/commit/327f5778c6eeb733921fb00970960c4acafb4bfe))
- pin all to release v1.8.123 (448fd41) ([af9324d](https://github.com/y-miyazaki/config/commit/af9324d94c342ef5a025c507982fd066403f2e4a))
- pin all to v1.8.123 (dc81105) ([448fd41](https://github.com/y-miyazaki/config/commit/448fd414009784554ce433ae7bd24e92c62c4c6b))
- (settings) enhance permissions and shell commands with git fetch and additional rules ([dc81105](https://github.com/y-miyazaki/config/commit/dc81105f4c719550d93f04682ba6f770930bf05f))
- (docs) update table formatting in CLAUDE.md and enhance settings.json with new edit rules ([554522e](https://github.com/y-miyazaki/config/commit/554522e9185e05eec3950a90d1dee07fc1e040ed))
- (settings) remove unused git commit command and clean up hooks ([726d4df](https://github.com/y-miyazaki/config/commit/726d4df74feb1ac528deee544579d055f77bd7ad))
- (ci) update mise lockfile ([98efd7f](https://github.com/y-miyazaki/config/commit/98efd7f8a0ac506c347fa1523ca89a4b25ca05fd))
- (loop) promote state for PR #980 [skip ci] ([3f4b1b3](https://github.com/y-miyazaki/config/commit/3f4b1b34f4e50a6545e9eea6bed8423d8f4f7e99))
- loop-automated update (attempt 1) (#980) ([c7639c1](https://github.com/y-miyazaki/config/commit/c7639c15540cba4a30c71dabec785420d4bedc5c))
- (loop) promote state for PR #977 [skip ci] ([a8aa2f6](https://github.com/y-miyazaki/config/commit/a8aa2f6a48fecd77d3ad02ca8932a399e3c885dd))
- loop-automated update (attempt 1) (#977) ([98ee783](https://github.com/y-miyazaki/config/commit/98ee783478e0e8cf9ac6a1c9aa26a0c7cfb233ea))
- (ci) update mise lockfile ([2eed372](https://github.com/y-miyazaki/config/commit/2eed372af024ddaeb5e82a6b6c19b95b0ce49e2d))

#### Dependencies

- (apm-mcp) Update dependency mcp-server-fetch to v2026.10.10 (#1013) ([74380ef](https://github.com/y-miyazaki/config/commit/74380ef07c221de21db4dbc30247d328298a0a29))
- (mise) Update dependency npm:prettier to v3.9.10 (#993) ([3b4fd72](https://github.com/y-miyazaki/config/commit/3b4fd724621e6173d0f945099a7f51d85e4721c5))
- (apm-mcp) Update dependency mcp-proxy to v0.13.0 (#995) ([5a39cfa](https://github.com/y-miyazaki/config/commit/5a39cfa5c4a03b0d40d626e6e4a791615c6ebef6))
- (apm-mcp) Update dependency mcp-compressor to v0.36.1 (#994) ([b9afb55](https://github.com/y-miyazaki/config/commit/b9afb55abfabb94f4ce500694af324b9b8d97cc1))
- (github-actions) Update astral-sh/setup-uv action to v10.3.0 (#987) ([25d4a79](https://github.com/y-miyazaki/config/commit/25d4a79c2122cd40538edaa57bfe5c41acb9d290))
- (uv) Update uv to v0.13.0 (#988) ([e779cdc](https://github.com/y-miyazaki/config/commit/e779cdcb1a56f5b578592d842e010a6727bf29d8))
- (mise) Update dependency github:microsoft/waza to v0.38.10 (#986) ([a0ea567](https://github.com/y-miyazaki/config/commit/a0ea567ce72faea531883190d6ec0f2d2c65bb3f))
- (mise) Update dependency aqua:aws/aws-cli to v2.37.12 (#985) ([31d858d](https://github.com/y-miyazaki/config/commit/31d858d7e7f2c856bae761c389194234d4616af9))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.3.0 (#979) ([96105a7](https://github.com/y-miyazaki/config/commit/96105a7c22c707b39617339d9a160e0eb3ccbee1))
- (apm-mcp) Update lean-ctx to v3.11.2 (#981) ([7ad2c1f](https://github.com/y-miyazaki/config/commit/7ad2c1fb9d39a0321281f156b982b9f1c8d96820))
- (mise) Update dependency aqua:aws/aws-sam-cli to v1.168.0 (#984) ([5ab7e51](https://github.com/y-miyazaki/config/commit/5ab7e51ffc9e806cc4f314de2205cd2d3702ba89))
- (github-actions-tool-version) Update mise to v2026.10.7 (#983) ([cdff9d0](https://github.com/y-miyazaki/config/commit/cdff9d064d495d0d66c0e0f3a6be9c3bdd7b05b5))
- (mise) Update dependency claude to v2.1.296 (#982) ([973b773](https://github.com/y-miyazaki/config/commit/973b77387fd5b4b293b2ea286a979d73becf3667))
- (apm-mcp) Update dependency mcp-compressor to v0.36.0 (#976) ([b79a73a](https://github.com/y-miyazaki/config/commit/b79a73a4f10a9b63f08747d93536e9d5d24cb0dc))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.95 (#978) ([fa84cd1](https://github.com/y-miyazaki/config/commit/fa84cd1f10f0d7b7b9fe836058ecffa3bba1b88d))

## [1.8.121] - 2026-10-16

### Added

- (terraform) add alphabetical argument order check and update module updater script ([77a925d](https://github.com/y-miyazaki/config/commit/77a925d1e2ad75d20f95b9657764ad4bc33b1a67))

### Changed

- align pins to v1.8.121 (5da13eb) ([7b02524](https://github.com/y-miyazaki/config/commit/7b02524f2e043c0fc6db110704feede73368b9f4))
- finalize all pins v1.8.121 (700752d) ([5da13eb](https://github.com/y-miyazaki/config/commit/5da13eb637a89cfa6d46d1a254ccb2463d87c4df))
- pin all to release v1.8.121 (01f7488) ([700752d](https://github.com/y-miyazaki/config/commit/700752d616fb90897969879bf28f69f113a63ba9))
- pin all to v1.8.121 (3d01505) ([01f7488](https://github.com/y-miyazaki/config/commit/01f7488c98e55399ecf05ee4e75066626842e38b))
- (ci) update mise lockfile ([9d2f4bb](https://github.com/y-miyazaki/config/commit/9d2f4bb4ba94282911dc72c03a41242dcc27397f))
- (ci) update mise lockfile ([a2c1bed](https://github.com/y-miyazaki/config/commit/a2c1bed667019fcc860d1d2c1f18046f89f21d12))
- (ci) update mise lockfile ([00f24d5](https://github.com/y-miyazaki/config/commit/00f24d533561ec109885f8b44636bf222933756f))
- (ci) update mise lockfile ([ec8c46c](https://github.com/y-miyazaki/config/commit/ec8c46c8b5fc2148c3c24d681767df88563794de))

#### Dependencies

- (github-actions) Update github/codeql-action action to v4.38.3 (#969) ([3d01505](https://github.com/y-miyazaki/config/commit/3d015056250b4c5192f501e2db46ff0a61debf20))
- (github-actions) Update reviewdog/action-suggester action to v1.26.2 (#970) ([6f46b40](https://github.com/y-miyazaki/config/commit/6f46b40444979a7fa7c3195517a2898e121e5af7))
- (apm-mcp) Update dependency mcp-compressor to v0.35.0 (#972) ([d7e899f](https://github.com/y-miyazaki/config/commit/d7e899fe62f1064579d4cfc3ab860f2029cebb03))
- (apm-mcp) Update lean-ctx to v3.11.0 (#973) ([2ee0c1d](https://github.com/y-miyazaki/config/commit/2ee0c1dff3e1179d4ead2e30005139547e8c4a5e))
- (github-actions) Update actions/setup-node action to v7.1.0 (#974) ([6789283](https://github.com/y-miyazaki/config/commit/67892838be6a0daf1998fcf9216e63adfdb08803))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.94 (#971) ([50267b3](https://github.com/y-miyazaki/config/commit/50267b3a58fd5152312ed1e988f447d6c16cb501))
- (github-actions-tool-version) Update mise to v2026.10.5 (#968) ([68fb5ff](https://github.com/y-miyazaki/config/commit/68fb5ffd7b054bda98fa91336165f296a060233a))
- (github-actions-tool-version) Update dependency golang/go to v1.27.2 (#967) ([358dc0c](https://github.com/y-miyazaki/config/commit/358dc0cfca1a01241ed1ae8a2fb77f897e5acfb8))
- (semgrep) Update semgrep to v1.180.0 (#962) ([bea1b04](https://github.com/y-miyazaki/config/commit/bea1b04e701f4cc57b8e6e6d68aabb1a3c85fd1e))
- (mise) Update dependency aqua:aws/aws-cli to v2.37.11 (#964) ([a01b2cc](https://github.com/y-miyazaki/config/commit/a01b2cc1ed7ac5b1e58ec4b1d5b9e33de63941b9))
- (uv) Update uv to v0.12.24 (#966) ([05e4799](https://github.com/y-miyazaki/config/commit/05e47994fbc1c7ec21b01bd07c0af6162d57c3db))
- (mise) Update dependency claude to v2.1.295 (#965) ([f8a98ee](https://github.com/y-miyazaki/config/commit/f8a98ee87953ddcff6944ed8c81b2f1df69cab8c))
- (mise) Update dependency claude to v2.1.294 (#963) ([1cae8b5](https://github.com/y-miyazaki/config/commit/1cae8b5f8a4dfdfc3ed214a950b65ddd1094ade2))

## [1.8.120] - 2026-10-15

### Changed

- align pins to v1.8.120 (fc71535) ([2527207](https://github.com/y-miyazaki/config/commit/25272077049a5f79d17d64eac77efdb7d9666e5d))
- finalize all pins v1.8.120 (ae27de4) ([fc71535](https://github.com/y-miyazaki/config/commit/fc7153542006aa1476d069debbd6e2b854463e8a))
- pin all to release v1.8.120 (8e04c61) ([ae27de4](https://github.com/y-miyazaki/config/commit/ae27de44ba0f96916e36d33b8489374536da7b73))
- pin all to v1.8.120 (d2e66f0) ([8e04c61](https://github.com/y-miyazaki/config/commit/8e04c6183a8026b1f6daee7e916b641e918e57fa))
- (ci) streamline Terraform initialization and caching logic ([d2e66f0](https://github.com/y-miyazaki/config/commit/d2e66f04291f4548033132e15dc1a08b4b48b0cb))
- (ci) update mise lockfile ([b37c556](https://github.com/y-miyazaki/config/commit/b37c5563b727001083270fe8de32201a71b274be))
- (ci) update mise lockfile ([02bb7d1](https://github.com/y-miyazaki/config/commit/02bb7d159d0cc77f687bd6349e5c3656419fdc9e))
- (ci) update mise lockfile ([f75dd20](https://github.com/y-miyazaki/config/commit/f75dd204a724cacc0ad18b67d5ab06e07ac1452c))
- (ci) update mise lockfile ([ea48680](https://github.com/y-miyazaki/config/commit/ea48680df06dfd8c05e6866ae5f5854c7e119080))

#### Dependencies

- (mise) Update dependency claude to v2.1.293 (#961) ([8ae0c10](https://github.com/y-miyazaki/config/commit/8ae0c109835f107c66f06bd2bd938df5040dc6b8))
- (github-actions-tool-version) Update mise to v2026.10.4 (#960) ([cd9791c](https://github.com/y-miyazaki/config/commit/cd9791c7ea7f06ed2e1405913a87928649504bc9))
- (apm-mcp) Update dependency @upstash/context7-mcp to v4.2.0 (#955) ([5a1e932](https://github.com/y-miyazaki/config/commit/5a1e9322e9a7897c9c74f56f06d17312b0d77b66))
- (mise) Update dependency aqua:aws/aws-sam-cli to v1.167.0 (#956) ([131cef9](https://github.com/y-miyazaki/config/commit/131cef9b3be121e7ad54e8f5e3c1756b47583e4d))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.93 (#958) ([ced0ace](https://github.com/y-miyazaki/config/commit/ced0ace93f1fb7e92ac4e2ebb9f06f8376a443ff))
- (github-actions-official) Update actions/upload-artifact action to v7.0.2 (#959) ([414a6b3](https://github.com/y-miyazaki/config/commit/414a6b3d19d35c10ed83add006cdc3412813921d))
- (github-actions-official) Update actions/download-artifact action to v8.0.2 (#957) ([84091de](https://github.com/y-miyazaki/config/commit/84091de3cf96f44a017e5605d13e7fe0d6622bba))
- (mise) Update dependency aqua to v2.64.0 (#950) ([da42ef1](https://github.com/y-miyazaki/config/commit/da42ef186668e7fb40a5518646d221c28ef96132))
- (mise) Update dependency pnpm to v11.28.5 (#952) ([b51b829](https://github.com/y-miyazaki/config/commit/b51b829eda831a944f024f616af76f7c2c47704b))
- (github-actions) Update aquaproj/aqua-installer action to v4.1.0 (#954) ([af04448](https://github.com/y-miyazaki/config/commit/af044480fa97bd8110e7a6a5dd1b39b7de167cdf))
- (mise) Update dependency aqua:aws/aws-cli to v2.37.10 (#953) ([e9b4711](https://github.com/y-miyazaki/config/commit/e9b4711e6261d4ef91a12f76946701a5008006cf))
- (mise) Update dependency claude to v2.1.292 (#951) ([d72839f](https://github.com/y-miyazaki/config/commit/d72839fe4815b98b905e47630046ffe34406931c))
- (mise) Update dependency aqua:jdx/usage to v6.12.1 (#949) ([a68cc9f](https://github.com/y-miyazaki/config/commit/a68cc9f1eb72114a2d96a1542a82ec481092e1f9))
- (mise) Update dependency pipx:headroom-ai to v0.40.0 (#948) ([0cc3af0](https://github.com/y-miyazaki/config/commit/0cc3af04cd8071be7ea5f983874e1cd0334472c8))
- (github-actions) Update jdx/mise-action action to v5.1.1 (#947) ([5476c71](https://github.com/y-miyazaki/config/commit/5476c71f747a338d7b4f6efc6c831a944668f24a))
- (mise) Update dependency claude to v2.1.291 (#946) ([9aecab9](https://github.com/y-miyazaki/config/commit/9aecab94926b4a23da8721310ed835b732ea0580))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.92 (#945) ([eec9237](https://github.com/y-miyazaki/config/commit/eec92378effaaa1ea2bf8e3f0d0eed725063daf2))

## [1.8.119] - 2026-10-13

### Changed

- (ci) update mise lockfile ([4364988](https://github.com/y-miyazaki/config/commit/4364988174f5a63c9e2a54ddc6ad3034e6e57130))
- update allowlist in CI workflow to include test directory ([b25cf60](https://github.com/y-miyazaki/config/commit/b25cf60abbed49d168984d547a472bb150bccfdc))

#### Dependencies

- (github-actions-tool-version) Update mise to v2026.10.3 (#944) ([550e2fd](https://github.com/y-miyazaki/config/commit/550e2fd7e9e1bf64c3bc13a2777978e2d702d56a))
- (mise) Update dependency pnpm to v11.28.5 (#943) ([454449d](https://github.com/y-miyazaki/config/commit/454449d036de9ad4baa1cad1d5f9b0a840abe63d))
- (mise) Update dependency github:microsoft/waza to v0.38.9 (#942) ([3222e22](https://github.com/y-miyazaki/config/commit/3222e22d96599f592e9d839d66c122a21d013563))
- (mise) Update dependency claude to v2.1.290 (#941) ([00ad821](https://github.com/y-miyazaki/config/commit/00ad8213e8838b3b126993da582c99925cb47f97))

## [1.8.118] - 2026-10-11

### Added

- (test-gap) add skill eval ([02e078c](https://github.com/y-miyazaki/config/commit/02e078ceb9cd386faf9fc7543b54c47beb0d6762))
- (test-gap) expose ledger to the checker via verifier_context ([d5d371d](https://github.com/y-miyazaki/config/commit/d5d371dc53db0df7c9e74a08f482f72649aac712))
- (test-gap) add loop caller workflow ([d0021b0](https://github.com/y-miyazaki/config/commit/d0021b0e2272b263ded7283374919b01725f3e8d))
- (test-gap) add SKILL.md, references, and PR body templates ([6ca19f7](https://github.com/y-miyazaki/config/commit/6ca19f7ce62a307df5ff6d70ab1c466ff790b3d5))
- (test-gap) add ledger update script ([2828bf9](https://github.com/y-miyazaki/config/commit/2828bf98f1e2aaafd77894456b10bd008f1a5b75))
- (test-gap) add thin detect script ([e5e34b2](https://github.com/y-miyazaki/config/commit/e5e34b2b6efb79d5f9813b6d43191863db773f83))

### Fixed

- (test-gap) align ledger rule, checker rubric, and Phase 1 scope with what the checker can see ([37f41a8](https://github.com/y-miyazaki/config/commit/37f41a841ab4a436d4115ea3e9d5d8a16b224cb5))
- (test-gap) resolve ledger base branch from the target and validate retention days ([c177f07](https://github.com/y-miyazaki/config/commit/c177f0759bd2fd7c84e7981b5736ecb50b067f29))
- (test-gap) align automation envelope with PR body contract ([cca09fb](https://github.com/y-miyazaki/config/commit/cca09fb843a0953893916de460d2fd7b8c26c499))
- (test-gap) keep ledger update exit-0 on all failure paths ([9d0bd2d](https://github.com/y-miyazaki/config/commit/9d0bd2dbe6da29fd1db9087d0282d03435f6e759))

### Changed

- align pins to v1.8.118 (41e4748) ([1366d55](https://github.com/y-miyazaki/config/commit/1366d559b3b31309f7d0cb360c42aa5bf72905c0))
- finalize all pins v1.8.118 (bc4a1fe) ([41e4748](https://github.com/y-miyazaki/config/commit/41e4748d29ae85324d581359f98a2fc6d89dadb3))
- pin all to release v1.8.118 (1bdf971) ([bc4a1fe](https://github.com/y-miyazaki/config/commit/bc4a1fe3f61371165e0051df8a2bc7739b7505a1))
- pin all to v1.8.118 (564af26) ([1bdf971](https://github.com/y-miyazaki/config/commit/1bdf97145260332a70afc030f7912b3e81c63d22))
- update Go version to 1.26.9 in batch and server modules, and refine .gitignore to exclude headroom files ([e8ddd29](https://github.com/y-miyazaki/config/commit/e8ddd2908295fc86bb43b67787a2f59d989a3d89))
- (apm) sync test-gap mirrors and lock after fix wave ([ce45e3c](https://github.com/y-miyazaki/config/commit/ce45e3c7cc40a9922e2875b188c40c70d15305c6))
- (test-gap) document checker limits, finalize env, Phase 1 scope, and circuit breaker reset ([f69a499](https://github.com/y-miyazaki/config/commit/f69a4994da92af6807b84a1dcb645db5a16ce334))
- (apm) update lockfile and regenerate cursor rules with apm 0.33.0 ([e8716f8](https://github.com/y-miyazaki/config/commit/e8716f8902f4e987523e7e9185c9b71db09feed7))
- (test-gap) sync installed skill ([42c95dc](https://github.com/y-miyazaki/config/commit/42c95dcb47909a207fbbd126c4951b5d8903926f))
- (test-gap) add workflow design and register the loop ([48ae225](https://github.com/y-miyazaki/config/commit/48ae2252f6cf9a22c47089dc59ef5730f214f02e))
- (apm) register test-gap in loop skill checks ([454b940](https://github.com/y-miyazaki/config/commit/454b94012888c8d5c4c846eb3dad9f5b4d53255d))
- (test-gap) sync skill scripts/lib ([3aad395](https://github.com/y-miyazaki/config/commit/3aad3951e009e9b8cf99b7f558392d7e25d640da))
- (test-gap) add ledger update contract tests ([a275a00](https://github.com/y-miyazaki/config/commit/a275a00818457de6c0f7fb1b447f99c308bc749e))
- (test-gap) add spec, plan, and loop roadmap entry ([5216c77](https://github.com/y-miyazaki/config/commit/5216c77e0b6da9f99f20a5e4830a145c70997c4b))

## [1.8.117] - 2026-10-11

### Changed

- align pins to v1.8.117 (64feb80) ([1164286](https://github.com/y-miyazaki/config/commit/11642864be684bb6df7ddfd6ca3a7c32dec85d84))
- finalize all pins v1.8.117 (cf8e8a0) ([64feb80](https://github.com/y-miyazaki/config/commit/64feb80c9d7d1203b0ab775967fbeaeb39846451))
- pin all to release v1.8.117 (022c4b2) ([cf8e8a0](https://github.com/y-miyazaki/config/commit/cf8e8a09899a9f90bc20e8587ed30d203defa2df))
- pin all to v1.8.117 (735b93c) ([022c4b2](https://github.com/y-miyazaki/config/commit/022c4b288310ab79e994dba71ad06e576fbd4d37))
- (mise) update URLs and checksums for Claude code releases in mise.lock ([735b93c](https://github.com/y-miyazaki/config/commit/735b93ce6b41b21f2bfc7a6170b1b947c6c004a6))
- (loop) enhance loop actions with denylist handling and improve output validation ([f2338fe](https://github.com/y-miyazaki/config/commit/f2338fe4675212712d72f461b00f3f48751f4c74))
- (ci) update mise lockfile ([5f97041](https://github.com/y-miyazaki/config/commit/5f9704135c53948bac9c9661b05811efdd6b3d04))
- enhance documentation and refactor loop actions for clarity and consistency ([b6bafe9](https://github.com/y-miyazaki/config/commit/b6bafe93a6e15001c48cde372e4d9c5a557a8bab))
- update AGENTS.md with bug fix verification guidelines and update mise.lock with new URLs and checksums for Claude code releases ([2428d3e](https://github.com/y-miyazaki/config/commit/2428d3e62a2f42018529d4ceaed3d24afe066ffd))

#### Dependencies

- (mise) Update dependency claude to v2.1.289 (#940) ([234cbb5](https://github.com/y-miyazaki/config/commit/234cbb52ab1af26cd5986e572da9f70df9c67d17))

## [1.8.116] - 2026-10-10

### Changed

- align pins to v1.8.116 (16f5972) ([4eade15](https://github.com/y-miyazaki/config/commit/4eade155ab97438ab57652b920764b5fbc7de5d0))
- finalize all pins v1.8.116 (e536f07) ([16f5972](https://github.com/y-miyazaki/config/commit/16f5972345cfa022bf804156bb34a62dc2d85e1e))
- pin all to release v1.8.116 (be495a5) ([e536f07](https://github.com/y-miyazaki/config/commit/e536f07ae19d90476c0dbc7b96c1c216c7dfef48))
- pin all to v1.8.116 (4502bd8) ([be495a5](https://github.com/y-miyazaki/config/commit/be495a55344a59dfb613df173c6bc622067bfc12))
- (loop) remove obsolete state files for CI sweeper ([4394ccd](https://github.com/y-miyazaki/config/commit/4394ccdcac81a24bb7f7efb1a26ec8889cb13ca4))
- (ci) update mise lockfile ([2821b07](https://github.com/y-miyazaki/config/commit/2821b072efa89492256be609406fd25d1057fe6a))
- (loop) promote state for PR #936 [skip ci] ([977672f](https://github.com/y-miyazaki/config/commit/977672f53867237b7a744d9b4d48c49272fa3527))
- automated update (loop) (#936) ([0fc64cc](https://github.com/y-miyazaki/config/commit/0fc64cc64ea308014c6f1fbcf9d5005c447416e4))

#### Dependencies

- (mise) Update dependency pnpm to v11.28.4 (#939) ([0526a58](https://github.com/y-miyazaki/config/commit/0526a582f3224a2091c9c5218f1f12010dbc6733))
- (github-actions-tool-version) Update mise to v2026.10.1 (#938) ([2453145](https://github.com/y-miyazaki/config/commit/2453145e1cbb031dc1db6bb6da95492f3c0b800b))
- (uv) Update uv to v0.12.23 (#937) ([d5db37c](https://github.com/y-miyazaki/config/commit/d5db37cb6ec3671ee11e712598e3b7294cab3027))

## [1.8.115] - 2026-10-10

### Added

- (loop) implement loop meta block for entity comments ([0b69fbb](https://github.com/y-miyazaki/config/commit/0b69fbbea6020c0489776d206116f63ced778393))

### Changed

- align pins to v1.8.115 (6023dba) ([f4c3652](https://github.com/y-miyazaki/config/commit/f4c3652850605525290aa0a193799f04609949be))
- finalize all pins v1.8.115 (c9f1692) ([6023dba](https://github.com/y-miyazaki/config/commit/6023dba529619cbd7234c96e2e9aadfa05d6db3c))
- pin all to release v1.8.115 (90d01eb) ([c9f1692](https://github.com/y-miyazaki/config/commit/c9f169275c3bf20265f8a8d78050033c36d7947e))
- pin all to v1.8.115 (0b69fbb) ([90d01eb](https://github.com/y-miyazaki/config/commit/90d01ebb6d852cfb63ec89dac9038402d5b05c5d))
- (loop) clarify instructions for applying feedback in PR revisions ([8ac0d4f](https://github.com/y-miyazaki/config/commit/8ac0d4fc92641e35cf531a29dba76a49088b49a5))

## [1.8.114] - 2026-10-10

### Changed

- align pins to v1.8.114 (2cd91cc) ([d19dd7d](https://github.com/y-miyazaki/config/commit/d19dd7d5f8ccae2f45829a0ead94ba3349522bde))
- finalize all pins v1.8.114 (5b3ca3e) ([2cd91cc](https://github.com/y-miyazaki/config/commit/2cd91cc15440e23964dd2193cb950d20f0083c77))
- pin all to release v1.8.114 (3790919) ([5b3ca3e](https://github.com/y-miyazaki/config/commit/5b3ca3e20adc3ffde3dfeb1367163a259d08dc8d))
- pin all to v1.8.114 (1fffaaa) ([3790919](https://github.com/y-miyazaki/config/commit/3790919c648f99f52e00869c8e842a382a8ef552))
- (loop) enhance PR exclusion logic for bot authors ([1fffaaa](https://github.com/y-miyazaki/config/commit/1fffaaaccd3fde3f72b85927852590d370f576fe))

## [1.8.113] - 2026-10-10

### Changed

- align pins to v1.8.113 (a52fffa) ([3876e26](https://github.com/y-miyazaki/config/commit/3876e26414d5544e340f1d841f84a0cb4724a4f6))
- finalize all pins v1.8.113 (46644d8) ([a52fffa](https://github.com/y-miyazaki/config/commit/a52fffabc51768550f43c5ea35493f312d75e8b0))
- pin all to release v1.8.113 (fe987ef) ([46644d8](https://github.com/y-miyazaki/config/commit/46644d8c94d4b1d2d3c62a8b9a2ff8ee6a762486))
- pin all to v1.8.113 (6fc4f36) ([fe987ef](https://github.com/y-miyazaki/config/commit/fe987efbd92d04a03a8a341b15e38e053f7d7fe4))
- (loop) enhance intake gating for issue triage and PR revision workflows ([6fc4f36](https://github.com/y-miyazaki/config/commit/6fc4f36b0c833d96e4882911fdcd082a85f4c804))
- (loop) update denylist handling in ci-loop-agent tests ([fc7273a](https://github.com/y-miyazaki/config/commit/fc7273a3bd0caa017a6cc0836492cd1b4892010a))

## [1.8.112] - 2026-10-10

### Fixed

- (loop) require level instead of defaulting it to a write-capable mode ([148c7bc](https://github.com/y-miyazaki/config/commit/148c7bc4cc4b73b6084ec4d3bd89da6d7f2dc723))
- (loop) stop the checker approving branches it never reviewed ([4c7cf8a](https://github.com/y-miyazaki/config/commit/4c7cf8af4f1d880c9eeb70453e4ebaafb9973058))
- (agent) enhance grant_claude_workspace_trust to support relocated CLAUDE_CONFIG_DIR ([72d02fc](https://github.com/y-miyazaki/config/commit/72d02fc0a4fc323ace3f2d4bf04abad93fe3f241))

### Changed

- align pins to v1.8.112 (0507d0c) ([083d78b](https://github.com/y-miyazaki/config/commit/083d78b7f70d186d171f8c5a308e729a7b711f25))
- finalize all pins v1.8.112 (4751c53) ([0507d0c](https://github.com/y-miyazaki/config/commit/0507d0cd4a8b8528f20c3f3144786b75292ff319))
- pin all to release v1.8.112 (6885ad1) ([4751c53](https://github.com/y-miyazaki/config/commit/4751c530c3866af3b5e68fc46a73c2c951df004d))
- pin all to v1.8.112 (148c7bc) ([6885ad1](https://github.com/y-miyazaki/config/commit/6885ad1f0d6963f58a4281ef26be12a6dd771a6e))
- (loop) wire caller configuration straight to the agent ([adcc84e](https://github.com/y-miyazaki/config/commit/adcc84eb722ffd8e5a6245a90b940585bf870203))
- (loop) update denylist handling to use platform default and clarify documentation ([1790beb](https://github.com/y-miyazaki/config/commit/1790beb281aac78f42348951e2d1d45eab444368))
- (loop) promote state for PR #934 [skip ci] ([12ed4e8](https://github.com/y-miyazaki/config/commit/12ed4e8d434c9ec390b9de343db1207b73c0ce0c))
- loop-automated update (attempt 1) (#934) ([87646b2](https://github.com/y-miyazaki/config/commit/87646b272e1502da7af255d8292c07c13f2b9b15))
- flag App Runner EOL, note ECS Express Mode successor (#911) (#933) ([84e1e1b](https://github.com/y-miyazaki/config/commit/84e1e1bebefecb5c61f5db1797c1a83b21c9ff2e))

## [1.8.111] - 2026-10-10

### Added

- (loop) implement grant_claude_workspace_trust function to manage workspace trust and enhance permission rules ([b313751](https://github.com/y-miyazaki/config/commit/b31375152d2ed78c6679036bbee421aab5a2d67b))

### Changed

- align pins to v1.8.111 (12ec819) ([f0267d6](https://github.com/y-miyazaki/config/commit/f0267d64da0d2b198b508919c6584757f0c6b550))
- finalize all pins v1.8.111 (c77fb38) ([12ec819](https://github.com/y-miyazaki/config/commit/12ec819647128121975b5bd7861eff76818e16d2))
- pin all to release v1.8.111 (e858903) ([c77fb38](https://github.com/y-miyazaki/config/commit/c77fb383819ced6b3f418aa6260d7cd74cfedaf0))
- pin all to v1.8.111 (54aba41) ([e858903](https://github.com/y-miyazaki/config/commit/e858903cc783be07070cad5df79687ef685379ce))
- align pins to v1.8.111 (4c06e97) ([54aba41](https://github.com/y-miyazaki/config/commit/54aba41bbbd5332ea3c15158c3d0ce5ba7b1c2e3))
- finalize all pins v1.8.111 (9b22199) ([42a84d1](https://github.com/y-miyazaki/config/commit/42a84d16c1f0ecd8ce817786a4949762c2c83aab))
- pin all to release v1.8.111 (aab992d) ([a49b5db](https://github.com/y-miyazaki/config/commit/a49b5dbd615cf5ea9adc372282b4930e7ad2877e))
- pin all to v1.8.111 (4dd5731) ([4f291bb](https://github.com/y-miyazaki/config/commit/4f291bb3c6a43b2ecc4a7d88ea60c4b5f20f8c5c))
- (loop) clear_pending state for PR #932 [skip ci] ([60a914f](https://github.com/y-miyazaki/config/commit/60a914fc552ace125e450080fc1b7ed4dffd2387))
- (loop) promote state for PR #931 [skip ci] ([4104200](https://github.com/y-miyazaki/config/commit/41042000579bbf3edcb85b2db3051df172b55e19))
- loop-automated update (attempt 1) (#931) ([3c224df](https://github.com/y-miyazaki/config/commit/3c224df613419a70bb943dc0f0373db46c68ca09))
- (loop) promote state for PR #930 [skip ci] ([db11a19](https://github.com/y-miyazaki/config/commit/db11a191c74eb02aa9e5ff0f5ed87aae0e06212b))
- loop-automated update (attempt 1) (#930) ([bb3c3dc](https://github.com/y-miyazaki/config/commit/bb3c3dca9c433b4c0e99cc808d1ef8cd51481dfe))
- update shell command allowlists and enhance permission policy documentation ([12eee93](https://github.com/y-miyazaki/config/commit/12eee93e54735a7e3f939260dcef6132bbd1ac32))
- update URLs and checksums for Claude code releases in mise.lock; refine GitHub issue triage workflow ([3284546](https://github.com/y-miyazaki/config/commit/3284546e02641ea0f55755859f1fcd8d227d047a))

## [1.8.110] - 2026-10-10

### Added

- (renovate) enhance handling of CI commits and log summary ([0a92dc3](https://github.com/y-miyazaki/config/commit/0a92dc32df7bc210900475e75480b77d90dc9f4f))

### Fixed

- (loop) retry run log push instead of opening a pull request ([d418943](https://github.com/y-miyazaki/config/commit/d418943bee1379feab041ac2750e75188337ba48))

### Changed

- align pins to v1.8.110 (6523de3) ([05bfc5d](https://github.com/y-miyazaki/config/commit/05bfc5d91b0c9797afb0c237eb269984ec461dab))
- finalize all pins v1.8.110 (59c6228) ([6523de3](https://github.com/y-miyazaki/config/commit/6523de35e3ec346584eb575c2f276134aa138e04))
- pin all to release v1.8.110 (4a690fc) ([59c6228](https://github.com/y-miyazaki/config/commit/59c622802ae7647b51e5b43673cb1d8c5e412e01))
- pin all to v1.8.110 (63ce274) ([4a690fc](https://github.com/y-miyazaki/config/commit/4a690fcf33f3e98c952944c93f492b50807f9fc0))
- align pins to v1.8.110 (edd4ca5) ([f9be3a9](https://github.com/y-miyazaki/config/commit/f9be3a943c40f41047fcdc96f6ba6207a725e26c))
- finalize all pins v1.8.110 (17503e0) ([edd4ca5](https://github.com/y-miyazaki/config/commit/edd4ca52822f2f497c16b5289c5e9472ee00867d))
- pin all to release v1.8.110 (5838d4c) ([17503e0](https://github.com/y-miyazaki/config/commit/17503e098def751e227f80df87bd6d67ac97e72a))
- update permission rules and command allowlist ([a19b6f2](https://github.com/y-miyazaki/config/commit/a19b6f2d8185aeefe7c56b0ba5a7a3fd41772eb4))
- (ci) update mise lockfile ([daba7c6](https://github.com/y-miyazaki/config/commit/daba7c690acbd5e15428a51bb8d207fc98602a97))
- (ci) update mise lockfile ([a6fd4e1](https://github.com/y-miyazaki/config/commit/a6fd4e1bd9c117790db130b9d8a1d2adefcc379d))
- pin all to v1.8.110 (0a92dc3) ([5838d4c](https://github.com/y-miyazaki/config/commit/5838d4c94832e1e6c442f27e9e982dad2ce99382))
- update command allowlist in .claude/settings.json ([f4b92e7](https://github.com/y-miyazaki/config/commit/f4b92e7e15654ea17e1ade4a03cedf8d41b3ba9a))
- update shell command allowlist in configuration files ([6c7a827](https://github.com/y-miyazaki/config/commit/6c7a827bdb889c8bac6b761f9ebc816e91fac4fe))

#### Dependencies

- (docker) Update mcr.microsoft.com/devcontainers/go:1.26 Docker digest to 8b574a6 (#925) ([63ce274](https://github.com/y-miyazaki/config/commit/63ce2746fb0d69f42e49c80ea480a1f09c24d866))
- (github-actions) Update anchore/sbom-action action to v0.24.3 (#926) ([9e3876f](https://github.com/y-miyazaki/config/commit/9e3876faff019c0482fdc7fab260cef8ec927850))
- (github-actions) Update reviewdog/action-shellcheck action to v1.34.1 (#927) ([62f249f](https://github.com/y-miyazaki/config/commit/62f249fb8ac3b03689870ff852c6e7832b5b5e41))
- (github-actions-tool-version) Update mise to v2026.10.0 (#929) ([4e212b2](https://github.com/y-miyazaki/config/commit/4e212b2fe70fa9ac50b673fa72a2c7418e65a1d4))
- (terraform) Update terraform to v1.16.5 (#928) ([6e68460](https://github.com/y-miyazaki/config/commit/6e68460c1b6dd8a9772b9c74b838caaa9c4dc50a))
- (apm) Update apm to v0.33.0 (#921) ([2eed3c0](https://github.com/y-miyazaki/config/commit/2eed3c0633a50d753de013cba5335b83eebaeb18))
- (mise) Update dependency aqua:jdx/usage to v6.12.0 (#924) ([fc79d54](https://github.com/y-miyazaki/config/commit/fc79d54724379bf6718cc01e6f6a5d30026bf4c4))
- (mise) Update dependency aqua to v2.63.0 (#922) ([bee4c34](https://github.com/y-miyazaki/config/commit/bee4c3405d332ffdbf23543165c4a45f3dcfb57f))
- (mise) Update dependency aqua:aws/aws-cli to v2.37.9 (#923) ([efc6da6](https://github.com/y-miyazaki/config/commit/efc6da69750e9cfb045f98255e93a2890ae93585))
- (uv) Update uv to v0.12.22 (#920) ([4d3cbfd](https://github.com/y-miyazaki/config/commit/4d3cbfdc8c8ade8798f18b10339dda7e319e2e72))
- (mise) Update dependency claude to v2.1.288 (#919) ([1816572](https://github.com/y-miyazaki/config/commit/1816572a43b0bd177f6f46cd6166333b765ef533))
- (mise) Update dependency aqua:github/copilot-cli to v1.0.91 (#918) ([a7b94d1](https://github.com/y-miyazaki/config/commit/a7b94d11f80a8d5155c4ae1cced9f51b89be7af4))
- (goreleaser) Update goreleaser to v2.18.2 (#917) ([95ff1a1](https://github.com/y-miyazaki/config/commit/95ff1a13c1dd28c0ed3780dd2778711b904eb9fc))
- (docker) Update mcr.microsoft.com/devcontainers/go:1.26 Docker digest to 2681cb9 (#902) ([c219cb9](https://github.com/y-miyazaki/config/commit/c219cb95dde790e8c0c0014c0a5d8d8f6dcb465f))

## [1.8.109] - 2026-10-09

### Added

- (loop) implement usage session tracking for agent and checker roles ([1056b3a](https://github.com/y-miyazaki/config/commit/1056b3a4518cc1d2dfacf0c88567fc590bb9e0d8))

### Fixed

- (loop) reset consecutive failures to 0 in state-tech-debt.json ([b1ea71f](https://github.com/y-miyazaki/config/commit/b1ea71f18b3c65ed2042cd3267db583a2b5fdda1))

### Changed

- align pins to v1.8.109 (a3dc545) ([1fda616](https://github.com/y-miyazaki/config/commit/1fda616659aa0a39f4ee25114282ade89eec6cd5))
- finalize all pins v1.8.109 (83b2379) ([a3dc545](https://github.com/y-miyazaki/config/commit/a3dc545d5667c8c3987497f18637777204a56597))
- pin all to release v1.8.109 (816ca71) ([83b2379](https://github.com/y-miyazaki/config/commit/83b23799dc63e86ea7c7842eeebbd20ad8776071))
- pin all to v1.8.109 (1056b3a) ([816ca71](https://github.com/y-miyazaki/config/commit/816ca71e90bdd3b9ab9de28fd898cffe10fcfa38))
- (loop) promote state for PR #910 [skip ci] ([cfb1af1](https://github.com/y-miyazaki/config/commit/cfb1af168ff708202bd042f0183ebf95dd7797d4))
- loop-automated update (attempt 1) (#910) ([6c08ec9](https://github.com/y-miyazaki/config/commit/6c08ec9be9f1df6fd43111407b94d55638ea26c8))

## [1.8.108] - 2026-10-09

### Changed

- align pins to v1.8.108 (ba26b4a) ([4b1c9b6](https://github.com/y-miyazaki/config/commit/4b1c9b66cb16d2a8e47bdffe8cf0328af8290c11))
- finalize all pins v1.8.108 (901ce27) ([ba26b4a](https://github.com/y-miyazaki/config/commit/ba26b4a274a013866cc086d39e65fc4d33e3ed61))
- pin all to release v1.8.108 (12a98ec) ([901ce27](https://github.com/y-miyazaki/config/commit/901ce27571c7b76c089b963ff2c85fb1f57c2333))
- pin all to v1.8.108 (391d875) ([12a98ec](https://github.com/y-miyazaki/config/commit/12a98ece5d3fd6bc67992bf63b4427f6056ac5d0))
- (loop) assert record-skip logs every non-run ([391d875](https://github.com/y-miyazaki/config/commit/391d87540b62b2711a656aba584f96013d689671))
- (loop) promote state for PR #908 [skip ci] ([39210c0](https://github.com/y-miyazaki/config/commit/39210c0ac256fb5833d55d087d4ebd1c47cf0eab))
- loop-automated update (attempt 1) (#908) ([f90a242](https://github.com/y-miyazaki/config/commit/f90a2423976cabf9a69d8470f19fde7b7c6abd80))

#### Dependencies

- (github-actions) Update reviewdog/action-golangci-lint action to v2.10.2 (#903) ([011fd59](https://github.com/y-miyazaki/config/commit/011fd591be38d488f09258cd920a3e2f639bcb88))
- (semgrep) Update semgrep to v1.179.0 (#904) ([a2a2a90](https://github.com/y-miyazaki/config/commit/a2a2a90d71e0843d198f1e03072c9c295ea9c28b))

## [1.8.107] - 2026-10-09

### Fixed

- (loop) budget on reported cost, record cache tokens separately ([7768167](https://github.com/y-miyazaki/config/commit/77681675136219cae4e262b1c6880768fea73b09))
- (loop) raise checker turn budget to 100 ([cf09cf9](https://github.com/y-miyazaki/config/commit/cf09cf99a5718c5a44cbafe184ba492712c40141))
- (loop) measure claude token usage and raise maker turn budgets to 100 ([ac9caec](https://github.com/y-miyazaki/config/commit/ac9caeca7e349a4f12587b936b5c670275c5b7f7))
- (loop) raise docs-updater maker turn budget to 40 ([b1b74bd](https://github.com/y-miyazaki/config/commit/b1b74bdb86a501f6a5383e85fc326ec2e605f85e))

### Changed

- align pins to v1.8.107 (d4f6ae4) ([6e60e42](https://github.com/y-miyazaki/config/commit/6e60e42405404fe1990482a7cb122d3bb97602e7))
- finalize all pins v1.8.107 (0438e32) ([d4f6ae4](https://github.com/y-miyazaki/config/commit/d4f6ae4d4b8fdae840b0c35a5d0a61d79aefa149))
- pin all to release v1.8.107 (83f033b) ([0438e32](https://github.com/y-miyazaki/config/commit/0438e328f80f5eab1415a937198ff297719b74cc))
- pin all to v1.8.107 (7768167) ([83f033b](https://github.com/y-miyazaki/config/commit/83f033bcd19e9dd36983abd98be01a74c966f18f))
- (loop) size per-loop daily token budgets for measured usage ([7b99f93](https://github.com/y-miyazaki/config/commit/7b99f93e0c6e76221222f4f6a3e6ee2c27747220))
- (loop) reset docs-updater circuit breaker and widen daily runs ([90ce888](https://github.com/y-miyazaki/config/commit/90ce88824a1c55a61b9941b69dcc18ef0d5e1d27))
- (loop) raise docs-updater daily run budget to 5 ([79b10c5](https://github.com/y-miyazaki/config/commit/79b10c5701722359fe0b0a4642493967995781df))
- (loop) enhance commit detection for loop maintenance and update agent script to handle detect JSON path ([a7337d2](https://github.com/y-miyazaki/config/commit/a7337d2d2c8bf00be85c1bc4a801502fd9598ce9))

## [1.8.106] - 2026-10-09

### Changed

- Align pins to v1.8.106 (31327bf) ([0bf7b0b](https://github.com/y-miyazaki/config/commit/0bf7b0b055aaf258e3a74773363fc4794dc128de))
- Finalize all pins v1.8.106 (ecdb3d1) ([31327bf](https://github.com/y-miyazaki/config/commit/31327bf6a3beb5f39af19d192a70db75ae60e29a))
- Pin all to release v1.8.106 (116a9cc) ([ecdb3d1](https://github.com/y-miyazaki/config/commit/ecdb3d1a5e417edcb4e6106832a2472b8338f181))
- Pin all to v1.8.106 (47c3169) ([116a9cc](https://github.com/y-miyazaki/config/commit/116a9cc61ae04a08503eac92f6f39fcd7229446e))
- Replace npx with direct CLI calls in agent.sh and enhance install.sh to register npm package bindir in GITHUB_PATH (loop) ([47c3169](https://github.com/y-miyazaki/config/commit/47c316901d42faed8e5d19de01059cf7a47f8bdb))
- Reset consecutive failures in state-docs-updater.json (loop) ([0e24ed3](https://github.com/y-miyazaki/config/commit/0e24ed3a1b8fecf9dc550629e8897352cf0bfedd))
- Update mise lockfile (ci) ([f4ef35b](https://github.com/y-miyazaki/config/commit/f4ef35b9a98c43596898502d82527f1ddcc6fc4e))
- Update mise.lock with new Claude model URLs and checksums for version 2.1.270 ([a1b1af2](https://github.com/y-miyazaki/config/commit/a1b1af2ff7636150cefd8cd359f5a8546c965665))

#### Dependencies

- Update trivy to v0.75.0 (#905) (trivy) ([6bbfecd](https://github.com/y-miyazaki/config/commit/6bbfecd60c8cab5b90127f134fc843dc7f915ef1))

## [1.8.105] - 2026-10-09

### Changed

- Align pins to v1.8.105 (3aedbf9) ([1798d73](https://github.com/y-miyazaki/config/commit/1798d73692c505f65180d7e5c2f182c43cbe596f))
- Finalize all pins v1.8.105 (6f2294e) ([3aedbf9](https://github.com/y-miyazaki/config/commit/3aedbf979f40b7e3a90188d550d93c587dff65f4))
- Pin all to release v1.8.105 (04a8586) ([6f2294e](https://github.com/y-miyazaki/config/commit/6f2294eca214f1f46e9c140d3e3cd185449107b3))
- Pin all to v1.8.105 (4bc1590) ([04a8586](https://github.com/y-miyazaki/config/commit/04a85869452bc374c95ec297767cf623ec5d61f5))
- Update mise lockfile (ci) ([3267656](https://github.com/y-miyazaki/config/commit/3267656a84055779021627d9d6dba8e64df1af65))

#### Dependencies

- Update jdx/mise-action action to v5.0.1 (#901) (github-actions) ([1fcb007](https://github.com/y-miyazaki/config/commit/1fcb007d0c344541e83e9941c155d93a9c9b01a1))
- Update ecschedule to v0.21.1 (#893) (github-actions-tool-version) ([014fccf](https://github.com/y-miyazaki/config/commit/014fccfd2dc0fdaedacb4631a34c9fb74584039c))
- Update reviewdog/action-golangci-lint action to v2.10.1 (#895) (github-actions) ([2f5cd0e](https://github.com/y-miyazaki/config/commit/2f5cd0ed63ae48aca7ced471ba203cb222d1fada))
- Update terraform-linters/setup-tflint action to v6.3.2 (#896) (github-actions) ([b017e88](https://github.com/y-miyazaki/config/commit/b017e88ae7de56a119a63a0671d83bb8fbe80ba5))
- Update dependency aqua:cli/cli to v2.102.0 (#900) (mise) ([3efc5aa](https://github.com/y-miyazaki/config/commit/3efc5aa3ff18bc94afbbee4e9f092ec0c3b8e820))
- Update dependency pnpm to v11.28.3 (#899) (mise) ([f86b352](https://github.com/y-miyazaki/config/commit/f86b35242dfd47e794988f0fd56264873423b7e9))
- Update dependency github:microsoft/waza to v0.38.8 (#898) (mise) ([2f5b493](https://github.com/y-miyazaki/config/commit/2f5b493e37af5b18da272c23d5c3f77614d2f149))
- Update dependency aqua:github/copilot-cli to v1.0.90 (#897) (mise) ([81f9bfd](https://github.com/y-miyazaki/config/commit/81f9bfd0a23c224eccd670a4ecfa79dff37bc195))
- Update mise to v2026.9.18 (#894) (github-actions-tool-version) ([5812230](https://github.com/y-miyazaki/config/commit/5812230b6599208d806a165e29552efa6451bd14))
- Update dependency awslabs.aws-documentation-mcp-server to v1.2.2 (#892) (apm-mcp) ([508ad06](https://github.com/y-miyazaki/config/commit/508ad06dbb094b744010eb35b9315f2111c47d38))

## [1.8.104] - 2026-10-06

### Changed

- Update mise.lock with checksums and URLs for Claude Code releases (mise) ([d85da0f](https://github.com/y-miyazaki/config/commit/d85da0f0c1c6d1c5b246e0b20d1c51e36d49e9a4))
- Update mise lockfile (ci) ([22385f7](https://github.com/y-miyazaki/config/commit/22385f7b0f85ef43afa49a876c887d3b50000930))
- Update mise lockfile (ci) ([3e59635](https://github.com/y-miyazaki/config/commit/3e59635ec44ae80356a650cc21ee5ffe208dce66))
- Update mise.lock with checksums and URLs for aws-cli and claude-code ([df19ceb](https://github.com/y-miyazaki/config/commit/df19ceba66af016f3de433e9be4f61bd8719284a))

#### Dependencies

- Update lean-ctx to v3.10.5 (#879) (apm-mcp) ([c14e8c8](https://github.com/y-miyazaki/config/commit/c14e8c8666d6edcea7eec23d8c0d20f0f1610707))
- Update ecschedule to v0.21.0 (#886) (github-actions-tool-version) ([203991e](https://github.com/y-miyazaki/config/commit/203991ee8bf61e008d8ccce4002bfde2d0c2f0df))
- Update dependency pipx:headroom-ai to v0.39.1 (#888) (mise) ([0f86535](https://github.com/y-miyazaki/config/commit/0f865356b432521efe6df91ba497162032779c6a))
- Update dependency pnpm to v11.28.2 (#889) (mise) ([bbd308a](https://github.com/y-miyazaki/config/commit/bbd308a8f53f5dff6a5a6e339b19e6e6f2d3ab6c))
- Update mise to v2026.9.16 (#881) (github-actions-tool-version) ([b68a8b7](https://github.com/y-miyazaki/config/commit/b68a8b7427ea4b842ca5e39a14547e771a981e8d))
- Update github/codeql-action action to v4.38.2 (#882) (github-actions) ([aaedea2](https://github.com/y-miyazaki/config/commit/aaedea25a87ac3ae4d9ad69d2f6a2dc64766f649))
- Update ecspresso to v2.8.7 (#880) (ecspresso) ([525803d](https://github.com/y-miyazaki/config/commit/525803db9bf007ca18d959583b0faacf5f4b10c0))
- Update dependency npm:prettier to v3.9.9 (#884) (mise) ([617f9c4](https://github.com/y-miyazaki/config/commit/617f9c461982a4ca9a15586236cb53b74a8bddbb))
- Update dependency mcp-compressor to v0.33.0 (#885) (apm-mcp) ([9dc127f](https://github.com/y-miyazaki/config/commit/9dc127f0b26eca1319c8fef4ef0f8d263af97e39))
- Update golangci-lint to v2.14.0 (#887) (golangci-lint) ([e8e1137](https://github.com/y-miyazaki/config/commit/e8e11373b18348f02a964b16a5ad4c261b9d381f))
- Update semgrep to v1.178.0 (#890) (semgrep) ([6b23224](https://github.com/y-miyazaki/config/commit/6b2322433e8dc8643ccb749bb87088d2fd52858e))
- Update jdx/mise-action action to v5 (#891) (github-actions) ([217f06c](https://github.com/y-miyazaki/config/commit/217f06cc115131c8c6d1289f0847887fae70d886))
- Update dependency aqua:github/copilot-cli to v1.0.89 (#883) (mise) ([9e92d80](https://github.com/y-miyazaki/config/commit/9e92d80ba74abddb25553bada372c993fa47954d))
- Update terraform to v1.16.4 (#878) (terraform) ([702eff2](https://github.com/y-miyazaki/config/commit/702eff282c0dc65613d2c033117d93adb0a6e1c8))
- Update dependency pipx:headroom-ai to v0.38.0 (#877) (mise) ([aacf383](https://github.com/y-miyazaki/config/commit/aacf3836419743703fad3660e05398159d8da174))
- Update uv to v0.12.18 (#876) (uv) ([bb5ad5a](https://github.com/y-miyazaki/config/commit/bb5ad5a4f2de62aa368c27de12334173967d13ed))
- Update dependency aqua:github/copilot-cli to v1.0.88 (#875) (mise) ([8b64509](https://github.com/y-miyazaki/config/commit/8b64509302236b5615d19e8629e86c0d307ecbd9))
- Update astral-sh/setup-uv action to v10.2.0 (#874) (github-actions) ([afd8a69](https://github.com/y-miyazaki/config/commit/afd8a693b04ab8b7015c841ce9d864a4e7e1b9db))
- Update dependency aqua:github/copilot-cli to v1.0.87 (#873) (mise) ([9bfa2cc](https://github.com/y-miyazaki/config/commit/9bfa2cc16edfd2fa886c84cb4a78b9552bcbe592))
- Update dependency aqua:aws/aws-cli to v2.36.50 (#872) (mise) ([7158e6f](https://github.com/y-miyazaki/config/commit/7158e6f960c1ea7f4dfc6ee173e2d9f78a10d697))

## [1.8.103] - 2026-09-28

### Changed

- Align pins to v1.8.103 (3c71cc2) ([0a71910](https://github.com/y-miyazaki/config/commit/0a7191047db6b0b054b05c21920b1beb2deb31bb))
- Finalize all pins v1.8.103 (ebfa05b) ([3c71cc2](https://github.com/y-miyazaki/config/commit/3c71cc203f50908c901c6f0917711152c328c36c))
- Pin all to release v1.8.103 (6b78b97) ([ebfa05b](https://github.com/y-miyazaki/config/commit/ebfa05bd6695322186580a8b0a14f73dc47d1137))
- Pin all to v1.8.103 (fc7cb07) ([6b78b97](https://github.com/y-miyazaki/config/commit/6b78b97df72c5037d4ef147d4f037306839175db))
- Append run log [skip ci] (#852) (loop) ([fc7cb07](https://github.com/y-miyazaki/config/commit/fc7cb079837493a215cacb068e09b26442ff52ec))
- Update mise lockfile (ci) ([edb1c4a](https://github.com/y-miyazaki/config/commit/edb1c4a305e8552556ecac833346fa8fad07acad))

#### Dependencies

- Update lean-ctx to v3.10.2 (#858) (apm-mcp) ([f4c6436](https://github.com/y-miyazaki/config/commit/f4c643698c74cdf9c2631caeeeb7294a9a97d986))
- Update dependency npm:prettier to v3.9.8 (#863) (mise) ([cbcf1c9](https://github.com/y-miyazaki/config/commit/cbcf1c9ca5eb393a460efbb273fbf83596dde9a7))
- Update dependency aqua:aws/aws-cli to v2.36.49 (#860) (mise) ([e6a34b5](https://github.com/y-miyazaki/config/commit/e6a34b50df3795039c67a156fcf34db66d98fea3))
- Update dependency npm:markdownlint-cli2 to v0.23.3 (#862) (mise) ([a5070ae](https://github.com/y-miyazaki/config/commit/a5070ae45a9b15ad605d8d5e0530e70323524af9))
- Update terraform to v1.16.3 (#865) (terraform) ([7d3738e](https://github.com/y-miyazaki/config/commit/7d3738e0d7e93fa9eb3c95f57214c56b923338c6))
- Update reviewdog/action-shellcheck action to v1.34.0 (#867) (github-actions) ([3052521](https://github.com/y-miyazaki/config/commit/305252123997b6419436880dba3bba527d9543bf))
- Update reviewdog/action-suggester action to v1.26.1 (#868) (github-actions) ([428833a](https://github.com/y-miyazaki/config/commit/428833a6f4b55f62b4291e64947ce13aa0d36b9e))
- Update dependency aqua:protocolbuffers/protobuf/protoc to v36.2 (#870) (mise) ([2818280](https://github.com/y-miyazaki/config/commit/2818280c0266e4971c32eb2088bd18944932e5bd))
- Update TFLint plugin terraform-linters/tflint-ruleset-aws to v0.49.0 (#871) (tflint) ([e5052cd](https://github.com/y-miyazaki/config/commit/e5052cd76f9c8c64afac81fef8913851a5f965fb))
- Update uv to v0.12.17 (#866) (uv) ([07f411b](https://github.com/y-miyazaki/config/commit/07f411b8f75f1d94cac20f2537907fed29ef2b74))
- Update dependency pnpm to v11.27.1 (#864) (mise) ([f2e60b8](https://github.com/y-miyazaki/config/commit/f2e60b83a6b41a1f0b093a6c11a3e2bc671ba077))
- Update dependency aqua:github/copilot-cli to v1.0.86 (#861) (mise) ([33d86ed](https://github.com/y-miyazaki/config/commit/33d86eddecf93d5c18403ea1a72a7d7c775da446))
- Update mise to v2026.9.12 (#859) (github-actions-tool-version) ([f48678f](https://github.com/y-miyazaki/config/commit/f48678fcf7343a1dc88a55265f868b884f0595a3))
- Update dependency mcp-compressor to v0.32.1 (#857) (apm-mcp) ([c406c76](https://github.com/y-miyazaki/config/commit/c406c7636fd1ea6af7aab2d2d6be0ba9ac2e795f))
- Update dependency github:DeusData/codebase-memory-mcp to v0.11.0 (#853) (mise) ([da6c234](https://github.com/y-miyazaki/config/commit/da6c234c5ef4ce13ee3511e46261f9be461b6a67))
- Update docker/setup-buildx-action action to v4.4.1 (#854) (github-actions) ([ee316a6](https://github.com/y-miyazaki/config/commit/ee316a690fada6a3224e35a37801a868a34c18b5))
- Update codecov/codecov-action action to v7.1.1 (#855) (github-actions) ([396ef1e](https://github.com/y-miyazaki/config/commit/396ef1eb60b42750b0c3746fda0c4f5b6efda23b))
- Update github/codeql-action action to v4.38.1 (#856) (github-actions) ([512901b](https://github.com/y-miyazaki/config/commit/512901b19111ff66c4e6af5b38d2d6c9e51925a1))

## [1.8.102] - 2026-09-23

### Changed

- Update checksums and URLs for AWS CLI and Claude releases (mise.lock) ([ae7d733](https://github.com/y-miyazaki/config/commit/ae7d73316510e815aaba199e58626c2a89ca8992))
- Update mise lockfile (ci) ([423d4b4](https://github.com/y-miyazaki/config/commit/423d4b40a5051cd28c510431b8cacd1117fda45d))
- Update mise lockfile (ci) ([98a1f74](https://github.com/y-miyazaki/config/commit/98a1f74721fcd2f560dd233e8896124c46b28639))
- Update checksums and URLs for AWS CLI and Claude releases (mise.lock) ([f09bf10](https://github.com/y-miyazaki/config/commit/f09bf10a357aaec2ae9ca29c0e30bc3f0b72ce76))
- Update mise lockfile (ci) ([2f013e3](https://github.com/y-miyazaki/config/commit/2f013e37503080b02f48766ef0e37d12407ab0b5))
- Update claude release URLs and checksums for v2.1.270 (mise.lock) ([b44497a](https://github.com/y-miyazaki/config/commit/b44497a2720617eb72058b65f7ccb14efe497a41))
- Update claude release URLs and checksums for v2.1.270 (mise.lock) ([196b9b7](https://github.com/y-miyazaki/config/commit/196b9b7dbfb36b2116944c123d0b3a34013d8de5))
- Update mise lockfile (ci) ([8d7a480](https://github.com/y-miyazaki/config/commit/8d7a480eb19dee4b5381a17de00f89fd1fe1a7f1))
- Update claude release URLs and checksums for v2.1.268 (mise.lock) ([ceeb5f1](https://github.com/y-miyazaki/config/commit/ceeb5f14222062f788f5af454b13c7e7e01464ee))
- Update mise lockfile (ci) ([9639d7f](https://github.com/y-miyazaki/config/commit/9639d7fcac11aa0031deca011e0809c9a1828db0))
- Update mise lockfile (ci) ([8c39668](https://github.com/y-miyazaki/config/commit/8c39668020cb6e15d648d977a8a2f0d10c39f6c8))

#### Dependencies

- Update codecov/codecov-action action to v7.1.0 (#847) (github-actions) ([fdd44a1](https://github.com/y-miyazaki/config/commit/fdd44a11ed9668033058809e81be4db59cd2fdf5))
- Update aws-actions/configure-aws-credentials action to v6.3.0 (#846) (github-actions) ([0d6f091](https://github.com/y-miyazaki/config/commit/0d6f0916e49172a4cd33d1a931e66f08633b284a))
- Update apm to v0.31.0 (#845) (apm) ([c9492c6](https://github.com/y-miyazaki/config/commit/c9492c6b0a103ff0038d10d8144c20b24a136532))
- Update docker/build-push-action action to v7.4.0 (#848) (github-actions) ([fa0433a](https://github.com/y-miyazaki/config/commit/fa0433a629f153b6fa4f4124c9c69f53c925fab4))
- Update docker/setup-buildx-action action to v4.4.0 (#849) (github-actions) ([79e640d](https://github.com/y-miyazaki/config/commit/79e640d8da5421d68769cdbbbb5c288f6be55fc5))
- Update docker/setup-qemu-action action to v4.4.0 (#850) (github-actions) ([1a1393c](https://github.com/y-miyazaki/config/commit/1a1393ceb0c261e3e17219422d5b13d31dd74142))
- Update dependency aqua:cli/cli to v2.101.0 (#851) (mise) ([0224e4c](https://github.com/y-miyazaki/config/commit/0224e4c8cf21cd9b9cc21e365a1bec170dd62357))
- Update uv to v0.12.15 (#844) (uv) ([8244596](https://github.com/y-miyazaki/config/commit/824459637a03da66b9a5ca9874e760d8ed2ab4fd))
- Update dependency aqua:aws/aws-cli to v2.36.46 (#843) (mise) ([9a7e7e5](https://github.com/y-miyazaki/config/commit/9a7e7e58cfa5624bfc0d39887dd45b05d44f7489))
- Update mise to v2026.9.9 (#842) (github-actions-tool-version) ([2a64243](https://github.com/y-miyazaki/config/commit/2a6424339e608662a2735b7cbd5a25f874a5057a))
- Update dependency @upstash/context7-mcp to v4.1.1 (#841) (apm-mcp) ([3eb56cf](https://github.com/y-miyazaki/config/commit/3eb56cfdaffe86fe82672c58a1f3fe5342d75786))
- Update dependency aqua:jdx/usage to v6.9.1 (#840) (mise) ([b84caf0](https://github.com/y-miyazaki/config/commit/b84caf0a8076936275634019c5a43dc325ed4c6c))
- Update mise to v2026.9.7 (#839) (github-actions-tool-version) ([7db2aff](https://github.com/y-miyazaki/config/commit/7db2affbead74c5597fb3dc78644140f4c7698b7))
- Update dependency aqua:aws/aws-cli to v2.36.44 (#838) (mise) ([a9ba7d8](https://github.com/y-miyazaki/config/commit/a9ba7d82c91ff4f386c3a019536327468af90ee3))
- Update dependency aqua:bufbuild/buf to v1.73.0 (#831) (mise) ([5703c0b](https://github.com/y-miyazaki/config/commit/5703c0bbdd8ce0f1c748f8e4a5c697d9c9fe631b))
- Update dependency pnpm to v11.27.0 (#833) (mise) ([fc03a69](https://github.com/y-miyazaki/config/commit/fc03a69bce0c33bd540b588181e93fa3135f9a8f))
- Update reviewdog/action-suggester action to v1.25.0 (#837) (github-actions) ([b7e3a72](https://github.com/y-miyazaki/config/commit/b7e3a720d3e674504fdbc54c353956a44b4b4bad))
- Update reviewdog/action-shellcheck action to v1.33.0 (#836) (github-actions) ([7b34b53](https://github.com/y-miyazaki/config/commit/7b34b53632b99225de78d01fb298db451f27c2f6))
- Update dependency @upstash/context7-mcp to v4.1.0 (#828) (apm-mcp) ([d492af1](https://github.com/y-miyazaki/config/commit/d492af12feca7e34dda6712e579adc8b705a84d6))
- Update astral-sh/setup-uv action to v10.1.0 (#829) (github-actions) ([4c819aa](https://github.com/y-miyazaki/config/commit/4c819aa2f999d42a02153161b93fbe33782aa281))
- Update github/codeql-action action to v4.38.0 (#830) (github-actions) ([c453605](https://github.com/y-miyazaki/config/commit/c4536050a7b497b18c7e909dbbcb760c4e85d45a))
- Update dependency aqua:jdx/usage to v6.9.0 (#832) (mise) ([2b71348](https://github.com/y-miyazaki/config/commit/2b713488f61f0fcd8e82b5bb0bc63bbb55fb6fe8))
- Update semgrep to v1.177.0 (#834) (semgrep) ([5281724](https://github.com/y-miyazaki/config/commit/5281724eabd162a2dc2c4032e4e8fe186c1292b4))
- Update dependency aqua:suzuki-shunsuke/pinact to v5 (#835) (mise) ([18678f3](https://github.com/y-miyazaki/config/commit/18678f33e64e6388d2c15dc79f51b2df6c9ad3a2))
- Update dependency claude to v2.1.270 (#827) (mise) ([0a87ae2](https://github.com/y-miyazaki/config/commit/0a87ae21b7c5eb66dfd7f7d318e906c95718cfb9))
- Update module go:github.com/go-delve/delve/cmd/dlv to v1.27.2 (#820) (mise) ([40271ea](https://github.com/y-miyazaki/config/commit/40271ead90dd16a67c445e5b10052c7f8bd92693))
- Update dependency aqua:aws/aws-sam-cli to v1.166.2 (#826) (mise) ([6650cc1](https://github.com/y-miyazaki/config/commit/6650cc1d69855eb68d6be71e3c86b3f210f5d4fa))
- Update mise to v2026.9.6 (#825) (github-actions-tool-version) ([825a664](https://github.com/y-miyazaki/config/commit/825a664ced636f538766e004975acddbdf7bd90b))
- Update uv to v0.12.13 (#822) (uv) ([80d9a16](https://github.com/y-miyazaki/config/commit/80d9a16bee4b849b09d748ae0a56c744959d58e1))
- Update dependency claude to v2.1.268 (#824) (mise) ([034f6f6](https://github.com/y-miyazaki/config/commit/034f6f6024d24387f628931804c89a0d39846bf2))
- Update mise to v2026.9.5 (#823) (github-actions-tool-version) ([8f37d94](https://github.com/y-miyazaki/config/commit/8f37d9403a1acc112960ddb536347882a837ccc5))
- Update dependency aqua:go-swagger/go-swagger to v0.36.6 (#821) (mise) ([1e1305c](https://github.com/y-miyazaki/config/commit/1e1305cfd7ccf10009849b6c96505faa302d63b4))
- Update dependency claude to v2.1.267 (#819) (mise) ([e01a705](https://github.com/y-miyazaki/config/commit/e01a705eb424ace7aefd968410e95178b78bebb3))
- Update mise to v2026.9.4 (#818) (github-actions-tool-version) ([8a8c32b](https://github.com/y-miyazaki/config/commit/8a8c32bc39d89d2b0fcebc8f43d96b94435810f8))
- Update actions/setup-java action to v6.0.1 (#817) (github-actions-official) ([0179c9f](https://github.com/y-miyazaki/config/commit/0179c9f877d4d81239b43927ff22b6e5006a3210))
- Update dependency mcp-compressor to v0.32.0 (#813) (apm-mcp) ([e3179f5](https://github.com/y-miyazaki/config/commit/e3179f5a7f62223d80b7cd60ef95e2e5c05ee7d1))
- Update dependency aqua:vektra/mockery to v3.8.0 (#814) (mise) ([27e3c2d](https://github.com/y-miyazaki/config/commit/27e3c2df05c78d9ab739a6fe8623e6670ddc0182))
- Update terraform to v1.16.2 (#816) (terraform) ([5d78a02](https://github.com/y-miyazaki/config/commit/5d78a0266fe8be93160ef5c54f84e14e91534294))
- Update dependency @upstash/context7-mcp to v4.0.7 (#815) (apm-mcp) ([ff415b0](https://github.com/y-miyazaki/config/commit/ff415b083c6b4c1d99e7bac1388c1efcc9f55025))
- Update uv to v0.12.11 (#811) (uv) ([e8ff5cf](https://github.com/y-miyazaki/config/commit/e8ff5cf44c59c80087d09bc2f9f205b3553673ec))
- Update zizmor to v1.30.1 (#812) (zizmor) ([7a7e3ad](https://github.com/y-miyazaki/config/commit/7a7e3ad88358cac4fb9a64f7d7e8f16db73b5495))
- Update zizmorcore/zizmor-action action to v0.6.4 (#809) (github-actions) ([dd2bf17](https://github.com/y-miyazaki/config/commit/dd2bf1746c7552264bbcc63e389a76cf884af291))
- Update dependency claude to v2.1.266 (#810) (mise) ([dd5dbd4](https://github.com/y-miyazaki/config/commit/dd5dbd42317dc06c0be16105e7b4f09b946cb014))
- Update mise to v2026.9.3 (#808) (github-actions-tool-version) ([4d0bb25](https://github.com/y-miyazaki/config/commit/4d0bb25546ad1d9cf086d84efe1549d3b415fabb))
- Update dependency awslabs.aws-pricing-mcp-server to v1.1.1 (#807) (apm-mcp) ([64e54ff](https://github.com/y-miyazaki/config/commit/64e54ff2d1229df2890519add1ab56e36de3d788))
- Update dependency awslabs.aws-documentation-mcp-server to v1.2.1 (#806) (apm-mcp) ([68e23ca](https://github.com/y-miyazaki/config/commit/68e23ca459a04736bb7c265af549b5e7625940c9))
- Update dependency @upstash/context7-mcp to v4.0.6 (#805) (apm-mcp) ([f04f019](https://github.com/y-miyazaki/config/commit/f04f0196becb04a3d4f5991d98ef0073d9908773))
- Update dependency aqua:mvdan/gofumpt to v0.12.0 (#803) (mise) ([c1cdc31](https://github.com/y-miyazaki/config/commit/c1cdc31c9d879e94ed48e199435e967c72b73306))
- Update mise to v2026.9.2 (#802) (github-actions-tool-version) ([4590d12](https://github.com/y-miyazaki/config/commit/4590d1257dbde2785ae8b97cb230ae9a90d11ac4))

## [1.8.101] - 2026-09-14

### Changed

- Update mise lockfile (ci) ([d4fa362](https://github.com/y-miyazaki/config/commit/d4fa362e4fae0121bd002e9487f3db3ca660a744))
- Update mise lockfile (ci) ([0e35890](https://github.com/y-miyazaki/config/commit/0e3589091968e4dee1a7a69d3568ec96441f43bc))
- Append run log [skip ci] (#800) (loop) ([7ee3570](https://github.com/y-miyazaki/config/commit/7ee3570ab096f3480c4f345d9b92b7c307a17744))
- Update mise lockfile (ci) ([3a9a2b5](https://github.com/y-miyazaki/config/commit/3a9a2b5db38b8abe008b3b259212da0a2c35ee7f))

#### Dependencies

- Update uv to v0.12.10 (#799) (uv) ([35e5900](https://github.com/y-miyazaki/config/commit/35e5900f80974da3f6d2a6449794c319d7c2f726))
- Update dependency github:DeusData/codebase-memory-mcp to v0.10.8 (#798) (mise) ([ef499d2](https://github.com/y-miyazaki/config/commit/ef499d26217296ef594bad24cb604990c41fad6b))
- Update dependency aqua to v2.62.3 (#795) (mise) ([e7e7279](https://github.com/y-miyazaki/config/commit/e7e727958f0bb18d272cf7e858d8079650928e01))
- Update dependency aqua:aws/aws-cli to v2.36.40 (#796) (mise) ([39ef25d](https://github.com/y-miyazaki/config/commit/39ef25d9e081648578a5f38a2305d7043abbdb01))
- Update dependency claude to v2.1.263 (#797) (mise) ([0bc4704](https://github.com/y-miyazaki/config/commit/0bc4704c737b710968fb5a888942960d7d22f99f))
- Update dependency python to v3.14.7 (#666) (mise) ([fb392af](https://github.com/y-miyazaki/config/commit/fb392afe0960c96f2fd9e6bef9363d31f3dc25a5))
- Update mcr.microsoft.com/devcontainers/go:1.26 Docker digest to 67b02c7 (#745) (docker) ([1284c15](https://github.com/y-miyazaki/config/commit/1284c15c4cee3ab273ac2c1015e3115587be0f9e))
- Update lean-ctx to v3.10.1 (#771) (apm-mcp) ([2075e35](https://github.com/y-miyazaki/config/commit/2075e3506ce169df6d611ff4c05f200d29ffbf41))
- Update Node.js to v24.21.0 (#775) (github-actions-tool-version) ([aa56226](https://github.com/y-miyazaki/config/commit/aa5622639262f8f36e60e08cbb13e96948920b67))
- Update dependency awslabs.aws-documentation-mcp-server to v1.2.0 (#769) (apm-mcp) ([0cc494c](https://github.com/y-miyazaki/config/commit/0cc494c63202184ab9a0bc99723bd1544443e569))
- Update goreleaser to v2.18.1 (#780) (goreleaser) ([03d4d03](https://github.com/y-miyazaki/config/commit/03d4d039b70298f1f05eb7e211cc1f22ee79cd55))
- Update docker/setup-buildx-action action to v4.3.0 (#776) (github-actions) ([963654b](https://github.com/y-miyazaki/config/commit/963654b629971631c4d946b26e7293f7a4ee03ee))
- Update dependency pnpm to v12 (#793) (mise) ([7afc25d](https://github.com/y-miyazaki/config/commit/7afc25db0c52e57995f28c12204e9877b594913c))
- Update dependency aqua:protocolbuffers/protobuf/protoc to v36 (#792) (mise) ([9e8663a](https://github.com/y-miyazaki/config/commit/9e8663a46c6d82a9aeb7a355ad8af53bd3b2c79a))
- Update semgrep to v1.176.1 (#787) (semgrep) ([1f4d142](https://github.com/y-miyazaki/config/commit/1f4d142658b2c44d1c9468dd26e5c3c849942a25))
- Update dependency npm:cspell to v10.2.2 (#784) (mise) ([459d66d](https://github.com/y-miyazaki/config/commit/459d66d095c397a7b122d3e6659aa83ab3afb395))
- Update dependency aqua:github/copilot-cli to v1.0.83 (#768) (mise) ([1fcf7d3](https://github.com/y-miyazaki/config/commit/1fcf7d3c0d97b36fe49f0f22af9e15f3588bb834))
- Update terraform to v1.16.1 (#788) (terraform) ([cf34991](https://github.com/y-miyazaki/config/commit/cf34991bec02b433df2b1696550dfd9167a3cfc3))
- Update dependency aqua:jdx/usage to v6 (#791) (mise) ([1d0c572](https://github.com/y-miyazaki/config/commit/1d0c5727a8d84befc83928d0fe2717fa3a751d00))
- Update zizmor to v1.30.0 (#789) (zizmor) ([9e4b933](https://github.com/y-miyazaki/config/commit/9e4b933af541fecbfa8a3bcbee6a8fcb72beaa86))
- Update actions/setup-java action to v6 (#790) (github-actions) ([70e7c62](https://github.com/y-miyazaki/config/commit/70e7c62fe54ec6daee4b486cc572618c83cf8122))
- Update dependency pnpm to v11.26.0 (#786) (mise) ([a0501f8](https://github.com/y-miyazaki/config/commit/a0501f8acca5024258ba616dc9af8629460dd423))
- Update dependency pipx:headroom-ai to v0.37.0 (#785) (mise) ([439903f](https://github.com/y-miyazaki/config/commit/439903f6d9fddd5ee270b86b8f9f5660c22cacc3))
- Update golangci-lint to v2.13.2 (#779) (golangci-lint) ([4519da3](https://github.com/y-miyazaki/config/commit/4519da3d91ea1c55c1a08024d000d1b31146a13a))
- Update dependency aqua:cli/cli to v2.100.0 (#782) (mise) ([8da1636](https://github.com/y-miyazaki/config/commit/8da16365dd549448b9c62e2d342a603d49f271c5))
- Update dependency aqua:aws/aws-sam-cli to v1.166.1 (#781) (mise) ([ac21955](https://github.com/y-miyazaki/config/commit/ac219559cfd378cf06dacf5b11cf5eae28049164))
- Update docker/setup-qemu-action action to v4.3.0 (#777) (github-actions) ([7bb4027](https://github.com/y-miyazaki/config/commit/7bb4027bc1b314e786fb17b840310e85578e034f))
- Update jdx/mise-action action to v4.3.0 (#778) (github-actions) ([94f737e](https://github.com/y-miyazaki/config/commit/94f737e0d2291fa121b56a6020261253ecc54847))
- Update apm to v0.30.0 (#772) (apm) ([bdcf833](https://github.com/y-miyazaki/config/commit/bdcf8330443d56814fd720f90e44187693386360))
- Update mise to v2026.9.1 (#774) (github-actions-tool-version) ([fefe85a](https://github.com/y-miyazaki/config/commit/fefe85aa9d2b9f5c302d6b419400e188dd65abdf))
- Update dependency golang/go to v1.27.1 (#773) (github-actions-tool-version) ([3345c32](https://github.com/y-miyazaki/config/commit/3345c32859f40c8212fd77da310e084e625278ba))
- Update dependency awslabs.aws-pricing-mcp-server to v1.1.0 (#770) (apm-mcp) ([09303fc](https://github.com/y-miyazaki/config/commit/09303fcc68d2b1fecf53e4989e99078ba1636846))
- Update zizmorcore/zizmor-action action to v0.6.3 (#767) (github-actions) ([d0f07a1](https://github.com/y-miyazaki/config/commit/d0f07a1c91e7c062c73ac5a8cdf83bb5048ba84c))
- Update terraform-linters/setup-tflint action to v6.3.1 (#766) (github-actions) ([a117256](https://github.com/y-miyazaki/config/commit/a1172561c9f995b7fd91a98ff6bd5f19ca883cb9))
- Update anchore/sbom-action action to v0.24.2 (#764) (github-actions) ([e7bddee](https://github.com/y-miyazaki/config/commit/e7bddeeb2197246d30033f8c1a285c7f876266d6))
- Update aws-actions/configure-aws-credentials action to v6.2.4 (#765) (github-actions) ([5b9a96f](https://github.com/y-miyazaki/config/commit/5b9a96fabd2cb8b59da865881ae653ea73eaa424))
- Update ecspresso to v2.8.6 (#762) (ecspresso) ([7f192e9](https://github.com/y-miyazaki/config/commit/7f192e9fbb4b74ee66287eec35c23aac8c98e0db))
- Update actions/deploy-pages action to v5.0.1 (#763) (github-actions-official) ([2a3cc49](https://github.com/y-miyazaki/config/commit/2a3cc4915a91dd3a05c86b628915f89b57654d50))
- Update dependency mcp-compressor to v0.31.10 (#761) (apm-mcp) ([4cf8a53](https://github.com/y-miyazaki/config/commit/4cf8a5345e617cb0558018a40a87c9170d8d899c))
- Update dependency @upstash/context7-mcp to v4.0.5 (#760) (apm-mcp) ([9393592](https://github.com/y-miyazaki/config/commit/9393592147e9815795c22e30bbc324d21fd5b10b))

## [1.8.100] - 2026-09-14

### Changed

#### Dependencies

- Update lean-ctx to v3.9.20 (#754) (apm-mcp) ([6161084](https://github.com/y-miyazaki/config/commit/6161084dd07868b76ba056e0717817347c266517))

## [1.8.99] - 2026-09-11

### Changed

- **APM package split (breaking):** Skills moved from monolithic `config-common` into forge packages (`config-github`, `config-loop`, `config-repo-maintenance`, `config-github-actions`). Consumers that only installed `common` must add the new packages they need; GitHub MCP moved from `config-common` to `config-github`.
- **repository_dispatch renames (breaking):** Loop GitHub workflows now listen for `loop-github-issue-autofix`, `loop-github-issue-triage`, and `loop-github-pr-revise` instead of `loop-issue-autofix`, `loop-issue-triage`, and `loop-pr-revise`. Update external dispatch callers before upgrading.
- **Guidelines sync:** `sync_guidelines_from_categories.pl` maps `github-actions-review` to `.apm/packages/github-actions/.apm/instructions/github-actions-workflow.instructions.md`.
- Remove unnecessary blank lines in validation scripts ([f95abf9](https://github.com/y-miyazaki/config/commit/f95abf9de3c9aa6416e58944c66261aba83ea861))
- Append run log [skip ci] (loop) ([7c10e14](https://github.com/y-miyazaki/config/commit/7c10e14618f21617667386f64750232ed97fb706))
- Update mise lockfile (ci) ([5361019](https://github.com/y-miyazaki/config/commit/5361019b5f0075194ff34172fd4e558b40efaf4f))
- Update validation scripts to include functions for validating PR numbers and repository slugs, and refactor port availability checks ([18f7ab0](https://github.com/y-miyazaki/config/commit/18f7ab012dcdf1811eb42e1f30bad8239d9a46dd))
- Append run log [skip ci] (loop) ([5cf947b](https://github.com/y-miyazaki/config/commit/5cf947bf25db1358ab8367ff15f769981c34ee87))
- Add checksum for linux-arm64 platform in aws-cli configuration ([0c05e61](https://github.com/y-miyazaki/config/commit/0c05e61a6e7769de821841ac53b8c93ca3106574))
- Append run log [skip ci] (loop) ([ee4621c](https://github.com/y-miyazaki/config/commit/ee4621c2ac098926e527ee906961c696e74cea4d))
- Update state [skip ci] (loop) ([0422afb](https://github.com/y-miyazaki/config/commit/0422afbbf1b3bd50145053dac06268c49ea03fd1))
- Update minimumReleaseAge in renovate configuration to 7 days ([86bb02f](https://github.com/y-miyazaki/config/commit/86bb02f9a5d34ffc8f298a944e7d8ff9a951951b))
- Update workflow references to local paths and add package rules in renovate configuration ([2e4f7b1](https://github.com/y-miyazaki/config/commit/2e4f7b1e79217aa13facf32ae1fc6979de6dce29))
- Append run log [skip ci] (#741) (loop) ([42390cd](https://github.com/y-miyazaki/config/commit/42390cdce3427b08007b085c49948d32066c734b))
- Update mise lockfile (ci) ([b2e717e](https://github.com/y-miyazaki/config/commit/b2e717ee83c1d91b7efcdfbca3e794ae2a520457))
- Refresh tool-comparison facts for Issue #737 (#739) ([802caf8](https://github.com/y-miyazaki/config/commit/802caf81d8627990c1a0029334ff7e8e2a576c9b))
- Promote state for PR #728 [skip ci] (loop) ([d1ae1f9](https://github.com/y-miyazaki/config/commit/d1ae1f9c0dd9c0f2f18fa1cc244cf3977141a9be))
- Loop-automated update (attempt 1) (#728) ([7bd9bdc](https://github.com/y-miyazaki/config/commit/7bd9bdc5fa77a540a2cf8a66f38305700335324c))
- Update mise lockfile (ci) ([3bc0e60](https://github.com/y-miyazaki/config/commit/3bc0e60e11810dd903930a156a2d4d03182540a7))

#### Dependencies

- Update dependency @upstash/context7-mcp to v4 (#667) (apm-mcp) ([98abeb3](https://github.com/y-miyazaki/config/commit/98abeb3d9f2f688ce8b0112866e6009f3fc247b0))
- Update dependency @upstash/context7-mcp to v3.2.4 (#490) (apm-mcp) ([b91471e](https://github.com/y-miyazaki/config/commit/b91471e00eec73d37f5dc5c3806de18bafaccfa0))
- Update github/codeql-action action to v4.37.9 (#755) (github-actions) ([0f74a61](https://github.com/y-miyazaki/config/commit/0f74a61f8478fdc6d984bd6deb937ef7901d4403))
- Update dependency github:microsoft/waza to v0.38.7 (#758) (mise) ([2594653](https://github.com/y-miyazaki/config/commit/259465314f43994dd636b2ed5906e8c4b179a0da))
- Update dependency aqua:vektra/mockery to v3.7.4 (#757) (mise) ([2ca239a](https://github.com/y-miyazaki/config/commit/2ca239a5022734a6e0668f64df930d815605fc53))
- Update dependency aqua:go-swagger/go-swagger to v0.36.5 (#756) (mise) ([d1935a0](https://github.com/y-miyazaki/config/commit/d1935a0e26b3b1df9c9004dff14f256b80c2329f))
- Update mise to v2026.8.14 (#753) (github-actions-tool-version) ([2170a44](https://github.com/y-miyazaki/config/commit/2170a447ecfec461b28c5d157ae7bab13572764e))
- Update dependency mcp-compressor to v0.31.8 (#752) (apm-mcp) ([a4e1c0c](https://github.com/y-miyazaki/config/commit/a4e1c0cba132cd10909961bf41e1a46fe6a23f5e))
- Update lean-ctx to v3.9.19 (#746) (apm-mcp) ([957ca05](https://github.com/y-miyazaki/config/commit/957ca05f62ca2ccb1e850956015dd60f0a64bd84))
- Update dependency mcp-server-fetch to v2026.8.18 (#747) (apm-mcp) ([50c2bb7](https://github.com/y-miyazaki/config/commit/50c2bb7ee056b178ee5bce5e871a8dd5560b8853))
- Update semgrep to v1.174.0 (#748) (semgrep) ([6ff6b73](https://github.com/y-miyazaki/config/commit/6ff6b7352d89e022b242b73f0ef5295d8e6f2e14))
- Update aws-actions/amazon-ecr-login action to v2.1.7 (#751) (github-actions) ([f943de4](https://github.com/y-miyazaki/config/commit/f943de411b7be1d960b7d388cb3f67e8c933eca8))
- Update mise to v2026.8.10 (#750) (github-actions-tool-version) ([ab63104](https://github.com/y-miyazaki/config/commit/ab63104a053337acc747452c790df02f85d4ecd2))
- Update dependency @upstash/context7-mcp to v4.0.3 (#749) (apm-mcp) ([59f0ab7](https://github.com/y-miyazaki/config/commit/59f0ab7d0459d099d685e97b6e468184a2452b3c))
- Update dependency aqua:aws/aws-cli to v2.36.25 (#744) (mise) ([7e3baa3](https://github.com/y-miyazaki/config/commit/7e3baa30535f2fa34b032f34351e1002769fb1d7))
- Update mise to v2026.8.8 (#743) (github-actions-tool-version) ([2cdd974](https://github.com/y-miyazaki/config/commit/2cdd974e1eb3b7c4bf827610b05186a1c7a53a3f))
- Lock file maintenance (#742) (mise) ([e8dd496](https://github.com/y-miyazaki/config/commit/e8dd49629abbfb3cc753d9f12df598616c0e5f4c))
- Update trivy to v0.74.0 (#730) (trivy) ([3f29d4b](https://github.com/y-miyazaki/config/commit/3f29d4b46e2a91436f7408ed7f5c4eb54255dfc9))
- Update astral-sh/setup-uv action to v10.0.1 (#729) (github-actions) ([bf4861d](https://github.com/y-miyazaki/config/commit/bf4861de94c577e4c27b82a04fcf1bbcd71780e6))
- Update dependency aqua:aws/aws-cli to v2.36.24 (#731) (mise) ([3d97cc3](https://github.com/y-miyazaki/config/commit/3d97cc34989123d3e54ae3a985ca5a0169bf6303))
- Update dependency pnpm to v11.22.0 (#736) (mise) ([718e0f0](https://github.com/y-miyazaki/config/commit/718e0f0deb338e84ffa0cb680994791b01aa2efd))
- Update dependency aqua:go-swagger/go-swagger to v0.36.4 (#735) (mise) ([e30c3be](https://github.com/y-miyazaki/config/commit/e30c3be47d3eec8491fab2cbe1456737c0851038))
- Update dependency github:microsoft/waza to v0.38.6 (#734) (mise) ([df23327](https://github.com/y-miyazaki/config/commit/df23327b730e4c23535f9deaf2c634ed6e27edbf))
- Update mise to v2026.8.6 (#733) (github-actions-tool-version) ([96fc85f](https://github.com/y-miyazaki/config/commit/96fc85fd1f681f319abfe0d182da8f190b515593))
- Update dependency aqua:go-swagger/go-swagger to v0.36.3 (#732) (mise) ([a085a37](https://github.com/y-miyazaki/config/commit/a085a37e7726da97993fc776b42cc8a664d429bb))

## [1.8.98] - 2026-08-21

### Changed

- Align pins to v1.8.98 (f3ede5f) ([af9ed8b](https://github.com/y-miyazaki/config/commit/af9ed8b2ba8e8cfaa162bd6be7e8ebb201e590b6))
- Finalize all pins v1.8.98 (c34f9a1) ([f3ede5f](https://github.com/y-miyazaki/config/commit/f3ede5f3e6b4eab2392edef0c9b1912c2721174f))
- Pin all to release v1.8.98 (5cc0a74) ([c34f9a1](https://github.com/y-miyazaki/config/commit/c34f9a1fd93f4e26cc00c1346d52875274661807))
- Pin all to v1.8.98 (6d19fdb) ([5cc0a74](https://github.com/y-miyazaki/config/commit/5cc0a74a418a0e2de499bae73dabc4937f6c34b0))

## [1.8.97] - 2026-08-21

### Changed

- Align pins to v1.8.97 (b95e510) ([6d19fdb](https://github.com/y-miyazaki/config/commit/6d19fdbb586624e8c23da19c0c2961a4f2bb5c1e))
- Finalize all pins v1.8.97 (f566537) ([f7a27e0](https://github.com/y-miyazaki/config/commit/f7a27e01f209a11340f72492e3931e16a92ce9a3))
- Pin all to release v1.8.97 (dd88a86) ([67ba207](https://github.com/y-miyazaki/config/commit/67ba207bd1d92ff9be33b4033290da4aeca97653))
- Pin all to v1.8.97 (e7217c9) ([b8e6a73](https://github.com/y-miyazaki/config/commit/b8e6a73cf433378e138f9f1d2d18c993eec8c377))

#### Dependencies

- Update dependency github:DeusData/codebase-memory-mcp to v0.10.4 (#727) (mise) ([fa706c1](https://github.com/y-miyazaki/config/commit/fa706c15c1df3422e92dfbb95570712241ffea8f))
- Update jdx/mise-action action to v4.2.5 (#721) (github-actions) ([5b71463](https://github.com/y-miyazaki/config/commit/5b714636dc1e85a4dafb7441cd08189926c904ad))
- Update github/codeql-action action to v4.37.7 (#720) (github-actions) ([999faf3](https://github.com/y-miyazaki/config/commit/999faf36d934110176ca5d6d8a9420b77b70cdec))
- Update semgrep to v1.173.0 (#725) (semgrep) ([f1e2f49](https://github.com/y-miyazaki/config/commit/f1e2f49be04f1654584184212baa08db959c8467))

## [1.8.96] - 2026-08-21

### Changed

- Align pins to v1.8.96 (2c7fc32) ([e7217c9](https://github.com/y-miyazaki/config/commit/e7217c94dca4630f839e910fccdf577114a745e1))
- Finalize all pins v1.8.96 (7751b0c) ([2c7fc32](https://github.com/y-miyazaki/config/commit/2c7fc32ab491c79b9e87a296a99d68d3b7839918))
- Pin all to release v1.8.96 (02f412c) ([7751b0c](https://github.com/y-miyazaki/config/commit/7751b0c7677021968b14062289cda60ad6b28a29))
- Pin all to v1.8.96 (2fcb263) ([02f412c](https://github.com/y-miyazaki/config/commit/02f412c08f3096829769fe3525818a736f7251f4))
- Update mise lockfile (ci) ([3f4a145](https://github.com/y-miyazaki/config/commit/3f4a14533d6ffe10c4f2e34abab6d12737fc358d))

#### Dependencies

- Update dependency aqua:github/copilot-cli to v1.0.80 (#726) (mise) ([fbddc4a](https://github.com/y-miyazaki/config/commit/fbddc4abab3e95a5a61031d7ef947cf73b690cc1))
- Update uv to v0.12.4 (#724) (uv) ([95124d4](https://github.com/y-miyazaki/config/commit/95124d47a3b6765808083a6a81db91fa13d8689b))
- Update dependency aqua:aws/aws-cli to v2.36.23 (#723) (mise) ([9db5aa6](https://github.com/y-miyazaki/config/commit/9db5aa62a2905b88d7d25d9ec386cc519607f578))
- Update dependency golang/go to v1.26.6 (#722) (github-actions-tool-version) ([cabfa8c](https://github.com/y-miyazaki/config/commit/cabfa8c250dd065091a8f5fc7287a500c6713d57))
- Update astral-sh/setup-uv action to v10 (#717) (github-actions) ([32aef7d](https://github.com/y-miyazaki/config/commit/32aef7d504166cb761cd05571a8854327cbb20e6))
- Update dependency pipx:headroom-ai to v0.35.0 (#719) (mise) ([e11a833](https://github.com/y-miyazaki/config/commit/e11a83328455c3b90ac92be87eb50beeb73b3cde))

## [1.8.95] - 2026-08-20

### Changed

- Align pins to v1.8.95 (e3e0b48) ([928ecba](https://github.com/y-miyazaki/config/commit/928ecba9eebc9c42cdb872f65abd672f60e617da))
- Finalize all pins v1.8.95 (9bca9e7) ([e3e0b48](https://github.com/y-miyazaki/config/commit/e3e0b48915de1940dc92525eb66b6452775246c3))
- Pin all to release v1.8.95 (93060a2) ([9bca9e7](https://github.com/y-miyazaki/config/commit/9bca9e7f57c92cda89c0e8df7b7a137ec06eb807))
- Pin all to v1.8.95 (b05d4f4) ([93060a2](https://github.com/y-miyazaki/config/commit/93060a22083f301fbd7bb6c2edd534749b74adad))
- Update testing guidelines and hook commands ([b05d4f4](https://github.com/y-miyazaki/config/commit/b05d4f4b8a69d90e731f5f59ccc67ebfc6744599))
- Update mise lockfile (ci) ([aba5e53](https://github.com/y-miyazaki/config/commit/aba5e53eac15d67d679a0e72d5b29f7d9bf0b0f0))

#### Dependencies

- Update dependency aqua:vektra/mockery to v3.7.3 (#716) (mise) ([0dc4e8d](https://github.com/y-miyazaki/config/commit/0dc4e8d7ffa025994ce95845cb86fda0abc7049a))
- Update dependency github:DeusData/codebase-memory-mcp to v0.10.3 (#718) (mise) ([cef9376](https://github.com/y-miyazaki/config/commit/cef9376cbf875885c2abc7f4408a0c9f02f204bc))
- Update mise to v2026.8.5 (#714) (github-actions-tool-version) ([5a7013f](https://github.com/y-miyazaki/config/commit/5a7013f477ad065a435cc93cb401ef276614d0b3))
- Update dependency aqua:aws/aws-cli to v2.36.22 (#715) (mise) ([97e29d8](https://github.com/y-miyazaki/config/commit/97e29d83dccb5d03b30199d71e30f16bb6670db1))

## [1.8.94] - 2026-08-19

### Changed

- Align pins to v1.8.94 (5c63d4f) ([7c2a5e0](https://github.com/y-miyazaki/config/commit/7c2a5e09d0e2a5c490d0b7c4fda43df41c267907))
- Finalize all pins v1.8.94 (205413d) ([5c63d4f](https://github.com/y-miyazaki/config/commit/5c63d4f17e325af80cb35f16c6a79240da564d9a))
- Pin all to release v1.8.94 (69fc5ad) ([205413d](https://github.com/y-miyazaki/config/commit/205413d8eda3a7fb36a54539ba35842eee61faba))
- Pin all to v1.8.94 (79e9885) ([69fc5ad](https://github.com/y-miyazaki/config/commit/69fc5adeba03411bf039b015573b0adf49f355ad))
- Update go validation scripts and add new tests ([79e9885](https://github.com/y-miyazaki/config/commit/79e9885d36e0a655cbb8fe19f97da18ae7de174d))
- Update testing guidelines and improve hook commands ([f7ffd10](https://github.com/y-miyazaki/config/commit/f7ffd10a616029d441aff18e7026957506ce9d3b))

## [1.8.93] - 2026-08-19

### Changed

- Align pins to v1.8.93 (346ffb4) ([71a2a25](https://github.com/y-miyazaki/config/commit/71a2a255722806bf21aa8075e4ac4bec642b80a5))
- Finalize all pins v1.8.93 (d86043d) ([346ffb4](https://github.com/y-miyazaki/config/commit/346ffb484d5d8430d864b4d7e9218367f53404a4))
- Pin all to release v1.8.93 (5d56c80) ([d86043d](https://github.com/y-miyazaki/config/commit/d86043dee110fd20f95b2db568fb5b6f2919f6fa))
- Pin all to v1.8.93 (62c7f9e) ([5d56c80](https://github.com/y-miyazaki/config/commit/5d56c8037a787c15988c1c3489919c64bcb7e7d2))
- Update checklist items and improve documentation ([62c7f9e](https://github.com/y-miyazaki/config/commit/62c7f9e2b0ec6d3ede93f14de3a773b77f821776))
- Streamline checklist formatting and enhance documentation ([b545231](https://github.com/y-miyazaki/config/commit/b545231b935248e27694181e32a77efc2781ad0e))
- Update dependencies and improve testing guidelines ([4023694](https://github.com/y-miyazaki/config/commit/40236942d0b6876453940daf6bd9eb1cf3d0cf0f))
- Update mise lockfile (ci) ([73e05f1](https://github.com/y-miyazaki/config/commit/73e05f15f9857a15d1cc365bb708207c5a68c051))

#### Dependencies

- Update dependency github:DeusData/codebase-memory-mcp to v0.10.2 (#713) (mise) ([b56426b](https://github.com/y-miyazaki/config/commit/b56426b32ebb7011d1a0c4e7db35a534cceecba3))
- Update dependency aqua:aws/aws-cli to v2.36.21 (#712) (mise) ([625b89d](https://github.com/y-miyazaki/config/commit/625b89dcae10ade804a7e16e9c07ba64bff5fc0f))
- Update dependency @upstash/context7-mcp to v4.0.2 (#711) (apm-mcp) ([adf0e99](https://github.com/y-miyazaki/config/commit/adf0e999cff13c2cfff541271fd92d3ee7c5d1af))
- Update dependency @upstash/context7-mcp to v4.0.1 (#710) (apm-mcp) ([412cfb4](https://github.com/y-miyazaki/config/commit/412cfb40cfeb001888ad2cb68c46a990a3d4b519))
- Update dependency github:DeusData/codebase-memory-mcp to v0.10.1 (#709) (mise) ([94fdd1a](https://github.com/y-miyazaki/config/commit/94fdd1a585db2e5a36788e01557c63852972a965))

## [1.8.92] - 2026-08-18

### Changed

- Align pins to v1.8.92 (8d50577) ([07ffe7a](https://github.com/y-miyazaki/config/commit/07ffe7a595b38432216f56aa8f519dda7a834349))
- Finalize all pins v1.8.92 (cab9508) ([8d50577](https://github.com/y-miyazaki/config/commit/8d505770ce51faa61b0181756dafe6a630f4cc6f))
- Pin all to release v1.8.92 (8a474d4) ([cab9508](https://github.com/y-miyazaki/config/commit/cab95080a8bd961bf0eef6c59dea2c8f06f11dbc))
- Pin all to v1.8.92 (38f6ef1) ([8a474d4](https://github.com/y-miyazaki/config/commit/8a474d4abfcc6275057d159f9ff40c723fcd4977))
- Update lockfile and common checklists for agent skills, instructions, GitHub actions, Go, shell scripts, and Terraform (apm) ([38f6ef1](https://github.com/y-miyazaki/config/commit/38f6ef131957835c033bbe312aaa0057eb8d3321))
- Update zizmor-pre-commit to v1.29.0 and add mkdocs hook for documentation validation (pre-commit) ([d60c401](https://github.com/y-miyazaki/config/commit/d60c401e1888c3b86ded979a1ac38e70cda2c74d))
- Append run log [skip ci] (loop) ([07af90a](https://github.com/y-miyazaki/config/commit/07af90a0e3800516b0723c81dd1167e5aac61971))
- Update state [skip ci] (loop) ([7c56b3e](https://github.com/y-miyazaki/config/commit/7c56b3e6a12417bae61560261e8d82c55f89c0aa))
- Append run log [skip ci] (loop) ([a6bdb8e](https://github.com/y-miyazaki/config/commit/a6bdb8e47d9057abddeaf3f2f257652948ec65b4))
- Update state [skip ci] (loop) ([bb53ad0](https://github.com/y-miyazaki/config/commit/bb53ad0c1d8faa90dfa0e50684dafe11e498d0e2))

#### Dependencies

- Update dependency aqua:protocolbuffers/protobuf-go/protoc-gen-go to v1.36.12 (#708) (mise) ([dc7dfa0](https://github.com/y-miyazaki/config/commit/dc7dfa07f4fcffebb333ec5868d50e2965c490c9))
- Update mise to v2026.8.4 (#707) (github-actions-tool-version) ([73f0ff4](https://github.com/y-miyazaki/config/commit/73f0ff4551ba59f75c9dddf114968d6915d73986))
- Update mcr.microsoft.com/devcontainers/go:1.26 Docker digest to a05706c (#555) (docker) ([f904c1f](https://github.com/y-miyazaki/config/commit/f904c1f61e266a10ad7b8cd9eda9e33fa38b0cde))
- Update dependency awslabs.aws-pricing-mcp-server to v1.0.34 (#706) (apm-mcp) ([9afdd34](https://github.com/y-miyazaki/config/commit/9afdd34dc209b4287805e90d92a21e54154ad32f))
- Update dependency awslabs.aws-documentation-mcp-server to v1.1.30 (#705) (apm-mcp) ([2c0f9e6](https://github.com/y-miyazaki/config/commit/2c0f9e66285bb8ae88f44b6889f8f8b8b81260bb))
- Update dependency aqua:github/copilot-cli to v1.0.79 (#704) (mise) ([0453c1c](https://github.com/y-miyazaki/config/commit/0453c1c0a6ff6e3c2f67f6b27e8e5ba106c991bb))
- Update dependency aqua:aws/aws-cli to v2.36.20 (#703) (mise) ([031911a](https://github.com/y-miyazaki/config/commit/031911a8627aefd7f1c817786eecb326d214420f))

## [1.8.91] - 2026-08-17

### Changed

- Align pins to v1.8.91 (533c1a7) ([1b9cb41](https://github.com/y-miyazaki/config/commit/1b9cb41d46c11aee521ce3689cbd3ebad25193a9))
- Finalize all pins v1.8.91 (0fe9cf9) ([533c1a7](https://github.com/y-miyazaki/config/commit/533c1a7adb2db8a5d11976338085a5deb6ff80a5))
- Pin all to release v1.8.91 (e72b227) ([0fe9cf9](https://github.com/y-miyazaki/config/commit/0fe9cf98efa7ec1f776df8b83f1471d13c6fad18))
- Pin all to v1.8.91 (13d0479) ([e72b227](https://github.com/y-miyazaki/config/commit/e72b22706bf5284c03b5c33843e22059f370511e))
- Enhance documentation checklists with consistent formatting and terminology updates ([13d0479](https://github.com/y-miyazaki/config/commit/13d0479beb79945082e7efa1a9d607c8d1733b92))
- Update automation references and checklist terminology to use 'checker' instead of 'verifier' ([5ce360c](https://github.com/y-miyazaki/config/commit/5ce360c8a4359f2dcf9d5896668bef81d8ec528c))
- Promote state for PR #702 [skip ci] (loop) ([2df1ffe](https://github.com/y-miyazaki/config/commit/2df1ffe3a962b0e871870113e80430ff11da9b33))
- Loop-automated update (attempt 1) (#702) ([07a75e0](https://github.com/y-miyazaki/config/commit/07a75e0fe882f1cd15b447a3021be2445d7bb8e4))
- Promote state for PR #701 [skip ci] (loop) ([0be7062](https://github.com/y-miyazaki/config/commit/0be70622ab4d6fc76388963531d3235bedff068e))
- Loop-automated update (attempt 1) (#701) ([f3f8de6](https://github.com/y-miyazaki/config/commit/f3f8de61ec8f775f563bd544c39c18ea2da7f4ba))
- Append run log [skip ci] (loop) ([b589ccd](https://github.com/y-miyazaki/config/commit/b589ccd3bc53a0b3a2c2188f9d248dfc65c9fa85))
- Update state [skip ci] (loop) ([264667a](https://github.com/y-miyazaki/config/commit/264667ada0ad1ef5fa889118fd7605be70f823cb))
- Append run log [skip ci] (loop) ([c67cb0f](https://github.com/y-miyazaki/config/commit/c67cb0f560493ffd0783a55fb299ae7376f936fa))
- Update state [skip ci] (loop) ([8458a29](https://github.com/y-miyazaki/config/commit/8458a293caf3b2e9327fad99d8265f55a0e47102))

## [1.8.90] - 2026-08-17

### Fixed

- Reset consecutive failures to 0 in state-ci-sweeper.json ([96b09ae](https://github.com/y-miyazaki/config/commit/96b09aee5df5f3bd11a8534fd7ccab9a30c4dfc7))

### Changed

- Align pins to v1.8.90 (6077360) ([807465a](https://github.com/y-miyazaki/config/commit/807465a2e2b3587f229020d3def0f9c45027057b))
- Finalize all pins v1.8.90 (c16e410) ([6077360](https://github.com/y-miyazaki/config/commit/60773602c5072b4fdb6752a32dd2cc660e098169))
- Pin all to release v1.8.90 (ef2a33f) ([c16e410](https://github.com/y-miyazaki/config/commit/c16e4101eddc37d8e0895db980add3748a995227))
- Pin all to v1.8.90 (ac5ad42) ([ef2a33f](https://github.com/y-miyazaki/config/commit/ef2a33f097e4495febf0a3de4459751d8c00cb86))
- Clean up formatting and update lock files ([ac5ad42](https://github.com/y-miyazaki/config/commit/ac5ad427fba772b1db34d5506cfd68e347cdc603))
- Update loop engineering documentation for domain detect environment ([3b0f336](https://github.com/y-miyazaki/config/commit/3b0f3367e1b8245c3dd23e3e38111c6e5d94591e))
- Promote state for PR #700 [skip ci] (loop) ([aa2b0af](https://github.com/y-miyazaki/config/commit/aa2b0afb2a9cec1beadb0a3b59d2fe09e15b7b59))
- Loop-automated update (attempt 1) (#700) ([847b67f](https://github.com/y-miyazaki/config/commit/847b67f19c0e45fcbb5b70e21b460850284d05a6))
- Append run log [skip ci] (loop) ([b7a4394](https://github.com/y-miyazaki/config/commit/b7a439486cad601f2cc648f0d9dc0a609b19b4b1))
- Update state [skip ci] (loop) ([4f117a9](https://github.com/y-miyazaki/config/commit/4f117a98c2662844686a1e314c0866680f3afe51))
- Enhance database credential handling in GitHub Actions ([b874a1e](https://github.com/y-miyazaki/config/commit/b874a1e0baf564a4c56770f19b5baabc319c7b13))
- Update output handling in GitHub actions to use GITHUB_OUTPUT instead of GITHUB_ENV ([65a063a](https://github.com/y-miyazaki/config/commit/65a063a060bc42b4c77455e5b3d6edd52d645def))
- Clean up formatting in JSON and shell scripts for consistency ([ddff0d3](https://github.com/y-miyazaki/config/commit/ddff0d38c2eef24cc4bfd452e5152db7643615f5))
- Append run log [skip ci] (loop) ([2a29382](https://github.com/y-miyazaki/config/commit/2a293826f3198a821a2049e6e1cfde0a0ba51999))

#### Dependencies

- Update dependency pnpm to v11.21.0 (#697) (mise) ([ee1e1bc](https://github.com/y-miyazaki/config/commit/ee1e1bc36d9b5afdc388824c7fd7bfc8e62e0b26))
- Update dependency aqua:jdx/usage to v5.1.0 (#698) (mise) ([3bbb7df](https://github.com/y-miyazaki/config/commit/3bbb7dfc3ea42e1d1251a4139e550843a1e0a575))
- Lock file maintenance (#699) (mise) ([818b8d5](https://github.com/y-miyazaki/config/commit/818b8d532097658434e7ff416542305cc3ae06e0))

## [1.8.89] - 2026-08-16

### Fixed

- Update input types in CI workflows to use numbers instead of strings and enhance scoped PR number handling ([5b142cb](https://github.com/y-miyazaki/config/commit/5b142cb1f60c0e54189ebff8a509a456b90aaa40))

### Changed

- Align pins to v1.8.89 (f1f51ff) ([567b86b](https://github.com/y-miyazaki/config/commit/567b86bb91db65d03951768b1b8f1c17ddd1299e))
- Finalize all pins v1.8.89 (ff5352f) ([f1f51ff](https://github.com/y-miyazaki/config/commit/f1f51ff63c296fd06f85f01a670689ee0f8f2519))
- Pin all to release v1.8.89 (52267bb) ([ff5352f](https://github.com/y-miyazaki/config/commit/ff5352f221597ae3ea8f49455507b927300e0983))
- Pin all to v1.8.89 (5b142cb) ([52267bb](https://github.com/y-miyazaki/config/commit/52267bbdc43505ef25c6c4f841abd49956fe48e6))
- Append run log [skip ci] (loop) ([464118b](https://github.com/y-miyazaki/config/commit/464118b1f5b3ae11fadf46a2b6d74e45a2532ff5))
- Update lean-ctx-bin to v3.9.18 and enhance CI workflow with additional setup steps for actionlint, ghalint, and zizmor ([fa55532](https://github.com/y-miyazaki/config/commit/fa55532a929620b74aa4429e98ec7840650cab73))
- Append run log [skip ci] (loop) ([9458a62](https://github.com/y-miyazaki/config/commit/9458a6237d14aafcd2f6c60cd66c5e9e9f3c3d67))
- Append run log [skip ci] (#696) (loop) ([8c455fc](https://github.com/y-miyazaki/config/commit/8c455fc9286ca5372d06fdb65204231d857a01c1))

#### Dependencies

- Update lean-ctx to v3.9.18 (#695) (apm-mcp) ([131f416](https://github.com/y-miyazaki/config/commit/131f416c06b57251e02eed87318dc20ef3eaf9e9))

## [1.8.88] - 2026-08-15

### Added

- Implement YAML map key order checks and enhance validation process (github-actions-validation) ([721b0a2](https://github.com/y-miyazaki/config/commit/721b0a22b1254d953538b602136098ac0674b868))

### Changed

- Align pins to v1.8.88 (29b6b39) ([2610a9d](https://github.com/y-miyazaki/config/commit/2610a9d3a6b8a12bd333e2b5dd2966375cb492fe))
- Finalize all pins v1.8.88 (2ef95eb) ([29b6b39](https://github.com/y-miyazaki/config/commit/29b6b39fd05b90f7f1fda33f467679725235310e))
- Pin all to release v1.8.88 (283010e) ([2ef95eb](https://github.com/y-miyazaki/config/commit/2ef95eb70a59f08b399e30bf7e5333dae83faabf))
- Pin all to v1.8.88 (721b0a2) ([283010e](https://github.com/y-miyazaki/config/commit/283010e34a83aa9114df894a1773839474ebb152))
- Enhance comment handling in detect_pr_revise script (pr-revise) ([1f43ef2](https://github.com/y-miyazaki/config/commit/1f43ef2fb97ac3625d0a1fb574e5065e4951461c))
- Reorganize documentation structure for clarity and categorization (loop-engineering) ([dd2a286](https://github.com/y-miyazaki/config/commit/dd2a286e8ac118dcd0385ffdb7b3f6f4e74a1a3d))
- Clarify job structure and responsibilities in design documentation (loop-engineering) ([7d327df](https://github.com/y-miyazaki/config/commit/7d327df59b72d780eb05f2d269daa965d3e58378))
- Add optional ack-trigger job for improved UX (loop-caller) ([154d900](https://github.com/y-miyazaki/config/commit/154d900d7d796e643def035de887500e3305b52d))

## [1.8.87] - 2026-08-15

### Fixed

- Merge push_head onto latest PR tip without force (#694) (pr-revise) ([d2e8c93](https://github.com/y-miyazaki/config/commit/d2e8c9349438d897d407fcccd20a68c0abcaf28a))
- Merge push_head onto latest PR tip without force (#692) (pr-revise) ([4ef3005](https://github.com/y-miyazaki/config/commit/4ef30052a485427d156be667de5a14e2ba2d4239))
- Batch open @loop comments into one detect session (#691) (pr-revise) ([82c3246](https://github.com/y-miyazaki/config/commit/82c3246ac1c8b07855ac29ce843d8a4aa5d01d0e))

### Changed

- Align pins to v1.8.87 (85b694d) ([9154f0f](https://github.com/y-miyazaki/config/commit/9154f0fb02dd29da917a5713ac943a1653aa4de1))
- Finalize all pins v1.8.87 (b038251) ([85b694d](https://github.com/y-miyazaki/config/commit/85b694da37ac5e2e225409d46776ab668cfbda17))
- Pin all to release v1.8.87 (b00bbc4) ([b038251](https://github.com/y-miyazaki/config/commit/b03825181496e6b304de02c8a3805f7ab55b7062))
- Pin all to v1.8.87 (d032507) ([b00bbc4](https://github.com/y-miyazaki/config/commit/b00bbc4013e8ddec5096faa095b04bf998b6e2e9))
- Clarify push_head and landing rules in AGENTS.md (pr-revise) ([d032507](https://github.com/y-miyazaki/config/commit/d03250725a46e32422c6dbd58bba696be2156b71))
- Promote state for PR #693 [skip ci] (loop) ([e0e595f](https://github.com/y-miyazaki/config/commit/e0e595fb31161b69dc420323ea3767a8008519e3))
- Loop-automated update (attempt 1) (#693) ([27e1f60](https://github.com/y-miyazaki/config/commit/27e1f60b9843c82937033251ac0d55a405dd873b))
- Append run log [skip ci] (loop) ([d48fec1](https://github.com/y-miyazaki/config/commit/d48fec13c484a36c0b784bdc80cf70b76787515b))
- Update state [skip ci] (loop) ([ac8b887](https://github.com/y-miyazaki/config/commit/ac8b887f7e2579d6a767d7f4345952b04bf62122))
- Append run log [skip ci] (loop) ([6195373](https://github.com/y-miyazaki/config/commit/6195373cb2ed0387d24f2e1a5c1d4c0db1c7e2c0))
- Append run log [skip ci] (loop) ([6223e86](https://github.com/y-miyazaki/config/commit/6223e8683e5c4a609247bbea7d4f99d508583bb6))
- Update state [skip ci] (loop) ([34a30bf](https://github.com/y-miyazaki/config/commit/34a30bf8835b9c009f9ad230960983ba2c4beae3))

## [1.8.86] - 2026-08-15

### Changed

- Align pins to v1.8.86 (95643af) ([bf289cb](https://github.com/y-miyazaki/config/commit/bf289cb7cef8a4d8f374c2916ad64c1df4406a80))
- Finalize all pins v1.8.86 (5802c5d) ([95643af](https://github.com/y-miyazaki/config/commit/95643afe3234c58ceaa9c8d4ebf08e6b5706b71f))
- Pin all to release v1.8.86 (9513f47) ([5802c5d](https://github.com/y-miyazaki/config/commit/5802c5dc88330861d7afa27d93ca883845865a73))
- Pin all to v1.8.86 (418aa39) ([9513f47](https://github.com/y-miyazaki/config/commit/9513f47e9fb5a367fbd8abefdc73895737b62e03))
- Promote state for PR #690 [skip ci] (loop) ([418aa39](https://github.com/y-miyazaki/config/commit/418aa39c503d5cbc055498f0d49eae0a5ecb3954))
- Automated update (loop) (#690) ([63e198d](https://github.com/y-miyazaki/config/commit/63e198df1d05a80a75a92c4179efd88812934802))
- Append run log [skip ci] (#686) (loop) ([74266f2](https://github.com/y-miyazaki/config/commit/74266f21b08d33c144d954ca3749a491d55c4877))
- Append run log [skip ci] (#688) (loop) ([205a1f0](https://github.com/y-miyazaki/config/commit/205a1f0fbbb4d841845b2576e286eb4f0cf4a045))
- Append run log [skip ci] (#687) (loop) ([3660c19](https://github.com/y-miyazaki/config/commit/3660c1979d884406f6271e7ccf5f2e67f734538f))
- Append run log [skip ci] (loop) ([505ab03](https://github.com/y-miyazaki/config/commit/505ab032db471c4f21a01064c17deacd89b24d99))
- Update state [skip ci] (loop) ([6a84538](https://github.com/y-miyazaki/config/commit/6a8453820c4f4ba5e2923e0c1345cbc99db2901d))
- Append run log [skip ci] (loop) ([1c32934](https://github.com/y-miyazaki/config/commit/1c32934f806fadbd6d39f47563cdc2133a10071e))
- Update state [skip ci] (loop) ([29fc4d1](https://github.com/y-miyazaki/config/commit/29fc4d1a9b83d8246111b2e3918792bebce24ef1))
- Implement workspace harvesting and update HAS_CHANGES logic (loop) ([3b566b4](https://github.com/y-miyazaki/config/commit/3b566b4d4e02bd4721e964dacd7f5a4adefa9768))
- Append run log [skip ci] (loop) ([bef9f80](https://github.com/y-miyazaki/config/commit/bef9f803a0a7b1a54070e20a526aae47ee1f0ded))
- Append run log [skip ci] (loop) ([fb715c5](https://github.com/y-miyazaki/config/commit/fb715c520971522700c2b758091d7a92b297a173))
- Update state [skip ci] (loop) ([1c03fd8](https://github.com/y-miyazaki/config/commit/1c03fd89a5a5059e5847a04c912ccf5b45864f62))
- Append run log [skip ci] (#679) (loop) ([75a9372](https://github.com/y-miyazaki/config/commit/75a937272059e92d6303726268722741028ae843))
- Append run log [skip ci] (#678) (loop) ([9f135df](https://github.com/y-miyazaki/config/commit/9f135dfa62e28498691406b0803664fcea9ad587))
- Append run log [skip ci] (#676) (loop) ([3b93f01](https://github.com/y-miyazaki/config/commit/3b93f01b3fb22816b09af3a25ef1ed2679e2550c))
- Append run log [skip ci] (loop) ([583e444](https://github.com/y-miyazaki/config/commit/583e44481a7413476088e8ede6ca4d331c6cb0ee))
- Append run log [skip ci] (loop) ([a63be52](https://github.com/y-miyazaki/config/commit/a63be52577470ef7058b117f5afa2f0977ee17b6))
- Promote state for PR #668 [skip ci] (loop) ([9859b85](https://github.com/y-miyazaki/config/commit/9859b8596a4951b9df6d755565c9673cd8b139df))
- Loop-automated update (attempt 1) (#668) ([3d833c2](https://github.com/y-miyazaki/config/commit/3d833c2e0f7ebfc2cb8d019a70a7ea33792507a6))
- Append run log [skip ci] (loop) ([acf1a36](https://github.com/y-miyazaki/config/commit/acf1a36c09a6d306ad82caf0adfd0b1cfc751bda))
- Update state [skip ci] (loop) ([3a6991e](https://github.com/y-miyazaki/config/commit/3a6991e0f2d0999ca8a063f8fb0a902738f764d7))

#### Dependencies

- Update uv to v0.12.3 (#674) (uv) ([17f3317](https://github.com/y-miyazaki/config/commit/17f3317c4918815e62360e51532c5f3467bf8f00))
- Update dependency aqua:aws/aws-cli to v2.36.19 (#673) (mise) ([cdb4824](https://github.com/y-miyazaki/config/commit/cdb4824ac3e8e9ba813d9311237a12ecdd84efde))
- Update mise to v2026.8.3 (#672) (github-actions-tool-version) ([70eadc7](https://github.com/y-miyazaki/config/commit/70eadc794f8c71a957bb0d90c03cf5bbe59d8346))
- Update dependency aqua:go-swagger/go-swagger to v0.36.2 (#671) (mise) ([0bc3b5e](https://github.com/y-miyazaki/config/commit/0bc3b5eecf7f8d5f01b00d2609ee0a34c7e91f1b))
- Update reviewdog/action-shellcheck action to v1.32.1 (#669) (github-actions) ([c03898d](https://github.com/y-miyazaki/config/commit/c03898dbb8319f413c5fd66f37752c6f81ce5213))
- Update dependency github:microsoft/waza to v0.38.5 (#670) (mise) ([327ba78](https://github.com/y-miyazaki/config/commit/327ba78ece0e84eec8be79807044c7cb37ce93aa))

## [1.8.85] - 2026-08-14

### Changed

- Align pins to v1.8.85 (de782bd) ([013e727](https://github.com/y-miyazaki/config/commit/013e72730119ca49a988fdc250381a8d59d17eed))
- Finalize all pins v1.8.85 (4c9cc3a) ([de782bd](https://github.com/y-miyazaki/config/commit/de782bdea32cf4aa332bc3b11f04daf5bbf9b14c))
- Pin all to release v1.8.85 (97194f8) ([4c9cc3a](https://github.com/y-miyazaki/config/commit/4c9cc3af5e50eac33118f983ea95cbba2a8ed7a6))
- Pin all to v1.8.85 (f841df1) ([97194f8](https://github.com/y-miyazaki/config/commit/97194f8c4775e427cfb9c9fc185cb6dac1bef3fa))
- Update ci-loop-agent references to v1.8.84 (a5c658a) ([f841df1](https://github.com/y-miyazaki/config/commit/f841df10c98abbb1fd1c970016ca9dcd78f79df8))

## [1.8.84] - 2026-08-14

### Fixed

- Remove quotes around script variable in file existence checks (validate.bats) ([d372f91](https://github.com/y-miyazaki/config/commit/d372f91fe7223359785fbec296035737ece871c4))

### Changed

- Align pins to v1.8.84 (a5c658a) ([e70ba9e](https://github.com/y-miyazaki/config/commit/e70ba9e33a9e053380ed8092de41d740ada96977))
- Finalize all pins v1.8.84 (e4f797c) ([a5c658a](https://github.com/y-miyazaki/config/commit/a5c658aac81562809f2314a99f8928412140c682))
- Pin all to release v1.8.84 (4655109) ([e4f797c](https://github.com/y-miyazaki/config/commit/e4f797c87153b4ec5e41f71debbc1454452af24f))
- Pin all to v1.8.84 (47a4003) ([4655109](https://github.com/y-miyazaki/config/commit/4655109ba72887b79fe88cbae95abe093c1c481e))
- Align pins to v1.8.84 (1506f7c) ([47a4003](https://github.com/y-miyazaki/config/commit/47a4003b6c0ee7410245514bf3b1d15210b173eb))
- Finalize all pins v1.8.84 (a787d45) ([03fcd35](https://github.com/y-miyazaki/config/commit/03fcd357f814dc593b77bb3b6e412e307c1b60e7))
- Pin all to release v1.8.84 (7488b2a) ([f5c1cb2](https://github.com/y-miyazaki/config/commit/f5c1cb2b7e1e599660e4cb2c73ff53924a6e5f7d))
- Pin all to v1.8.84 (748b456) ([4d6b857](https://github.com/y-miyazaki/config/commit/4d6b857429048d51a2931b2960dca9584128db79))
- Clear_pending state for PR #662 [skip ci] (loop) ([b10ae18](https://github.com/y-miyazaki/config/commit/b10ae181d94e13a971ec0605aa5ab8e88201a184))
- Append run log [skip ci] (loop) ([e2f6aa2](https://github.com/y-miyazaki/config/commit/e2f6aa290181111d7bcbbf9cb061ab6af781bec2))
- Update state [skip ci] (loop) ([f330270](https://github.com/y-miyazaki/config/commit/f330270f0f7b5d8116b9daec9a7a6b71c975aba2))
- Append run log [skip ci] (loop) ([757ba90](https://github.com/y-miyazaki/config/commit/757ba904c6550359b51b71c4da00ac0f9f4b01a3))

#### Dependencies

- Update dependency pipx:pre-commit to v4.6.2 (#665) (mise) ([a493962](https://github.com/y-miyazaki/config/commit/a49396233fa3fe6b7bab831d91b2866daf9cbcc2))
- Update dependency aqua:aws/aws-cli to v2.36.18 (#664) (mise) ([a29828c](https://github.com/y-miyazaki/config/commit/a29828cb243734f6291855e8bcb491501a1910d8))
- Update apm to v0.28.0 (#663) (apm) ([748b456](https://github.com/y-miyazaki/config/commit/748b456fac6e632e60c0cf28772fe2c06bef8384))
- Update dependency python to v3.14.7 (#657) (mise) ([8a83d8f](https://github.com/y-miyazaki/config/commit/8a83d8f2a6357e45fa71b18a66310526d71a693a))

## [1.8.83] - 2026-08-13

### Changed

- Align pins to v1.8.83 (8810762) ([d6dff7b](https://github.com/y-miyazaki/config/commit/d6dff7be0f75f8c1f694704feaf631a90059dc71))
- Finalize all pins v1.8.83 (862afb1) ([8810762](https://github.com/y-miyazaki/config/commit/88107626b8696f174d7bee35c70f377657bfaa1e))
- Pin all to release v1.8.83 (8fcba40) ([862afb1](https://github.com/y-miyazaki/config/commit/862afb120df129023fa5a013e52be49c77b37349))
- Pin all to v1.8.83 (1be7e4e) ([8fcba40](https://github.com/y-miyazaki/config/commit/8fcba40c8820cfb2d463dc1c55bfb0ccd1cd9a79))
- Append run log [skip ci] (loop) ([1be7e4e](https://github.com/y-miyazaki/config/commit/1be7e4e00be7ff3e8cf7934408b01a55f1dfe180))
- Update state [skip ci] (loop) ([4d411e5](https://github.com/y-miyazaki/config/commit/4d411e5d29259d32a2716f63c6e6ffbf5f93ebf7))
- Append run log [skip ci] (loop) ([aa9052d](https://github.com/y-miyazaki/config/commit/aa9052d4d6726031c860596f07d34f66ce25c794))
- Update state [skip ci] (loop) ([ff3d62a](https://github.com/y-miyazaki/config/commit/ff3d62aa65b9981a1b89c5113f5b1641fa6e3c0b))
- Align pins to v1.8.83 (929e3ca) ([c41efd3](https://github.com/y-miyazaki/config/commit/c41efd30e483359f17ad1bf8ff15d782940a4b62))
- Finalize all pins v1.8.83 (d0cc8a3) ([929e3ca](https://github.com/y-miyazaki/config/commit/929e3cabb4cb1422c0b4b6f3939f9077afe3bd6b))
- Pin all to release v1.8.83 (5e7acfa) ([d0cc8a3](https://github.com/y-miyazaki/config/commit/d0cc8a35c10dda4f7ad626a87bfc145e08a6149b))
- Pin all to v1.8.83 (de98186) ([5e7acfa](https://github.com/y-miyazaki/config/commit/5e7acfad1e84276054fece27ffb087fd65071662))
- Enhance shell script validation and loop-detect actions with improved error handling and default values ([de98186](https://github.com/y-miyazaki/config/commit/de981863ee2c359e68859fcf2fd242f5277db166))
- Append run log [skip ci] (loop) ([a018ee0](https://github.com/y-miyazaki/config/commit/a018ee0240484c6debe963a9512b803c49993a17))
- Update state [skip ci] (loop) ([1403060](https://github.com/y-miyazaki/config/commit/1403060dd796c85a09633ffd079d1b07379cd992))
- Update mise lockfile (ci) ([c98765f](https://github.com/y-miyazaki/config/commit/c98765f1adf0cc203be6c7cae1cd908deb303051))
- Update Python version to 3.14.6 and verify provenance for tools ([f97f0af](https://github.com/y-miyazaki/config/commit/f97f0af041bbfe9e4c988e042ad9c66cf9dc2adf))

#### Dependencies

- Update uv to v0.12.2 (#659) (uv) ([aa2158f](https://github.com/y-miyazaki/config/commit/aa2158f46038b42179c7b53cdd699ebd8b0ce46e))
- Update dependency aqua:aws/aws-cli to v2.36.17 (#658) (mise) ([2aa3dbf](https://github.com/y-miyazaki/config/commit/2aa3dbf82639e2015852f4cd6e4b150729353f98))

## [1.8.82] - 2026-08-12

### Changed

- Align pins to v1.8.82 (af7a507) ([f3d8c71](https://github.com/y-miyazaki/config/commit/f3d8c712d8e77c5dbe4c5027de4b8d1a4234be5d))
- Finalize all pins v1.8.82 (ba2d1d6) ([af7a507](https://github.com/y-miyazaki/config/commit/af7a507bfb677cca56a6ac97a6f05666bb42a8cb))
- Pin all to release v1.8.82 (437e1f0) ([ba2d1d6](https://github.com/y-miyazaki/config/commit/ba2d1d634fac33a01bb5598f56f2490707236629))
- Pin all to v1.8.82 (f30b326) ([437e1f0](https://github.com/y-miyazaki/config/commit/437e1f07aa63bc3cc947f21fc9ef9089711123ec))
- Add 'issues' write permission to multiple GitHub Actions workflows for enhanced functionality ([ad34e23](https://github.com/y-miyazaki/config/commit/ad34e2384d486429953b00c5c3f469031261e43f))

#### Dependencies

- Update dependency aqua:jdx/usage to v5 (#656) (mise) ([f30b326](https://github.com/y-miyazaki/config/commit/f30b326646596e389ea0c454b5027c693545d4ee))

## [1.8.81] - 2026-08-12

### Changed

- Align pins to v1.8.81 (0c09ffc) ([6bf5080](https://github.com/y-miyazaki/config/commit/6bf5080e5bb3f2a073d47eaf133fabfe87142b84))
- Finalize all pins v1.8.81 (b41047b) ([0c09ffc](https://github.com/y-miyazaki/config/commit/0c09ffce133525aaecb7ffbfd45053eefaf3daa0))
- Pin all to release v1.8.81 (2d05296) ([b41047b](https://github.com/y-miyazaki/config/commit/b41047b74f8f4a06ca37866f9aaa2e919565079c))
- Pin all to v1.8.81 (2c977ee) ([2d05296](https://github.com/y-miyazaki/config/commit/2d05296f5663859bb60b8528bc2a729b540b6887))
- Enhance documentation checklists by removing unnecessary whitespace and improving clarity across various instruction files ([2c977ee](https://github.com/y-miyazaki/config/commit/2c977ee7be152bed9fce0c702114e34e3fbdfb4b))
- Remove excessive permissions from GitHub Actions workflows for improved security ([2b572ba](https://github.com/y-miyazaki/config/commit/2b572bad39dff616c5d74a0c8a8b66ed6a83ce06))

#### Dependencies

- Update dependency python to v3.14.7 (#655) (mise) ([69bb98f](https://github.com/y-miyazaki/config/commit/69bb98f7653c62a9b5794e9038620ae4c71d3c48))

## [1.8.80] - 2026-08-12

### Changed

- Align pins to v1.8.80 (368d248) ([dcf05dd](https://github.com/y-miyazaki/config/commit/dcf05dd0bbc23db3d3ad22171002880cc1b42c07))
- Finalize all pins v1.8.80 (880435b) ([368d248](https://github.com/y-miyazaki/config/commit/368d248b83bc7bba4410a5858fe56a2f30a89f20))
- Pin all to release v1.8.80 (93c233a) ([880435b](https://github.com/y-miyazaki/config/commit/880435b2820bb1a3766d38a4e76d7c5a7739387d))
- Pin all to v1.8.80 (b063d06) ([93c233a](https://github.com/y-miyazaki/config/commit/93c233a898836f6c8b4bd6818f0bc2a41f8268ad))
- Streamline argument formatting in configuration files and enhance documentation checklists for clarity ([b063d06](https://github.com/y-miyazaki/config/commit/b063d066d6fddc9c278513d0b5a2dbe380f45ef8))
- Update GitHub Actions to use consistent GITHUB_TOKEN naming convention across workflows and scripts ([e43556c](https://github.com/y-miyazaki/config/commit/e43556cdff4e160e748b0f3f59aa6c88ed2b6025))
- Enhance issue triage workflow conditions for better handling of issue actions ([183b4ee](https://github.com/y-miyazaki/config/commit/183b4ee9406ce12b1d32a929c9e71750427d7dac))
- Promote state for PR #637 [skip ci] (loop) ([31e19a4](https://github.com/y-miyazaki/config/commit/31e19a4cc295a1f12a556ef80f56ede04daef3a8))
- Loop-automated update (attempt 1) (#637) ([f0cd853](https://github.com/y-miyazaki/config/commit/f0cd853d554fe913800e10d126aa7743af58db56))
- Promote state for PR #638 [skip ci] (loop) ([6667e12](https://github.com/y-miyazaki/config/commit/6667e1295df6ec4a493131ed8b737c2612652c4b))
- Loop-automated update (attempt 1) (#638) ([12c3d83](https://github.com/y-miyazaki/config/commit/12c3d83b948396c661f56f0fa0c76eb040a91911))
- Add mkdocs hook to pre-commit configuration and update links in documentation ([cac593e](https://github.com/y-miyazaki/config/commit/cac593e629490d46a9fd3dae064f5b238f4fea96))

#### Dependencies

- Update dependency awslabs.aws-pricing-mcp-server to v1.0.33 (#654) (apm-mcp) ([4ef3918](https://github.com/y-miyazaki/config/commit/4ef3918e1a2a7c487f136317158537edb5073433))
- Update dependency awslabs.aws-documentation-mcp-server to v1.1.29 (#653) (apm-mcp) ([2b01dcf](https://github.com/y-miyazaki/config/commit/2b01dcfdf57f4b39ace29c51f0fccf20693dc549))
- Update dependency pipx:headroom-ai to v0.34.0 (#651) (mise) ([80b5068](https://github.com/y-miyazaki/config/commit/80b5068294857a7fb1b9cb2074c192c8a338d6ee))
- Update trivy to v0.73.0 (#640) (trivy) ([4e408a8](https://github.com/y-miyazaki/config/commit/4e408a8458bb072c61e374a4089458297ba462a4))
- Update github/codeql-action action to v4.37.6 (#639) (github-actions) ([8783a6e](https://github.com/y-miyazaki/config/commit/8783a6ebd328e2e1e1bc63b0513e5ea06a12c89f))
- Update dependency pnpm to v11.20.0 (#641) (mise) ([c37502d](https://github.com/y-miyazaki/config/commit/c37502d5004f6270f88d688d2efcee3f8ef08df6))
- Update lean-ctx to v3.9.17 (#643) (apm-mcp) ([c3500cd](https://github.com/y-miyazaki/config/commit/c3500cd266ceaea07b355f20cdf2fab980f48d2b))
- Update mise to v2026.8.2 (#650) (github-actions-tool-version) ([4fcf9d5](https://github.com/y-miyazaki/config/commit/4fcf9d57ff6203ea8ff03e4f6d173f8b5da5f31f))

## [1.8.79] - 2026-08-12

### Changed

- Align pins to v1.8.79 (6268b23) ([fbfacb1](https://github.com/y-miyazaki/config/commit/fbfacb187d4ac2c3bca3e1d8b231c81831b6133b))
- Finalize all pins v1.8.79 (a23e7d7) ([6268b23](https://github.com/y-miyazaki/config/commit/6268b2323ae57994b488f2262a41302b273ff50e))
- Pin all to release v1.8.79 (778d715) ([a23e7d7](https://github.com/y-miyazaki/config/commit/a23e7d7667b38ac64f75a69ad1cf0dc050759dd2))
- Pin all to v1.8.79 (78673db) ([778d715](https://github.com/y-miyazaki/config/commit/778d715e334dd872ad3aaefd75afcb17e80dc24f))
- Align pins to v1.8.79 (165d928) ([78673db](https://github.com/y-miyazaki/config/commit/78673db4cf14603332f325f0b22128908f4a4b19))
- Finalize all pins v1.8.79 (e03b127) ([e0da6dd](https://github.com/y-miyazaki/config/commit/e0da6dd2629a05e7f576c8cd8f6f9b42d869f928))
- Pin all to release v1.8.79 (6d274d3) ([e68664f](https://github.com/y-miyazaki/config/commit/e68664f23dd43ef390612a27f9d44b4ffe4c9592))
- Pin all to v1.8.79 (f658281) ([8e651f7](https://github.com/y-miyazaki/config/commit/8e651f7d5e1ebf350058ff6e51d97da4216620a7))
- Add issue-triage entity loops design spec ([f3c8eb4](https://github.com/y-miyazaki/config/commit/f3c8eb49fa3d071471fbadaffb0f41943d309994))
- Update mise lockfile (ci) ([b7f1823](https://github.com/y-miyazaki/config/commit/b7f1823dea31c76dd6b813c8a28bfa3af00f17d3))
- Append run log [skip ci] (loop) ([c4705f8](https://github.com/y-miyazaki/config/commit/c4705f81417694bf3ee5b9cefee6662c3ddc3638))
- Update state [skip ci] (loop) ([c4fda56](https://github.com/y-miyazaki/config/commit/c4fda56c14e890d20e716774a8b4e70d2af9a084))
- Append run log [skip ci] (loop) ([78059eb](https://github.com/y-miyazaki/config/commit/78059eb7115e1a120f49035719be9a9ca694c63a))
- Update state [skip ci] (loop) ([2d90d54](https://github.com/y-miyazaki/config/commit/2d90d547f13cdc51e7e9b12fa8d93f7f558a292d))
- Add markdown-link-check configuration to install scripts ([2b6ea88](https://github.com/y-miyazaki/config/commit/2b6ea88f6867c9e27a5a04f363be87ca0ef0dcdf))
- Update markdown-link-check to v3.15.0 and adjust arguments ([73c01a9](https://github.com/y-miyazaki/config/commit/73c01a973554bbef09fa34e5b35f521f9d0645ca))

#### Dependencies

- Update dependency claude to v2.1.222 (#649) (mise) ([9a59093](https://github.com/y-miyazaki/config/commit/9a590939b5481fbf13edbf3ebecd3fa915079a0e))
- Update dependency aqua:aws/aws-cli to v2.36.16 (#648) (mise) ([1133629](https://github.com/y-miyazaki/config/commit/11336292717f46f9c008aa41db2a7e82aeefea84))
- Update module go:github.com/go-delve/delve/cmd/dlv to v1.27.1 (#647) (mise) ([0e93e24](https://github.com/y-miyazaki/config/commit/0e93e248110338db4a1833e03967b627589f7bfa))
- Update dependency claude to v2.1.221 (#646) (mise) ([0d49212](https://github.com/y-miyazaki/config/commit/0d49212f7a75418b1718d6bb600357e0aa5cc633))
- Update dependency aqua:github/copilot-cli to v1.0.78 (#645) (mise) ([f871c69](https://github.com/y-miyazaki/config/commit/f871c690c01fc5b0081efb7ff1ef1927bc659611))
- Update dependency aqua:aws/aws-cli to v2.36.15 (#644) (mise) ([cc227a0](https://github.com/y-miyazaki/config/commit/cc227a0b4fb4523106c5dd8d938708fa9eef971d))
- Update mise to v2026.8.1 (#642) (github-actions-tool-version) ([9583b29](https://github.com/y-miyazaki/config/commit/9583b29ff28ff8e65a34241c1eeedd30c6340aba))

## [1.8.78] - 2026-08-10

### Changed

- Align pins to v1.8.78 (93f29dd) ([f947d22](https://github.com/y-miyazaki/config/commit/f947d22dd6257fd1c4cf7c14d2882ff390907efc))
- Finalize all pins v1.8.78 (1bf1d06) ([93f29dd](https://github.com/y-miyazaki/config/commit/93f29ddb86b09e8c81f9e5e82b4c87446ffc17c6))
- Pin all to release v1.8.78 (b681bda) ([1bf1d06](https://github.com/y-miyazaki/config/commit/1bf1d064e5f5a46c5a01c6bb5bde88e56031b8a1))
- Pin all to v1.8.78 (4f858c5) ([b681bda](https://github.com/y-miyazaki/config/commit/b681bda6b1df36a9553c8be09d6b45998dddbe13))
- Update markdown link check configuration and remove obsolete tests ([4f858c5](https://github.com/y-miyazaki/config/commit/4f858c5362c5caeb3a6d8484dc90009189c6b404))

## [1.8.77] - 2026-08-10

### Added

- Introduce category-detect-scope reference files and update workflows (detect-scope) ([11aa178](https://github.com/y-miyazaki/config/commit/11aa1780d084805e3bfd9a7d2e733488e22db133))
- Enhance statusline scripts to display token usage and context size with improved formatting (statusline) ([b2c7507](https://github.com/y-miyazaki/config/commit/b2c750705bd6768fe142f6234a3e441a21abc6e1))

### Changed

- Align pins to v1.8.77 (06f84d9) ([13559cc](https://github.com/y-miyazaki/config/commit/13559cc31e9408221af17d9cecf6152002e39bc3))
- Finalize all pins v1.8.77 (295b625) ([06f84d9](https://github.com/y-miyazaki/config/commit/06f84d98a415f02750132aada0da639380d8b125))
- Pin all to release v1.8.77 (8ff2d62) ([295b625](https://github.com/y-miyazaki/config/commit/295b625c76210e4088fac4dfaeac5a9e6d6ee8f2))
- Pin all to v1.8.77 (e5ed3dd) ([8ff2d62](https://github.com/y-miyazaki/config/commit/8ff2d62fc5da07c71a8a6c7623836c9ae04a732a))
- Align pins to v.1.8.77 (f168490) ([e5ed3dd](https://github.com/y-miyazaki/config/commit/e5ed3dd1975d2d84c85255e23584a739acf33a14))
- Finalize all pins v.1.8.77 (c08a86d) ([f168490](https://github.com/y-miyazaki/config/commit/f168490b2da87461a48a0cb66600acdd4596f745))
- Pin all to release v.1.8.77 (8b27504) ([c08a86d](https://github.com/y-miyazaki/config/commit/c08a86dc3809cfb6a59108ff2fcb8a4b93b49f03))
- Pin all to v.1.8.77 (6738f40) ([8b27504](https://github.com/y-miyazaki/config/commit/8b27504401be0f5541eeebcd45fa388bbb66e2bc))
- Append run log [skip ci] (loop) ([6738f40](https://github.com/y-miyazaki/config/commit/6738f40bb7db0e78866cc370979be5a58f540ef6))
- Update state [skip ci] (loop) ([55a8428](https://github.com/y-miyazaki/config/commit/55a84282d8e404b1e657807ad8ae6abe22eb7cb4))
- Promote state for PR #636 [skip ci] (loop) ([3c185f3](https://github.com/y-miyazaki/config/commit/3c185f326aec55f891719284e583dcac5d1e6d79))
- Loop-automated update (attempt 1) (#636) ([9f98907](https://github.com/y-miyazaki/config/commit/9f989077f2a8dccee2e08fb11a78db447c41d69a))
- Append run log [skip ci] (loop) ([27d0fe3](https://github.com/y-miyazaki/config/commit/27d0fe3f57fa794f084b18ba6375f87bdcd57bb9))
- Update state [skip ci] (loop) ([97cc7a2](https://github.com/y-miyazaki/config/commit/97cc7a27b2082a8a3548f13dab06d6ff10f82c50))
- Define detect scope axis and interactive discovery (spec) ([6b1347e](https://github.com/y-miyazaki/config/commit/6b1347e647e0286282e2eb0553adc1e4390babad))
- Promote state for PR #630 [skip ci] (loop) ([a21f7da](https://github.com/y-miyazaki/config/commit/a21f7dae852975e233bc238ae2ca454289768797))
- Append run log [skip ci] (loop) ([450b66e](https://github.com/y-miyazaki/config/commit/450b66e80b074d49d539b48440f17f5a3ef0e715))
- Update state [skip ci] (loop) ([65dfe07](https://github.com/y-miyazaki/config/commit/65dfe07d3ca815c1ca1f9859330ce9699c4a7b30))
- Promote state for PR #624 [skip ci] (loop) ([a45dc4b](https://github.com/y-miyazaki/config/commit/a45dc4b81ba193a331ba6ab1777c9af2d52f4839))
- Loop-automated update (attempt 1) (#624) ([78d4562](https://github.com/y-miyazaki/config/commit/78d45620b2c84ffcb6d88eee3591f0db2082be9a))
- Append run log [skip ci] (loop) ([1a7e4ee](https://github.com/y-miyazaki/config/commit/1a7e4eefedddab01ae1a46d73698b0df0d9f51d8))
- Update state [skip ci] (loop) ([388fa4a](https://github.com/y-miyazaki/config/commit/388fa4a252e6bf5fbd5a8f3914a8b76431023a3d))
- Update configurations to include 'gh run view' command in permissions and settings, and adjust cursorignore to comment out specific files for better organization (config) ([2d5352f](https://github.com/y-miyazaki/config/commit/2d5352f93681fdb768ffb1c25e047f4ddc1940cc))
- Remove trailing newline in hooks configuration for cleaner formatting (hooks) ([6abd6ad](https://github.com/y-miyazaki/config/commit/6abd6ad32c8e58d1bd16a4c014d93c13983538d2))
- Update generated timestamp and refine hook configurations by removing unused commands for common and shell script hooks (apm) ([413100e](https://github.com/y-miyazaki/config/commit/413100ee91f5622c0482200a16295442dfc8b4c0))
- Append run log [skip ci] (loop) ([ae8e958](https://github.com/y-miyazaki/config/commit/ae8e9580e3133d5a6181fad8c69b33ee4ad334a9))
- Update state [skip ci] (loop) ([2a561fd](https://github.com/y-miyazaki/config/commit/2a561fd033b84fb30be5aa533d10403f22ad454b))
- Update permissions in settings and CLI configurations to include additional Bash and Shell commands, while refining deny lists for improved security ([68a14fa](https://github.com/y-miyazaki/config/commit/68a14faeac844bb4da7a9baf7f9cdd7d3c97d29a))
- Promote state for PR #616 [skip ci] (loop) ([d7d8cf4](https://github.com/y-miyazaki/config/commit/d7d8cf4209ca299ba1b99efd0c4583acdfe71b4c))
- Append run log [skip ci] (loop) ([5896098](https://github.com/y-miyazaki/config/commit/5896098ca1714a10dd4e3b304789471169826252))
- Append run log [skip ci] (loop) ([4a3dcc5](https://github.com/y-miyazaki/config/commit/4a3dcc5b243bd5d713dc5acf3819ff3ab7924740))
- Update state [skip ci] (loop) ([acd86f2](https://github.com/y-miyazaki/config/commit/acd86f2d05e1f4a9f69d35ff17efe359804c4623))

#### Dependencies

- Update dependency microsoft/apm to v0.27.0 (#633) (github-actions-tool-version) ([4705e37](https://github.com/y-miyazaki/config/commit/4705e3790c0560897ff571bea094743037a82c14))
- Update Node.js to v24.19.0 (#634) (github-actions-tool-version) ([47170de](https://github.com/y-miyazaki/config/commit/47170deaa491e51d31297a58da407a05b7462bdc))
- Update DavidAnson/markdownlint-cli2-action action to v24.2.0 (#635) (github-actions) ([d6b0d96](https://github.com/y-miyazaki/config/commit/d6b0d966a85c3fd2495d33b075f7671eb5ef3481))
- Lock file maintenance (#632) (mise) ([9f9e1e3](https://github.com/y-miyazaki/config/commit/9f9e1e385816b3a618030befcbdd356b6a8c321e))
- Update dependency zizmorcore/zizmor-pre-commit to v1.29.0 (#631) (pre-commit-config-tool-version) ([f1bae1c](https://github.com/y-miyazaki/config/commit/f1bae1c6290ad68b65e61835d43a08d6ad36c50c))
- Update mise to v2026.8.0 (#628) (github-actions-tool-version) ([04f5066](https://github.com/y-miyazaki/config/commit/04f50660bd02b4ce7dc81df7a732ade18b78cd61))
- Update zizmor to v1.29.0 (#629) (zizmor) ([f39130f](https://github.com/y-miyazaki/config/commit/f39130fe1299d13fc4d1ce01cc266d57f7412bc2))
- Update zizmorcore/zizmor-action action to v0.6.2 (#626) (github-actions) ([565f812](https://github.com/y-miyazaki/config/commit/565f812e82c309cd323b9709d06f259f549d9e10))
- Update dependency aqua:go-swagger/go-swagger to v0.36.1 (#627) (mise) ([153e833](https://github.com/y-miyazaki/config/commit/153e8339ec0fccdcb689453f7866376ec036f44c))
- Update jdx/mise-action action to v4.2.4 (#623) (github-actions) ([5a52189](https://github.com/y-miyazaki/config/commit/5a52189d47f010da6d794c406bde4ae0736f33e7))
- Update dependency aqua:air-verse/air to v1.67.4 (#625) (mise) ([b1666f0](https://github.com/y-miyazaki/config/commit/b1666f0f6c3279c471a40d7c995c190ed8751846))
- Update dependency pnpm to v11.19.0 (#617) (mise) ([1343343](https://github.com/y-miyazaki/config/commit/1343343d3f2a116740e0730760b6884824a365fd))
- Update actions/setup-java action to v5.7.0 (#620) (github-actions) ([ea35987](https://github.com/y-miyazaki/config/commit/ea35987e0e0e4f35e495f24fa8e7f88ab8538374))
- Update dependency aqua:aws/aws-sam-cli to v1.165.0 (#621) (mise) ([f603ff2](https://github.com/y-miyazaki/config/commit/f603ff2b6f9729c288a79b29b9215a3907c737a2))
- Update dependency aqua:go-swagger/go-swagger to v0.36.0 (#622) (mise) ([6c344a2](https://github.com/y-miyazaki/config/commit/6c344a2f18f57a84de94f4f0b82eb08d72e42f2c))
- Update uv to v0.12.1 (#619) (uv) ([7f75845](https://github.com/y-miyazaki/config/commit/7f75845538c2e3be349e1fed680a2e2f221c245f))
- Update dependency aqua:aws/aws-cli to v2.36.14 (#618) (mise) ([f13fadc](https://github.com/y-miyazaki/config/commit/f13fadc4559d2f8b06dba7992219a05c20e85fa2))

## [1.8.76] - 2026-08-07

### Changed

- Align pins to v1.8.76 (c0501cf) ([f2f736d](https://github.com/y-miyazaki/config/commit/f2f736dd4d79b9b4255d793330747771cff1ae83))
- Finalize all pins v1.8.76 (267d3ab) ([c0501cf](https://github.com/y-miyazaki/config/commit/c0501cf11737a931ff309d4079cebfaf796e7890))
- Pin all to release v1.8.76 (985976c) ([267d3ab](https://github.com/y-miyazaki/config/commit/267d3ab5ef05e118682a97f821ffb5b31e600746))
- Pin all to v1.8.76 (3fce6b7) ([985976c](https://github.com/y-miyazaki/config/commit/985976cdb9e4e2b9ba0af18a7691728d334f478e))
- Update function documentation tests to use validate_function_docs and auto_fix_function_doc_order ([3fce6b7](https://github.com/y-miyazaki/config/commit/3fce6b72bd4a3e4ed86acd921004c2a522f47db4))
- Append run log [skip ci] (loop) ([aa48195](https://github.com/y-miyazaki/config/commit/aa481954fcae3291a69f2efcc61ec3d418f70ed4))

## [1.8.75] - 2026-08-07

### Changed

- Align pins to v1.8.75 (0017d3d) ([31d69d5](https://github.com/y-miyazaki/config/commit/31d69d510e5984085f383e8941ea3215bb8c1bf4))
- Finalize all pins v1.8.75 (f692e62) ([0017d3d](https://github.com/y-miyazaki/config/commit/0017d3d0180d8daca8dc7842c32bd9213587360a))
- Pin all to release v1.8.75 (2575691) ([f692e62](https://github.com/y-miyazaki/config/commit/f692e627de50b85b91be9c152af0b6fc3525d8c8))
- Pin all to v1.8.75 (b2e71e5) ([2575691](https://github.com/y-miyazaki/config/commit/2575691ac6f396990e2f89fab578ca1cabb323ff))
- Configure Git user details for test repository setup (repo_paths) ([b2e71e5](https://github.com/y-miyazaki/config/commit/b2e71e5b0feb7ddb913ff8d2e82224b5dcdbfeae))
- Append run log [skip ci] (loop) ([72cc23c](https://github.com/y-miyazaki/config/commit/72cc23c147a1ae0968c6c5d0978cd5d90e9fe1ae))
- Update generated timestamps and improve shell script test configurations ([70aaa3f](https://github.com/y-miyazaki/config/commit/70aaa3f1ee095ec29d12a47dbedba9804ab43843))
- Append run log [skip ci] (loop) ([25e4cb3](https://github.com/y-miyazaki/config/commit/25e4cb3cd5e305d33af616aae114bd8ac3b6c189))
- Promote state for PR #615 [skip ci] (loop) ([bb6342b](https://github.com/y-miyazaki/config/commit/bb6342b0d554d066deafdfdcbfbeb98361a42edc))
- Loop-automated update (attempt 1) (#615) ([483fe98](https://github.com/y-miyazaki/config/commit/483fe980074dc0e4da7918d63548cbdf3e964219))
- Append run log [skip ci] (loop) ([7bb60d6](https://github.com/y-miyazaki/config/commit/7bb60d62f03a606bb15a42d88a9a8b8a3488852c))
- Append run log [skip ci] (loop) ([75e026a](https://github.com/y-miyazaki/config/commit/75e026a314daff6196cabcdaac9e2dfd0c9aeea9))
- Update state [skip ci] (loop) ([dab7409](https://github.com/y-miyazaki/config/commit/dab740921ffcb94c7eac490fe789cfb4908dcac3))

## [1.8.74] - 2026-08-07

### Changed

- Align pins to v1.8.74 (23e5cf3) ([bfa7f16](https://github.com/y-miyazaki/config/commit/bfa7f165d3beef425920c4a0ec3c4b3daeb363ea))
- Finalize all pins v1.8.74 (1ad5d9f) ([23e5cf3](https://github.com/y-miyazaki/config/commit/23e5cf3067e2caa53307b6f49d88545bd74af7f5))
- Pin all to release v1.8.74 (d570e36) ([1ad5d9f](https://github.com/y-miyazaki/config/commit/1ad5d9f7b781973719050e6706e1f8404a1dba1a))
- Pin all to v1.8.74 (0d6469d) ([d570e36](https://github.com/y-miyazaki/config/commit/d570e36f3ab8015497d1de41926a2de3a0609952))
- Append run log [skip ci] (loop) ([0d6469d](https://github.com/y-miyazaki/config/commit/0d6469d1fccff1d211f9294bd261a6b5f6f3e4bf))
- Update state [skip ci] (loop) ([6759a6f](https://github.com/y-miyazaki/config/commit/6759a6fc05984371e431bf5f03ac449d2392f5fc))
- Append run log [skip ci] (loop) ([c1fc524](https://github.com/y-miyazaki/config/commit/c1fc52428cee9ae4596590aaa6778801a685074f))
- Update state [skip ci] (loop) ([ef04123](https://github.com/y-miyazaki/config/commit/ef041237d0e8aee6902e55efd6e3262dfebb9344))
- Append run log [skip ci] (loop) ([c0dbfd5](https://github.com/y-miyazaki/config/commit/c0dbfd5cf64350efedefc589211af99f72102dee))
- Update state [skip ci] (loop) ([75effa4](https://github.com/y-miyazaki/config/commit/75effa4162fa8c718a740c85c55d5cc31870f390))

#### Dependencies

- Update dependency aqua:cli/cli to v2.97.0 (#614) (mise) ([49e567d](https://github.com/y-miyazaki/config/commit/49e567d6c2c7031171de38d0953e8965c150f649))

## [1.8.73] - 2026-08-07

### Changed

- Align pins to v1.8.73 (f08036e) ([12cc27f](https://github.com/y-miyazaki/config/commit/12cc27ffd4af7d8bb74633e5f99c0cfebf4a9f46))
- Finalize all pins v1.8.73 (b684b75) ([f08036e](https://github.com/y-miyazaki/config/commit/f08036eec97fcf6d488b7f0a522b0feae0fc37be))
- Pin all to release v1.8.73 (6b0c617) ([b684b75](https://github.com/y-miyazaki/config/commit/b684b75c08f498cfb835fe0d2e4099732e4bb375))
- Pin all to v1.8.73 (5b36087) ([6b0c617](https://github.com/y-miyazaki/config/commit/6b0c61753ee16623602896438378c9549a38fcfc))
- Promote state for PR #608 [skip ci] (loop) ([15e3293](https://github.com/y-miyazaki/config/commit/15e32938c8b24c828b2c4276b0db961b90683891))
- Loop-automated update (attempt 1) (#608) ([a89b4dd](https://github.com/y-miyazaki/config/commit/a89b4dd365f73c495723d277a08454d3e4dc815e))
- Append run log [skip ci] (loop) ([1061566](https://github.com/y-miyazaki/config/commit/1061566db3e13922db87574d58dee4dd292ae6ef))
- Update state [skip ci] (loop) ([449a4e6](https://github.com/y-miyazaki/config/commit/449a4e6904996fc5b42b82c646da721013c02c8c))
- Update mise lockfile (ci) ([274f1a2](https://github.com/y-miyazaki/config/commit/274f1a282f728dac886790df763e46b2a81032dd))

#### Dependencies

- Update dependency aqua:github/copilot-cli to v1.0.77 (#613) (mise) ([5b36087](https://github.com/y-miyazaki/config/commit/5b360874032e4e43e2c3e153766eba097147c080))
- Update dependency aqua:aws/aws-cli to v2.36.13 (#612) (mise) ([e20b938](https://github.com/y-miyazaki/config/commit/e20b9381bfd8069ec1217650257c6596291bdce6))
- Update github/codeql-action action to v4.37.4 (#606) (github-actions) ([92bbb17](https://github.com/y-miyazaki/config/commit/92bbb176fa81bd0875e82d9c174b50417b3ad1c2))
- Update dependency pnpm to v11.18.0 (#596) (mise) ([2df538d](https://github.com/y-miyazaki/config/commit/2df538d30a364a7e1f43063bfaf7a7d647c87b88))
- Update dependency pipx:headroom-ai to v0.33.0 (#605) (mise) ([7ce6944](https://github.com/y-miyazaki/config/commit/7ce6944b89fac3516122ce7054f8afdd410f440b))
- Update dependency aqua:jdx/usage to v4.1.0 (#607) (mise) ([5892e85](https://github.com/y-miyazaki/config/commit/5892e8538e38a0e7f8f760b33318c2a1910e292f))
- Update dependency tcort/markdown-link-check to v3.15.0 (#610) (pre-commit-config-tool-version) ([5f6334b](https://github.com/y-miyazaki/config/commit/5f6334bcee8d601b1eb681b7dbb7c8a718320bf3))
- Update mise to v2026.7.18 (#611) (github-actions-tool-version) ([bd65f2d](https://github.com/y-miyazaki/config/commit/bd65f2df840623f1450753a5a2844e4df1b498a8))
- Update dependency aqua:aws/aws-cli to v2.36.12 (#609) (mise) ([785c69a](https://github.com/y-miyazaki/config/commit/785c69aec9a3c656da86e49dc7e01bcd9da4de84))
- Add rules for grouping markdown-link-check updates and custom manager for version updates in workflows (markdown-link-check) ([e3e4fdf](https://github.com/y-miyazaki/config/commit/e3e4fdf2dd62c225a563ec0410e56da325c2448a))
- Update dependency aqua:suzuki-shunsuke/pinact to v4.1.1 (#603) (mise) ([71297ac](https://github.com/y-miyazaki/config/commit/71297ac14a3825bc7072034aec187d8deffda131))
- Update dependency aqua:github/copilot-cli to v1.0.76 (#602) (mise) ([31869f6](https://github.com/y-miyazaki/config/commit/31869f6f7862e0f8792fde6de09f7b0cc9c5cebd))
- Update semgrep to v1.172.0 (#598) (semgrep) ([61995eb](https://github.com/y-miyazaki/config/commit/61995ebfe749448d5a454a77454f8e6c891220f6))
- Update dependency aqua to v2.62.2 (#601) (mise) ([b6d0e94](https://github.com/y-miyazaki/config/commit/b6d0e946167330324752b63880b27d93fd5513b1))
- Update mise to v2026.7.17 (#600) (github-actions-tool-version) ([6d60c52](https://github.com/y-miyazaki/config/commit/6d60c52b9377a346fad7d063e258e53c739de07d))
- Update dependency aqua:aws/aws-cli to v2.36.11 (#599) (mise) ([584b98b](https://github.com/y-miyazaki/config/commit/584b98b018aa93988e548931ada6dbe5fbdfc740))

## [1.8.72] - 2026-08-05

### Changed

- Align pins to v1.8.72 (f6417a9) ([dc7cc48](https://github.com/y-miyazaki/config/commit/dc7cc483999778be261c384ab36f8a923f1a1685))
- Finalize all pins v1.8.72 (e841cf4) ([f6417a9](https://github.com/y-miyazaki/config/commit/f6417a973be4e65076f589738f1c7776e8fe9926))
- Pin all to release v1.8.72 (45f2e16) ([e841cf4](https://github.com/y-miyazaki/config/commit/e841cf4f85c9f5fa9742c8110933e3c49feebb9f))
- Pin all to v1.8.72 (ce39f8f) ([45f2e16](https://github.com/y-miyazaki/config/commit/45f2e16b317673a9aeaefbef4bdb9050d449a92c))
- Update apm lockfile and remove deprecated hooks ([a1753c4](https://github.com/y-miyazaki/config/commit/a1753c4cee1bad414132a5347238770ce6991da7))
- Update mise lockfile (ci) ([a1bc6fd](https://github.com/y-miyazaki/config/commit/a1bc6fdc5d6fc9086a6330438a6f4195bc62e661))

#### Dependencies

- Update dependency astral-sh/uv to v0.12.0 (#591) (github-actions-tool-version) ([ce39f8f](https://github.com/y-miyazaki/config/commit/ce39f8f5e2330ca2596e7796a61982eef4d8c9fe))
- Update dependency aqua:astral-sh/uv to v0.12.0 (#592) (mise) ([964651a](https://github.com/y-miyazaki/config/commit/964651a4fae96c386e7c0abb916cafbf59da9dff))
- Update lean-ctx to v3.9.13 (#594) (apm-mcp) ([22473db](https://github.com/y-miyazaki/config/commit/22473db334f3ed9afe040b0df8de5910b5b5f7de))
- Update mise to v2026.7.16 (#595) (github-actions-tool-version) ([0c40457](https://github.com/y-miyazaki/config/commit/0c404575523105843fe3b7f6ffe6bc651715d258))
- Add rules to group updates for uv package across GitHub Actions workflow inputs (uv) ([c0bc631](https://github.com/y-miyazaki/config/commit/c0bc631f39018f75e8f6668678b53fcb6e551589))
- Update dependency npm:markdown-link-check to v3.15.0 (#593) (mise) ([1d0dc2c](https://github.com/y-miyazaki/config/commit/1d0dc2c6bad43f3bbf0e8d8e721cd53ebfc3ca58))
- Update dependency aqua:aws/aws-cli to v2.36.10 (#590) (mise) ([c248a7b](https://github.com/y-miyazaki/config/commit/c248a7bc89091de537826e2b448a3c90045550cd))
- Update dependency awslabs.aws-pricing-mcp-server to v1.0.32 (#589) (apm-mcp) ([c568c7f](https://github.com/y-miyazaki/config/commit/c568c7fd1587b3d1d3f5d4fdaf3c3a848da97bf4))
- Update dependency awslabs.aws-documentation-mcp-server to v1.1.28 (#588) (apm-mcp) ([6d902bb](https://github.com/y-miyazaki/config/commit/6d902bba3c1afcbb2e6bcd64db96c0148a69e130))
- Update dependency aqua:astral-sh/uv to v0.11.33 (#587) (mise) ([3b9c269](https://github.com/y-miyazaki/config/commit/3b9c26941e53ca12659a7257c8f3610e3150cf90))
- Update dependency astral-sh/uv to v0.11.33 (#586) (github-actions-tool-version) ([c58ea48](https://github.com/y-miyazaki/config/commit/c58ea48c9c053784af4782c99b6a085ca6f8ea39))

## [1.8.71] - 2026-08-04

### Changed

- Align pins to v1.8.71 (8612741) ([440ddde](https://github.com/y-miyazaki/config/commit/440ddde6c890c53276715265e0e53e3d7543d371))
- Finalize all pins v1.8.71 (94a949a) ([8612741](https://github.com/y-miyazaki/config/commit/8612741d8f077d90272d8ce341d070b49fbe4a62))
- Pin all to release v1.8.71 (91d3576) ([94a949a](https://github.com/y-miyazaki/config/commit/94a949a3dd6261833c732ab9263df55d6e215193))
- Pin all to v1.8.71 (2a450f8) ([91d3576](https://github.com/y-miyazaki/config/commit/91d35766537aab5d2440ff71c491e5c8fb8c6656))
- Update dependencies and remove lean-ctx hooks from common hooks packages ([a78869d](https://github.com/y-miyazaki/config/commit/a78869dcfce3add88997391ff5aa4ce102875683))
- Promote state for PR #578 [skip ci] (loop) ([c398036](https://github.com/y-miyazaki/config/commit/c3980366b9c43aecae66d4e4ae09b1a72e52d848))
- Promote state for PR #579 [skip ci] (loop) ([937d11d](https://github.com/y-miyazaki/config/commit/937d11d7bcadabbc22b6e4b489d86c515dec10ac))
- Loop-automated update (attempt 1) (#578) ([f279b75](https://github.com/y-miyazaki/config/commit/f279b7586b787a327fbcfd2435404ddb079104cc))
- Loop-automated update (attempt 1) (#579) ([73d6696](https://github.com/y-miyazaki/config/commit/73d6696243d5927132c0d41bf5242fcc79f68ac6))
- Append run log [skip ci] (loop) ([35d5bbb](https://github.com/y-miyazaki/config/commit/35d5bbb596dd2e00c9fa4e5c0e3d91b090357921))
- Update state [skip ci] (loop) ([c01d8ed](https://github.com/y-miyazaki/config/commit/c01d8ed91b7909a29292415c8e9cee69f3d219c4))
- Append run log [skip ci] (loop) ([89f290a](https://github.com/y-miyazaki/config/commit/89f290a7080bbae55c32e78a44008afd5ed2c700))
- Update state [skip ci] (loop) ([f1b9cde](https://github.com/y-miyazaki/config/commit/f1b9cdea440f37b5372689189ddbd06080bc34f5))
- Promote state for PR #558 [skip ci] (loop) ([120817e](https://github.com/y-miyazaki/config/commit/120817e422c16790b6b18934a9d44f4e2b98fa82))
- Loop-automated update (attempt 1) (#558) ([8d2e447](https://github.com/y-miyazaki/config/commit/8d2e447978ad9a6eb4f1decf608803d880932246))
- Promote state for PR #564 [skip ci] (loop) ([8ac3a83](https://github.com/y-miyazaki/config/commit/8ac3a8329b8d5594bb4287cbdaa4ecce37c8d9be))
- Loop-automated update (attempt 1) (#564) ([a424479](https://github.com/y-miyazaki/config/commit/a424479b83ab7c63920aed687e904cb5d57d6fee))
- Update APM CLI version and refine configuration ([9fcb7b7](https://github.com/y-miyazaki/config/commit/9fcb7b774925da5469f9a144f069981698d78181))
- Append run log [skip ci] (loop) ([60601bb](https://github.com/y-miyazaki/config/commit/60601bb7c2702518b49a9110d1542002508957c5))
- Update state [skip ci] (loop) ([21dec2e](https://github.com/y-miyazaki/config/commit/21dec2ef84f317a317df9ee3475a488c5b71d1cc))

#### Dependencies

- Update dependency mcp-compressor to v0.31.7 (#585) (apm-mcp) ([2a450f8](https://github.com/y-miyazaki/config/commit/2a450f8c52d9d9365521238cfe6b7fbfef96ad4e))
- Update Node.js to v24.18.1 (#584) (github-actions-tool-version) ([622a0bd](https://github.com/y-miyazaki/config/commit/622a0bd78e18dcdc8efa21afadad38513f5d8bbe))
- Update dependency aqua:mvdan/gofumpt to v0.11.0 (#580) (mise) ([49896eb](https://github.com/y-miyazaki/config/commit/49896ebed0cc94eaebd335260b4286b38764a5c1))
- Update dependency github:microsoft/waza to v0.38.4 (#583) (mise) ([62c01a0](https://github.com/y-miyazaki/config/commit/62c01a05aa064d84402e5ef12ffc9c74aef9e8f1))
- Update dependency aqua:aws/aws-cli to v2.36.9 (#582) (mise) ([2f457e1](https://github.com/y-miyazaki/config/commit/2f457e1206f0ee6e49a1e7d7513aeb6aff51f8dd))
- Update mise to v2026.7.15 (#581) (github-actions-tool-version) ([d4b0e15](https://github.com/y-miyazaki/config/commit/d4b0e150916b947500495e90b7a0b8b0f62f16dc))
- Update dependency npm:markdownlint-cli2 to v0.23.2 (#577) (mise) ([43086a2](https://github.com/y-miyazaki/config/commit/43086a245178b58e238aa1de9edf58ca4ec9b9ea))
- Update zizmor to v1.28.0 (#538) (zizmor) ([3437c1c](https://github.com/y-miyazaki/config/commit/3437c1cfad1b43c456b703439c9bda2b87e307f7))
- Update jdx/mise-action action to v4.2.3 (#565) (github-actions) ([3a681da](https://github.com/y-miyazaki/config/commit/3a681da1eff51d2160b50fc5903950eae56e2273))
- Update zizmorcore/zizmor-action action to v0.6.1 (#559) (github-actions) ([c74c294](https://github.com/y-miyazaki/config/commit/c74c294149e0219192f1811e599a9493d5e20b00))
- Update dependency aqua:jdx/usage to v4 (#573) (mise) ([2b6ea05](https://github.com/y-miyazaki/config/commit/2b6ea05286765c1cf8b1edda32a4d0c41dde7ff2))
- Update goreleaser to v2.17.1 (#576) (goreleaser) ([a295c74](https://github.com/y-miyazaki/config/commit/a295c744deee12931a3396cabbd693567f2b98d8))
- Update mise to v2026.7.14 (#575) (github-actions-tool-version) ([65e23f2](https://github.com/y-miyazaki/config/commit/65e23f2695db1eaac86dbea3b912952eb9bc318e))
- Update dependency aqua:air-verse/air to v1.67.3 (#574) (mise) ([748c1d5](https://github.com/y-miyazaki/config/commit/748c1d5079b0891fb4dc740c9a53db2e6bb0b2c7))
- Update dependency claude to v2.1.220 (#571) (mise) ([220b3f8](https://github.com/y-miyazaki/config/commit/220b3f832f396f9c765cb81e0f7a951656ac6b38))
- Update dependency @upstash/context7-mcp to v3.2.5 (#570) (apm-mcp) ([cd956d6](https://github.com/y-miyazaki/config/commit/cd956d6efcfbdeb6568bb5b8edb1c0065778068a))
- Update dependency claude to v2.1.219 (#569) (mise) ([73e0e8f](https://github.com/y-miyazaki/config/commit/73e0e8f0a7a03399af8f16e86011bf0ba690ca7f))
- Update dependency aqua:github/copilot-cli to v1.0.75 (#568) (mise) ([a5630e9](https://github.com/y-miyazaki/config/commit/a5630e931f6e6f88a4f5030a28c59073b005de58))
- Update mise to v2026.7.13 (#566) (github-actions-tool-version) ([40e2139](https://github.com/y-miyazaki/config/commit/40e213904a000febc772d93911f5c5e9505ff755))
- Update dependency aqua:aws/aws-cli to v2.36.8 (#567) (mise) ([fe5a7a5](https://github.com/y-miyazaki/config/commit/fe5a7a583f329b0d208ea45a6d7f57fa03cef338))

## [1.8.70] - 2026-07-31

### Changed

- Align pins to v1.8.70 (303df93) ([0efe29e](https://github.com/y-miyazaki/config/commit/0efe29e32111eef33581f20429dad2c535e5226a))
- Finalize all pins v1.8.70 (04507fc) ([303df93](https://github.com/y-miyazaki/config/commit/303df93309a3b2f1df07096ca23d83bcdb0a472b))
- Pin all to release v1.8.70 (8ae35cb) ([04507fc](https://github.com/y-miyazaki/config/commit/04507fce0ea8186052bc4b51522ee0ba569acc8e))
- Pin all to v1.8.70 (a12ad75) ([8ae35cb](https://github.com/y-miyazaki/config/commit/8ae35cbed43494288f741204cda4702d948eea87))
- Update MCP configuration and documentation ([a12ad75](https://github.com/y-miyazaki/config/commit/a12ad757efde9cbf16f2a8381b2855aab93f5efb))
- Update cron schedule to run weekly on Mondays (docs-updater) ([15b5f8c](https://github.com/y-miyazaki/config/commit/15b5f8c2c3621e83456945d050bd4ec471b71c04))
- Append run log [skip ci] (loop) ([d791992](https://github.com/y-miyazaki/config/commit/d7919923dcdb9a7781112ce7d7106fed6608d0e1))
- Update state [skip ci] (loop) ([df0803b](https://github.com/y-miyazaki/config/commit/df0803bb001760d6ad962039809f8a0e40d90090))
- Promote state for PR #554 [skip ci] (loop) ([6c120fa](https://github.com/y-miyazaki/config/commit/6c120fac0bf39e8ab8de2be3b10a9dc01ee50102))
- Automated documentation update (loop-docs-updater) (#554) (docs-updater) ([a6f237b](https://github.com/y-miyazaki/config/commit/a6f237b3bfc214f70c3aa61e39fa2717cfdf4d90))
- Update apm.lock.yaml and improve documentation references ([f50999a](https://github.com/y-miyazaki/config/commit/f50999af9c4e9e96f11eb39003371d9edc3bb5f9))
- Append run log [skip ci] (loop) ([71213d9](https://github.com/y-miyazaki/config/commit/71213d96a3752f17911e1a314fec9a20c926558f))
- Update state [skip ci] (loop) ([1a0fa7e](https://github.com/y-miyazaki/config/commit/1a0fa7ee24db4821a5dd4f90383e78f22117fec9))
- Append run log [skip ci] (loop) ([24e4915](https://github.com/y-miyazaki/config/commit/24e4915a68570cd0e9e1d5901ffec6502d64310c))
- Update state [skip ci] (loop) ([e9d5bf6](https://github.com/y-miyazaki/config/commit/e9d5bf69ff8cb6fc2b36ab0f2b64bea59bb9ab18))

#### Dependencies

- Update dependency aqua:github/copilot-cli to v1.0.74 (#563) (mise) ([e63046a](https://github.com/y-miyazaki/config/commit/e63046afe93804d88277a95f4c6af01dfd7b3bf9))
- Update dependency astral-sh/uv to v0.11.32 (#561) (github-actions-tool-version) ([fa02dd4](https://github.com/y-miyazaki/config/commit/fa02dd4f52e2315450ca2bece95706b6cde8c38a))
- Update dependency aqua:vektra/mockery to v3.7.2 (#560) (mise) ([8191f79](https://github.com/y-miyazaki/config/commit/8191f79cafce20afa50101a13c1297c94c117dd2))
- Update dependency aqua:astral-sh/uv to v0.11.32 (#562) (mise) ([d6abef7](https://github.com/y-miyazaki/config/commit/d6abef76c374a15777ffeb98464ee0aa7b0a2d11))
- Update dependency aqua:aws/aws-cli to v2.36.7 (#557) (mise) ([149c3b5](https://github.com/y-miyazaki/config/commit/149c3b5d0a5b2d91affb9bd5b4651e25775722fa))
- Update dependency pnpm to v11.17.0 (#556) (mise) ([f0c1701](https://github.com/y-miyazaki/config/commit/f0c1701ab3f8a1cd3a6fd92c6ab13c9a68be4929))
- Update dependency aqua:aws/aws-sam-cli to v1.164.0 (#552) (mise) ([baff0a9](https://github.com/y-miyazaki/config/commit/baff0a9b3d0c0b66341e20ee65d8bb48f353ff12))

## [1.8.69] - 2026-07-30

### Changed

- Align pins to v1.8.69 (bd470e3) ([51950c7](https://github.com/y-miyazaki/config/commit/51950c792619ebba231694b6b528ec96ba7f8318))
- Finalize all pins v1.8.69 (641b6fd) ([bd470e3](https://github.com/y-miyazaki/config/commit/bd470e36adc4935cba33b1fdef81802d5b11dcf7))
- Pin all to release v1.8.69 (fd884a8) ([641b6fd](https://github.com/y-miyazaki/config/commit/641b6fd43c2e86a06f68aebb2b3882a68f9a0772))
- Pin all to v1.8.69 (4fb123c) ([fd884a8](https://github.com/y-miyazaki/config/commit/fd884a830d77961a6acf12977d9590982b152894))
- Update apm.lock.yaml and SKILL.md files ([4fb123c](https://github.com/y-miyazaki/config/commit/4fb123c1993d4c5c71c897dc8d2cd5af2ecfdd22))
- Update lockfiles and documentation references ([b25edfd](https://github.com/y-miyazaki/config/commit/b25edfd61de97e8a8d09cc82afdb797067676e7b))
- Remove redundant security reference from AGENTS.md ([c649cbf](https://github.com/y-miyazaki/config/commit/c649cbf59316e428a2c7fda0b91a16e22a662cb1))

#### Dependencies

- Update dependency aqua:getsops/sops to v3.13.3 (#553) (mise) ([a71ac87](https://github.com/y-miyazaki/config/commit/a71ac87ca316b177bd94379fd3e624d31ed6aba9))
- Update mise to v2026.7.12 (#551) (github-actions-tool-version) ([0f176ee](https://github.com/y-miyazaki/config/commit/0f176eef0cb0c1ef0446e7671cb2b5530b316383))
- Update dependency pnpm to v11.16.0 (#549) (mise) ([5b8addc](https://github.com/y-miyazaki/config/commit/5b8addcafeaee14cd8c88bf14c5866e1d8c4dfa0))
- Update aws-actions/configure-aws-credentials action to v6.2.3 (#548) (github-actions) ([914609a](https://github.com/y-miyazaki/config/commit/914609a447b1c14ae114562991d3ae3286343d86))
- Update dependency claude to v2.1.218 (#550) (mise) ([a65c541](https://github.com/y-miyazaki/config/commit/a65c54146adea06183aaf088e3d2b290404cbd93))

## [1.8.68] - 2026-07-29

### Fixed

- Remove unnecessary note about external file requirement (AGENTS) ([e0c0411](https://github.com/y-miyazaki/config/commit/e0c0411bdeb323efb3a5b9b8a189041603435ed4))

### Changed

- Align pins to v1.8.68 (7e230ae) ([53f57d7](https://github.com/y-miyazaki/config/commit/53f57d73b95ba741c14e805c08054c6c95ef570b))
- Finalize all pins v1.8.68 (8540281) ([7e230ae](https://github.com/y-miyazaki/config/commit/7e230aecc3007d1c7e8263e41bf3b7eb79d265bd))
- Pin all to release v1.8.68 (41b57f3) ([8540281](https://github.com/y-miyazaki/config/commit/85402819f6c324a49898fd655e82866d1cd914c0))
- Pin all to v1.8.68 (7bc1ab1) ([41b57f3](https://github.com/y-miyazaki/config/commit/41b57f3a4457938c174053b3e02275e1a25c4ca1))
- Streamline AGENTS.md for clarity and operational focus ([7bc1ab1](https://github.com/y-miyazaki/config/commit/7bc1ab1b386c5ee8b8af480e449bf6fe87fc0a9b))
- Append run log [skip ci] (loop) ([d4c20b9](https://github.com/y-miyazaki/config/commit/d4c20b909c60484041a6d56e4b216051a7373a1a))
- Update mise lockfile (ci) ([0e6b118](https://github.com/y-miyazaki/config/commit/0e6b11887b6ea6be0215edc379f79569d3958985))
- Append run log [skip ci] (loop) ([4b0876d](https://github.com/y-miyazaki/config/commit/4b0876d45bdddb7b4985a335107c2ffb374e5225))
- Append run log [skip ci] (loop) ([9c46b1f](https://github.com/y-miyazaki/config/commit/9c46b1ff8293d7b27c54feb389d93b06f6e505d6))
- Enhance failure diagnostics and logging in loop actions ([98a56ea](https://github.com/y-miyazaki/config/commit/98a56ea75d4b3ccfe0d4335abe4ecec7532b8de4))
- Append run log [skip ci] (loop) ([f480016](https://github.com/y-miyazaki/config/commit/f480016bd8d2aea52bcd4b5066b7b63e21285003))
- Append run log [skip ci] (loop) ([cc774ea](https://github.com/y-miyazaki/config/commit/cc774ea304f23045c696258895c9ee9d3a1761ed))
- Promote state for PR #542 [skip ci] (loop) ([9f4f95e](https://github.com/y-miyazaki/config/commit/9f4f95e01201936d6e13b776b82d4a95ae4e723d))
- Loop-automated update (attempt 1) (#542) ([0c09491](https://github.com/y-miyazaki/config/commit/0c09491a0b628d5931b5ddcbe4a44a9f174dcba6))
- Append run log [skip ci] (loop) ([ee577fc](https://github.com/y-miyazaki/config/commit/ee577fc50e39f576abd18cb868531aa5319b9101))
- Update state [skip ci] (loop) ([b72a439](https://github.com/y-miyazaki/config/commit/b72a43928b741c947951ebd906f78fa49ea351c5))
- Append run log [skip ci] (loop) ([bb5c8c8](https://github.com/y-miyazaki/config/commit/bb5c8c8e0b8d35e3031d67e9a12e4d8d9924bf8c))
- Update state [skip ci] (loop) ([062440c](https://github.com/y-miyazaki/config/commit/062440c7b8d8a07706c53fe2572e32b23e2bc415))
- Append run log [skip ci] (loop) ([1be8ef3](https://github.com/y-miyazaki/config/commit/1be8ef34dbc1cc1866a78ed7129c70712bfc65db))
- Update state [skip ci] (loop) ([fe572c0](https://github.com/y-miyazaki/config/commit/fe572c0d0e20ffd3a0edaff1ff4d247e61a1515f))
- Append run log [skip ci] (loop) ([ed1e0e2](https://github.com/y-miyazaki/config/commit/ed1e0e29a11542a5cdb81f33840554c429c04b05))
- Update state [skip ci] (loop) ([07ee89f](https://github.com/y-miyazaki/config/commit/07ee89f77933fe4d3db54c2b04dc1be4b4604d11))
- Append run log [skip ci] (loop) ([4c8dd51](https://github.com/y-miyazaki/config/commit/4c8dd51d7c874b25ccb42fdb3c6b36f6986189a1))
- Update state [skip ci] (loop) ([68ae266](https://github.com/y-miyazaki/config/commit/68ae266714f85d3a6b9bcb90bfb6a43a4de5d904))

#### Dependencies

- Update dependency aqua:aws/aws-cli to v2.36.6 (#545) (mise) ([02f4ddb](https://github.com/y-miyazaki/config/commit/02f4ddbb3edd808c939de6f0203733685be83392))
- Update dependency awslabs.aws-documentation-mcp-server to v1.1.27 (#544) (apm-mcp) ([a7dc171](https://github.com/y-miyazaki/config/commit/a7dc17170e3f0eb4f9a3b1d8e61ecbd76eb224eb))
- Update dependency aqua:air-verse/air to v1.67.2 (#543) (mise) ([6442ebb](https://github.com/y-miyazaki/config/commit/6442ebb7d9089d66152917da7fa2ec30b7942a23))
- Update github/codeql-action action to v4.37.3 (#540) (github-actions) ([2a9b2bf](https://github.com/y-miyazaki/config/commit/2a9b2bfa5f10321a7c9b20dfa0d184f60625d705))
- Update dependency aqua:go-swagger/go-swagger to v0.35.3 (#541) (mise) ([2ec3020](https://github.com/y-miyazaki/config/commit/2ec302085ffd762c60d26df83c11a5167711bef1))

## [1.8.67] - 2026-07-29

### Changed

- Align pins to v1.8.67 (21ec79c) ([f22c135](https://github.com/y-miyazaki/config/commit/f22c135bc8b0bb577de24e41384771909be679b4))
- Finalize all pins v1.8.67 (bf57b81) ([21ec79c](https://github.com/y-miyazaki/config/commit/21ec79cfb0eb6e5a462a83ff2296c1df6f6c9caa))
- Pin all to release v1.8.67 (01cb8dd) ([bf57b81](https://github.com/y-miyazaki/config/commit/bf57b8188549426d8d881b242bb2a6d00887fec3))
- Pin all to v1.8.67 (a30eea1) ([01cb8dd](https://github.com/y-miyazaki/config/commit/01cb8ddbe595a5f012cf06e965be3d443875b81c))
- Append run log [skip ci] (loop) ([a30eea1](https://github.com/y-miyazaki/config/commit/a30eea1620d851f9d1b37b9b0e58ef9efc38ea3c))
- Update state [skip ci] (loop) ([913ff9c](https://github.com/y-miyazaki/config/commit/913ff9c5aee06011f4f154c7e494122917b26415))
- Append run log [skip ci] (loop) ([506eae4](https://github.com/y-miyazaki/config/commit/506eae4cdde59bea8e6afc7f1d1f6a99d513a229))
- Update state [skip ci] (loop) ([b28a2a7](https://github.com/y-miyazaki/config/commit/b28a2a740eeba6d0355d1def065710ecd9d9f09d))
- Update mise lockfile (ci) ([2385dd8](https://github.com/y-miyazaki/config/commit/2385dd8c0edf9f15ceb94b361f3215ff37bc54ec))
- Update mise lockfile (ci) ([636e008](https://github.com/y-miyazaki/config/commit/636e008192e4cd1a40d26626d692f7f80732c302))
- Clear_pending state for PR #527 [skip ci] (loop) ([6140578](https://github.com/y-miyazaki/config/commit/6140578d7b976f1b2107f310280b95badbd7f70d))

#### Dependencies

- Update astral-sh/setup-uv action to v9 (#539) (github-actions) ([378d717](https://github.com/y-miyazaki/config/commit/378d717ae80b7fff0a1ee39709a817f1305c05b6))
- Update dependency npm:prettier to v3.9.6 (#536) (mise) ([ed7560d](https://github.com/y-miyazaki/config/commit/ed7560d6d961b8ead81d40e3338944ad1d597ab1))
- Update github/codeql-action action to v4.37.2 (#530) (github-actions) ([25ae455](https://github.com/y-miyazaki/config/commit/25ae455c11bc192902668b0f784cea0441432265))
- Update dependency pipx:pre-commit to v4.6.1 (#537) (mise) ([2fe002f](https://github.com/y-miyazaki/config/commit/2fe002f6e4523e0cb1a5db5f5c72a8c365f28889))
- Update dependency aqua:astral-sh/uv to v0.11.31 (#535) (mise) ([ba14749](https://github.com/y-miyazaki/config/commit/ba14749916829d7872297acc728367fe9accb05c))
- Update dependency astral-sh/uv to v0.11.31 (#534) (github-actions-tool-version) ([c334560](https://github.com/y-miyazaki/config/commit/c33456035d5d4fe6f5bf1cc58b1390107c2f4382))
- Update dependency claude to v2.1.217 (#533) (mise) ([60ebda4](https://github.com/y-miyazaki/config/commit/60ebda4ae5b4039f5bd76656d4be6ff965a3edba))
- Update dependency aqua:aws/aws-cli to v2.36.5 (#532) (mise) ([3030300](https://github.com/y-miyazaki/config/commit/3030300aff47f8f5dd1c47bf665c7052a3a5f3de))
- Update dependency aqua to v2.62.1 (#531) (mise) ([6a1402f](https://github.com/y-miyazaki/config/commit/6a1402f439216938279c805b9483c2557ae1677b))
- Update dependency aqua:go-swagger/go-swagger to v0.35.2 (#528) (mise) ([4816d86](https://github.com/y-miyazaki/config/commit/4816d865e6fd87f6864c05a99b1c8ad7194f3ad1))

## [1.8.66] - 2026-07-28

### Changed

- Align pins to v1.8.66 (2120153) ([959eaf7](https://github.com/y-miyazaki/config/commit/959eaf7c4203a2a4a71dcdd553155f7876c3b93f))
- Finalize all pins v1.8.66 (0af2cdf) ([2120153](https://github.com/y-miyazaki/config/commit/21201537b6f1f7cfd6b784e7c8192bf9052ea40c))
- Pin all to release v1.8.66 (c5c0909) ([0af2cdf](https://github.com/y-miyazaki/config/commit/0af2cdff430a0a27ce90b2c52a1f3deb3731cd1e))
- Pin all to v1.8.66 (9f2501c) ([c5c0909](https://github.com/y-miyazaki/config/commit/c5c0909d2960773f810b3d12f158abe383f230fc))
- Append run log [skip ci] (loop) ([5893d8a](https://github.com/y-miyazaki/config/commit/5893d8ae3b6aa507eb02e2404a9cafc19fe6fe74))
- Update state [skip ci] (loop) ([b949b56](https://github.com/y-miyazaki/config/commit/b949b56bec09b86be7beb6b939709fa07618c6a1))

#### Dependencies

- Update dependency aqua:jdx/usage to v3.5.6 (#529) (mise) ([8b324df](https://github.com/y-miyazaki/config/commit/8b324df7c007442709311e727eed89d27855bad8))
- Update dependency claude to v2.1.216 (#526) (mise) ([2c645c9](https://github.com/y-miyazaki/config/commit/2c645c95ff19fd19fb9fc73e957fd9eb09db22bf))
- Update dependency aqua:github/copilot-cli to v1.0.73 (#525) (mise) ([f566309](https://github.com/y-miyazaki/config/commit/f566309bf512e40c9626b12b6a5c3c48b4fab1ed))
- Update dependency aqua:aws/aws-cli to v2.36.4 (#524) (mise) ([af2590a](https://github.com/y-miyazaki/config/commit/af2590aaad75e1327e10ed72aff62dabfb773977))
- Update mise to v2026.7.11 (#523) (github-actions-tool-version) ([da7b8ec](https://github.com/y-miyazaki/config/commit/da7b8ece20ad2ac6a98cb3b813c5cc79f3ea6f34))
- Update dependency aqua:astral-sh/uv to v0.11.30 (#522) (mise) ([aff975a](https://github.com/y-miyazaki/config/commit/aff975a47d1d89f439f2abeb413ad6228cef2ea7))
- Update dependency astral-sh/uv to v0.11.30 (#521) (github-actions-tool-version) ([221677e](https://github.com/y-miyazaki/config/commit/221677e128f69255da64af3347ef65f5a92bb891))
- Update dependency aqua:github/copilot-cli to v1.0.72 (#520) (mise) ([a0cd844](https://github.com/y-miyazaki/config/commit/a0cd84442075b5b46cb51444a99f0ea48369b0a9))
- Update dependency aqua:aws/aws-cli to v2.36.3 (#519) (mise) ([48fd8ac](https://github.com/y-miyazaki/config/commit/48fd8ac66417d2e08fbb95fc218e5c6c414c17e3))

## [1.8.65] - 2026-07-27

### Changed

- Align pins to v1.8.65 (8a1a0fd) ([f657040](https://github.com/y-miyazaki/config/commit/f657040d0394bb5bc20bab8afc2614a40f4f7581))
- Finalize all pins v1.8.65 (0654f52) ([8a1a0fd](https://github.com/y-miyazaki/config/commit/8a1a0fde176521e2b992ba4f3ea0aa119333b648))
- Pin all to release v1.8.65 (8be1aaf) ([0654f52](https://github.com/y-miyazaki/config/commit/0654f52311753a3f1ab0ca83bd3ae52ee14639a6))
- Pin all to v1.8.65 (4df3366) ([8be1aaf](https://github.com/y-miyazaki/config/commit/8be1aafd8e263fb1bf84d3886dadd5ebb33de9d5))
- Update skill metadata and references, add new evaluation task ([4df3366](https://github.com/y-miyazaki/config/commit/4df3366edc9a566057aa5f0f42547af575bcf2fa))

## [1.8.64] - 2026-07-27

### Changed

- Align pins to v1.8.64 (faab08e) ([9769219](https://github.com/y-miyazaki/config/commit/976921963baecd15914afd31c39b13d3b6dd3bc5))
- Finalize all pins v1.8.64 (a07fe1b) ([faab08e](https://github.com/y-miyazaki/config/commit/faab08e963cabefc61b34524a3edff97cfcac544))
- Pin all to release v1.8.64 (e8e7b4c) ([a07fe1b](https://github.com/y-miyazaki/config/commit/a07fe1bc074682ced1a1ecfc320d2f94fbb68291))
- Pin all to v1.8.64 (ffd730b) ([e8e7b4c](https://github.com/y-miyazaki/config/commit/e8e7b4c4a5b67c33331236d77a3fb4dfa6c7706f))
- Align pins to v1.8.64 (c119437) ([ffd730b](https://github.com/y-miyazaki/config/commit/ffd730b781800ac40a42e818d42abb82ae471edb))
- Finalize all pins v1.8.64 (381c992) ([30a214b](https://github.com/y-miyazaki/config/commit/30a214b2703899aeb5698727396d188f3902a436))
- Pin all to release v1.8.64 (eda12c9) ([594b8bc](https://github.com/y-miyazaki/config/commit/594b8bc26e9842877a8ec0c37ce45a720d0aea2e))
- Pin all to v1.8.64 (e5fcd6b) ([68b416f](https://github.com/y-miyazaki/config/commit/68b416fdf84a8b3388e0a0c46323947a5390b921))
- Promote state for PR #516 [skip ci] (loop) ([30d50c7](https://github.com/y-miyazaki/config/commit/30d50c7c0fbb3c0f96e6270a2d74d8853f45dc95))
- Loop-automated update (attempt 1) (#516) ([bc96a34](https://github.com/y-miyazaki/config/commit/bc96a34a2207724651aee2d8085006f697f26174))
- Append run log [skip ci] (loop) ([259aa08](https://github.com/y-miyazaki/config/commit/259aa084ba0108f6366a59d9622c460922dad73b))
- Update state [skip ci] (loop) ([31ba88a](https://github.com/y-miyazaki/config/commit/31ba88a583afabec647d024240f98c9c73fa6f8a))
- Promote state for PR #513 [skip ci] (loop) ([b7504ca](https://github.com/y-miyazaki/config/commit/b7504ca7d7c4eb13b59def018faed095d1aeed2b))
- Append run log [skip ci] (loop) ([7938f7b](https://github.com/y-miyazaki/config/commit/7938f7b57815558aba38d32f6ba3e695491e4fbc))
- Update state [skip ci] (loop) ([a40febc](https://github.com/y-miyazaki/config/commit/a40febc8c51204108f592ab687d40744b7adaf82))
- Loop-automated update (attempt 1) (#513) ([c25489a](https://github.com/y-miyazaki/config/commit/c25489a2a3cc3fc4e740c03792caff82749f62a0))
- Promote state for PR #514 [skip ci] (loop) ([97f65df](https://github.com/y-miyazaki/config/commit/97f65dfe76f247724da0fd53d3720712bdd7049c))
- Loop-automated update (attempt 1) (#514) ([6531c1f](https://github.com/y-miyazaki/config/commit/6531c1f4a9f02fb5c5abc8f965cde029fca4ef15))
- Update lockfile and add new references for PR body links (apm) ([f52c135](https://github.com/y-miyazaki/config/commit/f52c1350a1a3339299349e3b28d3a7a07f136be3))
- Append run log [skip ci] (loop) ([988f660](https://github.com/y-miyazaki/config/commit/988f660dde9c5f9a7933eee2f58ad5ef69fcee84))
- Update state [skip ci] (loop) ([dcfa1b4](https://github.com/y-miyazaki/config/commit/dcfa1b421a506738dceaabd6e48ba519dc3213e3))
- Append run log [skip ci] (loop) ([55ff870](https://github.com/y-miyazaki/config/commit/55ff870545b430ecc0f0349c32336bd6477fa31b))
- Update state [skip ci] (loop) ([f87dd26](https://github.com/y-miyazaki/config/commit/f87dd2690757e27ede28b1cdf3c2157a340ae13f))
- Update mise lockfile (ci) ([14f9abb](https://github.com/y-miyazaki/config/commit/14f9abb5cd120f455d41f55fc7ef91bdc425d03e))
- Update description and workflow for clarity and precision (code-reviewer) ([a05db10](https://github.com/y-miyazaki/config/commit/a05db106c129e5eea66993ee1ace8b71837e5238))
- Promote state for PR #502 [skip ci] (loop) ([6e8a05a](https://github.com/y-miyazaki/config/commit/6e8a05a95fc0910b5b23984270508e27218d61c6))
- Loop-automated update (attempt 1) (#502) ([18cfe92](https://github.com/y-miyazaki/config/commit/18cfe920d43330af56211697d9bc257040d0d1ee))

#### Dependencies

- Update dependency aqua:air-verse/air to v1.67.1 (#518) (mise) ([7cb42f1](https://github.com/y-miyazaki/config/commit/7cb42f11e9fecbceb071a5d30a936f7742354e2a))
- Update actions/checkout action to v7.0.1 (#517) (github-actions-official) ([e5fcd6b](https://github.com/y-miyazaki/config/commit/e5fcd6b95f7c7287c8c83415b02c8a3e9e4b8d38))
- Update dependency aqua:go-swagger/go-swagger to v0.35.1 (#515) (mise) ([2204b9d](https://github.com/y-miyazaki/config/commit/2204b9dff2a45ab32ef1fc8f9a9b06574445661f))
- Bump actions/setup-python (#509) (github-actions) ([f5f6ad3](https://github.com/y-miyazaki/config/commit/f5f6ad3e00736b54c79e2bcb2b2d4dc09b6bc318))
- Bump actions/checkout (#510) (github-actions) ([f67d55f](https://github.com/y-miyazaki/config/commit/f67d55fd1e6d6c8e69b4e2369da09fd054ef3e91))
- Update actions/setup-python action to v7 (#511) (github-actions) ([e4be73c](https://github.com/y-miyazaki/config/commit/e4be73cbbc9b4da47e6fa464ba7ad1e8289f56ee))
- Update dependency pnpm to v11.15.1 (#508) (mise) ([bb6fa29](https://github.com/y-miyazaki/config/commit/bb6fa298db145289259e339ffc01a9638975715d))
- Lock file maintenance (#507) (mise) ([9a58803](https://github.com/y-miyazaki/config/commit/9a58803c00371872dd0ad52334a046bfea53452b))
- Update dependency pipx:headroom-ai to v0.32.1 (#506) (mise) ([c5a79e9](https://github.com/y-miyazaki/config/commit/c5a79e92593ae02dc397d43c1bb3759c12a218d6))
- Update dependency claude to v2.1.215 (#505) (mise) ([5c5f1f1](https://github.com/y-miyazaki/config/commit/5c5f1f180ce20f2ca75deb8ef17594d451b1385d))
- Update dependency aqua:air-verse/air to v1.66.0 (#501) (mise) ([8632730](https://github.com/y-miyazaki/config/commit/8632730f4fdf66be402ab6faaf80b6b47c2b0d23))
- Update dependency pnpm to v11.15.0 (#503) (mise) ([ea38456](https://github.com/y-miyazaki/config/commit/ea38456639ff9c3f5fc0165e1122782854c939b7))
- Update DavidAnson/markdownlint-cli2-action action to v24.1.0 (#504) (github-actions) ([acc829d](https://github.com/y-miyazaki/config/commit/acc829defd1dc3ea859f77609c4835e9720d8c73))

## [1.8.63] - 2026-07-25

### Changed

- Align pins to v1.8.63 (4453112) ([68ea738](https://github.com/y-miyazaki/config/commit/68ea73851a676a9f2a19b68acd8de7df857eba06))
- Finalize all pins v1.8.63 (2299be4) ([4453112](https://github.com/y-miyazaki/config/commit/44531129e584e57731c8c8d0dcb0154cb4bae0d0))
- Pin all to release v1.8.63 (a824566) ([2299be4](https://github.com/y-miyazaki/config/commit/2299be4bb5b481c1d589e838e50a6414b3b2927e))
- Pin all to v1.8.63 (cf5c960) ([a824566](https://github.com/y-miyazaki/config/commit/a8245662359ab1c9a8d2252aaf38b5b2c682b854))

## [1.8.62] - 2026-07-25

### Changed

- Align pins to v1.8.62 (dfa0b39) ([650d5fe](https://github.com/y-miyazaki/config/commit/650d5fe372f1001ea65edf8bd5b37e8586c5c1f8))
- Finalize all pins v1.8.62 (a15b4d4) ([dfa0b39](https://github.com/y-miyazaki/config/commit/dfa0b39309eb5ef075d543255f05e4d04c85e643))
- Pin all to release v1.8.62 (a46d7f6) ([a15b4d4](https://github.com/y-miyazaki/config/commit/a15b4d40932cb71ce5a0cc863c800285f5b7782c))
- Pin all to v1.8.62 (9fc64fc) ([a46d7f6](https://github.com/y-miyazaki/config/commit/a46d7f616ec8413e0e5cd33fb0e6eac7dd93ac65))
- Append run log [skip ci] (loop) ([cb0a88e](https://github.com/y-miyazaki/config/commit/cb0a88e0815fedd6a54e4189580d8d5f9a78f27e))
- Update state [skip ci] (loop) ([26d46a9](https://github.com/y-miyazaki/config/commit/26d46a9c4065e1ed41bc00c3b5dee038f6757c03))
- Promote state for PR #500 [skip ci] (loop) ([a550aa9](https://github.com/y-miyazaki/config/commit/a550aa9ab65d211540d2be525709d695ada0f69a))
- Loop-automated update (attempt 1) (#500) ([f2fd9f3](https://github.com/y-miyazaki/config/commit/f2fd9f31d5865fcbb414c37e0c1e5231d7fab4da))
- Append run log [skip ci] (loop) ([8d43534](https://github.com/y-miyazaki/config/commit/8d435349f3bc9017daf5ce5935c86ce928b07950))
- Update state [skip ci] (loop) ([d674d9e](https://github.com/y-miyazaki/config/commit/d674d9ece9e9f34b1a266ab7d80ea1855f5e9f7a))
- Promote state for PR #491 [skip ci] (loop) ([938cb9b](https://github.com/y-miyazaki/config/commit/938cb9bf9b55b171319105c185626b272b086102))
- Automated documentation update (loop-docs-triage) (#491) (docs-triage) ([869ca1e](https://github.com/y-miyazaki/config/commit/869ca1e092e894e8ee0ad42492d451cba7bd1ae8))
- Promote state for PR #492 [skip ci] (loop) ([52894f4](https://github.com/y-miyazaki/config/commit/52894f4f8e362fbf77c780224b2b9a63f7a377fb))
- Loop-automated update (attempt 1) (#492) ([1c805be](https://github.com/y-miyazaki/config/commit/1c805be082ec7f2d429f760d259f126fbe463d33))

#### Dependencies

- Update module go:github.com/oapi-codegen/oapi-codegen/v2/cmd/oapi-codegen to v2.8.0 (#494) (mise) ([2fde3c9](https://github.com/y-miyazaki/config/commit/2fde3c9f9b30ac172799ba1a69e15eb89075bdf3))
- Update dependency aqua:bufbuild/buf to v1.72.0 (#496) (mise) ([7ee78bf](https://github.com/y-miyazaki/config/commit/7ee78bff600b63287704771cf2e58a7b2bb429bf))
- Update dependency pnpm to v11.14.0 (#498) (mise) ([f767b8a](https://github.com/y-miyazaki/config/commit/f767b8afe6427d995ad9d3141e57da17c241f62b))
- Update tflint to v0.64.0 (#499) (tflint) ([b008173](https://github.com/y-miyazaki/config/commit/b00817343dacf4ae2b8bababff52126825d9a3a2))
- Update dependency claude to v2.1.214 (#497) (mise) ([18cd0fa](https://github.com/y-miyazaki/config/commit/18cd0fa954657ceedc68d893de3f4e980d68401c))
- Update dependency aqua:aws/aws-cli to v2.36.2 (#495) (mise) ([7a80a19](https://github.com/y-miyazaki/config/commit/7a80a19cbc2fa9543db6c3b0ad07ddf6d45ea27d))
- Update dependency github:microsoft/waza to v0.38.3 (#493) (mise) ([1d8d51f](https://github.com/y-miyazaki/config/commit/1d8d51f1b3892bd7fbd58771b2bb15b2f50d79c2))

## [1.8.61] - 2026-07-24

### Changed

- Align pins to v1.8.61 (10f7147) ([6d375a6](https://github.com/y-miyazaki/config/commit/6d375a6c6262ee59469f39f39c71ddb6b393f494))
- Finalize all pins v1.8.61 (0a112b8) ([10f7147](https://github.com/y-miyazaki/config/commit/10f7147e1b7e3f4349d655f7ef6e3f20c314846c))
- Pin all to release v1.8.61 (526321c) ([0a112b8](https://github.com/y-miyazaki/config/commit/0a112b80cbf78595afc2919cec7e266bb0762658))
- Pin all to v1.8.61 (b572ad2) ([526321c](https://github.com/y-miyazaki/config/commit/526321cd855a64402dc5ee1cd90f824bc05a8ef2))

## [1.8.60] - 2026-07-24

### Changed

- Align pins to v1.8.60 (d23ac04) ([3dbe7c7](https://github.com/y-miyazaki/config/commit/3dbe7c7d97e189c013b004ab69e6e7a4a2615b1d))
- Finalize all pins v1.8.60 (c9b2e15) ([d23ac04](https://github.com/y-miyazaki/config/commit/d23ac04b070af6e1df85cfe175479a9511e6018b))
- Pin all to release v1.8.60 (7becc83) ([c9b2e15](https://github.com/y-miyazaki/config/commit/c9b2e15dbed1f83b45e884008f32b2abbf47b120))
- Pin all to v1.8.60 (d619c8d) ([7becc83](https://github.com/y-miyazaki/config/commit/7becc832a6f0daf7ea4317fc4946580c0e18bead))

## [1.8.59] - 2026-07-24

### Changed

- Align pins to v1.8.59 (8b07b50) ([242d49c](https://github.com/y-miyazaki/config/commit/242d49c8dc0d965db1ba6826dc3a2c81a46ebde4))
- Finalize all pins v1.8.59 (183bc01) ([8b07b50](https://github.com/y-miyazaki/config/commit/8b07b501759bbe4716c759dfdbd914d4d5ebbdc3))
- Pin all to release v1.8.59 (7e4b1f1) ([183bc01](https://github.com/y-miyazaki/config/commit/183bc019f0bee2dfdcb6c808cd7330933ed4aff1))
- Pin all to v1.8.59 (8757cce) ([7e4b1f1](https://github.com/y-miyazaki/config/commit/7e4b1f1ea061d3b6a4c3bb5b11371afcd38f392f))
- Append run log [skip ci] (loop) ([7d2db27](https://github.com/y-miyazaki/config/commit/7d2db27d7e02db02cd518d0c88426249e95fc547))
- Update state [skip ci] (loop) ([a7b1f26](https://github.com/y-miyazaki/config/commit/a7b1f260b37ebf148815c179d754bd0064f79ce5))

## [1.8.58] - 2026-07-24

### Changed

- Align pins to v1.8.58 (00d6e7a) ([13b8716](https://github.com/y-miyazaki/config/commit/13b8716bc3eb1d11619c8022f80cba8f38c3bf75))
- Finalize all pins v1.8.58 (c818d6c) ([00d6e7a](https://github.com/y-miyazaki/config/commit/00d6e7a9346341b5fc6318893ff71b80b670fd62))
- Pin all to release v1.8.58 (b1c4110) ([c818d6c](https://github.com/y-miyazaki/config/commit/c818d6c404ca672512bd1d7231974dac1fe75454))
- Pin all to v1.8.58 (106926f) ([b1c4110](https://github.com/y-miyazaki/config/commit/b1c4110f992be284bb6a1e207e06f59f67cfe78b))
- Align pins to v1.8.58 (1886b9d) ([106926f](https://github.com/y-miyazaki/config/commit/106926ff4d4e84109c6dcdb16a61ecbd966ecd61))
- Finalize all pins v1.8.58 (64908f2) ([1886b9d](https://github.com/y-miyazaki/config/commit/1886b9d92c1a1d034504e603077fc297e339ef99))
- Pin all to release v1.8.58 (ec816cc) ([64908f2](https://github.com/y-miyazaki/config/commit/64908f2134838ff412f5802863a86f5f7aac7107))
- Pin all to v1.8.58 (77f2b97) ([ec816cc](https://github.com/y-miyazaki/config/commit/ec816cc734f6e25bfe7a1d3339a9b8d181448339))

#### Dependencies

- Update github/codeql-action action to v4.37.1 (#487) (github-actions) ([77f2b97](https://github.com/y-miyazaki/config/commit/77f2b9727e7593499da829e05512547f8966150a))
- Update dependency pipx:headroom-ai to v0.32.0 (#488) (mise) ([eb701c5](https://github.com/y-miyazaki/config/commit/eb701c55e79594321956572cea9fa80474f18520))
- Update dependency aqua:aws/aws-cli to v2.36.1 (#483) (mise) ([a18b614](https://github.com/y-miyazaki/config/commit/a18b614f4aed57d1201445a4c2444c731c54dfcb))

## [1.8.57] - 2026-07-24

### Changed

- Update workflow references to use pinned version v1.8.57 (71c3497) ([62b2021](https://github.com/y-miyazaki/config/commit/62b2021d83b24d5cbb8b241780a2a4a01d56b306))
- Align pins to v1.8.57 (71c3497) ([c690bc8](https://github.com/y-miyazaki/config/commit/c690bc874e1897d700f0d2ca238689c4d5a1bf56))
- Finalize all pins v1.8.57 (4c8d7b7) ([71c3497](https://github.com/y-miyazaki/config/commit/71c34979da6e9fc36c18431859f68c2680a5bb9f))
- Pin all to release v1.8.57 (ad2e210) ([4c8d7b7](https://github.com/y-miyazaki/config/commit/4c8d7b77ac04e78de8fac8e29e9015e65c2825a8))
- Pin all to v1.8.57 (472eb2f) ([ad2e210](https://github.com/y-miyazaki/config/commit/ad2e210367ae06aa3aac7cc3ef7d2642f89d38e6))
- Add dependency review detection to CI workflow (ci) ([472eb2f](https://github.com/y-miyazaki/config/commit/472eb2f050d25a4f2498ac83d8043fc58c073ab1))
- Enhance Semgrep integration and update configurations ([8722cd1](https://github.com/y-miyazaki/config/commit/8722cd11d5e9fae16608fcf37a2846e8ccd80868))
- Enhance Semgrep integration in CI workflow (ci) ([35ffa0d](https://github.com/y-miyazaki/config/commit/35ffa0da44bb3a206926a2664379cae859720c28))
- Update Semgrep version and add Python version input (ci) ([3fbe09b](https://github.com/y-miyazaki/config/commit/3fbe09ba7cdc3392026e5fdae336e3903205e863))
- Update Trivy version pinning in workflows ([5b108da](https://github.com/y-miyazaki/config/commit/5b108da8bb705932607af92ca1e4c6f26fbe7888))

## [1.8.56] - 2026-07-24

### Added

- Introduce reusable security workflows for SAST and repository security (ci) ([07adb7b](https://github.com/y-miyazaki/config/commit/07adb7ba6fa34179e5bff2e68a10d52185c5ca8a))
- Add reusable Node.js CI workflows (#484) (ci) ([a11b88c](https://github.com/y-miyazaki/config/commit/a11b88c4cbe2d9777af0ae16ecda35677f64bbcf))

### Changed

- Align pins to v1.8.56 (01a42fc) ([6b9399b](https://github.com/y-miyazaki/config/commit/6b9399b9760a9d503b53a425c2578325cf669bb7))
- Finalize all pins v1.8.56 (f14ec53) ([01a42fc](https://github.com/y-miyazaki/config/commit/01a42fc43c278cf8a38616de8de24fe7b6285f04))
- Pin all to release v1.8.56 (d762c84) ([f14ec53](https://github.com/y-miyazaki/config/commit/f14ec53d76fb53f7ab680efbb57f19a57984ec3d))
- Pin all to v1.8.56 (5878bad) ([d762c84](https://github.com/y-miyazaki/config/commit/d762c84d08efb85873bd4847a76f281b74225315))
- Update Python setup action to v6.3.0 in CI workflow (ci) ([5878bad](https://github.com/y-miyazaki/config/commit/5878bada52fcc598d0a5001753cee72294197c54))

#### Dependencies

- Update actions/setup-python digest to a309ff8 (#485) (github-actions) ([982066b](https://github.com/y-miyazaki/config/commit/982066b8edcdae7c0bcb891efd90c85c04e7636b))
- Update jdx/mise-action action to v4.2.1 (#479) (github-actions) ([fdb1b4a](https://github.com/y-miyazaki/config/commit/fdb1b4ada89dbee72b4732866183d96ad53753a0))
- Update dependency npm:markdownlint-cli2 to v0.23.1 (#482) (mise) ([58b87fc](https://github.com/y-miyazaki/config/commit/58b87fc932598f3d0c7ee6704abe436a3a6eaf91))
- Update dependency claude to v2.1.212 (#481) (mise) ([78a992e](https://github.com/y-miyazaki/config/commit/78a992e0a907db791fb34e2fc7863ae62059355b))
- Update dependency github:microsoft/waza to v0.38.2 (#480) (mise) ([070f5af](https://github.com/y-miyazaki/config/commit/070f5afd311568d453ea71229cbd005beaea1fe4))
- Update actions/setup-java action to v5.6.0 (#477) (github-actions) ([36b2101](https://github.com/y-miyazaki/config/commit/36b210107d3e03cf6a3bc3606636bb4c04796c82))
- Update dependency aqua to v2.62.0 (#478) (mise) ([88a3d03](https://github.com/y-miyazaki/config/commit/88a3d036251aeb36732213b9ce9b0245d07abe1d))

## [1.8.55] - 2026-07-23

### Changed

- Update workflow references to use pinned version v1.8.55 (5a725c4) ([88a0d96](https://github.com/y-miyazaki/config/commit/88a0d960953b8d496194cabb5f46ea0e0ce32aa1))
- Align pins to v1.8.55 (5a725c4) ([fb703bf](https://github.com/y-miyazaki/config/commit/fb703bfd2c4162503fd89ed500d98366a4374d55))
- Finalize all pins v1.8.55 (0b4f89e) ([5a725c4](https://github.com/y-miyazaki/config/commit/5a725c44406bb5a7d7e32cdc69ddf3fe20d4afd3))
- Pin all to release v1.8.55 (8591778) ([0b4f89e](https://github.com/y-miyazaki/config/commit/0b4f89e1f968713bca71b03d4b075a426bd0f326))
- Pin all to v1.8.55 (743dade) ([8591778](https://github.com/y-miyazaki/config/commit/85917784ada5a553053d0c51561705bc5d766a58))
- Add AWS service control validation action and supporting scripts ([743dade](https://github.com/y-miyazaki/config/commit/743dade98d4730c478f7a1e9711d77afd3dd185f))

## [1.8.54] - 2026-07-23

### Changed

- Align pins to v1.8.54 (59dd8fa) ([03b6b03](https://github.com/y-miyazaki/config/commit/03b6b039391eee6384df67c7b37ca5ac82dfefa6))
- Finalize all pins v1.8.54 (4329421) ([59dd8fa](https://github.com/y-miyazaki/config/commit/59dd8fabd9d9396711cb913ccc707da47634d164))
- Pin all to release v1.8.54 (cff949f) ([4329421](https://github.com/y-miyazaki/config/commit/43294212b7637ba43f3e950db9c76945e8421d0f))
- Pin all to v1.8.54 (632dbca) ([cff949f](https://github.com/y-miyazaki/config/commit/cff949f38d5776f64c289436e4daf9ec62205068))
- Sync loop skill consolidation docs (#476) (docs-triage) ([b6ae746](https://github.com/y-miyazaki/config/commit/b6ae7466e229e6f38eacffb5f1f36cba36be5a8e))
- Enhance agent report validation and synthesis (loop) ([ded9051](https://github.com/y-miyazaki/config/commit/ded9051cb49e11ffc661b10ef1e7d4fbd41c3d1b))
- Append run log [skip ci] (loop) ([969be1b](https://github.com/y-miyazaki/config/commit/969be1b04499e31df22bc4a927ee3cab3f3762d7))
- Update state [skip ci] (loop) ([7dda864](https://github.com/y-miyazaki/config/commit/7dda864426ca6a3b3279c19252bfc6aea62fb38b))
- Clear_pending state for PR #475 [skip ci] (loop) ([f3b5e84](https://github.com/y-miyazaki/config/commit/f3b5e84920c5bab2d64376d4e67af67d7c94abc4))
- Update docs-updater rename detection for improved triage reporting ([6c64b91](https://github.com/y-miyazaki/config/commit/6c64b91ec39eab6b05f63e8cc75e27f87f03b0de))

#### Dependencies

- Update dependency pnpm to v11.13.1 (#473) (mise) ([632dbca](https://github.com/y-miyazaki/config/commit/632dbca9f83fab9ab543f68f0fd0fe372a2a526a))
- Update actions/setup-go action to v7 (#474) (github-actions) ([cd0c4bf](https://github.com/y-miyazaki/config/commit/cd0c4bf6a2c3bdcb0565efab536f6815b2639f3b))

## [1.8.53] - 2026-07-23

### Added

- Add script to pin y-miyazaki/config actions workflows to specific SHAs ([c7e8c73](https://github.com/y-miyazaki/config/commit/c7e8c738ea3c50644c10ce085e31d0e313ce961d))

### Changed

- Align pins to v1.8.53 (a593e0f) ([acdf10f](https://github.com/y-miyazaki/config/commit/acdf10f11113f66f719945c2cd69c6664a0f89a6))
- Finalize all pins v1.8.53 (466ca5d) ([a593e0f](https://github.com/y-miyazaki/config/commit/a593e0f8e283e5595f1d31675a3a117bca713706))
- Pin all to release v1.8.53 (2bfcc63) ([466ca5d](https://github.com/y-miyazaki/config/commit/466ca5d7f913c7f1f69646b1645ef02ed367369c))
- Pin all to v1.8.53 (f2981bb) ([2bfcc63](https://github.com/y-miyazaki/config/commit/2bfcc63075ce3359b848a64a2c7bd5c197d4b86a))
- Enhance automation constraints and output specifications across skills ([f2981bb](https://github.com/y-miyazaki/config/commit/f2981bb87562e87ec86dd35c73c52715c67f79ec))
- Append run log [skip ci] (loop) ([d74c745](https://github.com/y-miyazaki/config/commit/d74c745a1ce02c4efe9443a398ccfe054c01367c))
- Update state [skip ci] (loop) ([fad327c](https://github.com/y-miyazaki/config/commit/fad327c43e6778fef905c100c38b3a5e582dc88a))
- Update changelog evaluation tasks and templates for improved automation and interactivity ([36472c1](https://github.com/y-miyazaki/config/commit/36472c159485f396ebbb9205e5eb35de1c5edb3a))

## [1.8.52] - 2026-07-23

### Fixed

- Update file permissions for multiple scripts to enhance security ([3fa4630](https://github.com/y-miyazaki/config/commit/3fa463043f57aebf88f82455b8b7a5bbbcbf84d7))
- Update file permissions for various scripts and adjust file mappings in install scripts ([0f13723](https://github.com/y-miyazaki/config/commit/0f13723fced57e708f54d0198bc841bfbddf5d5c))
- Update file permissions for various scripts to ensure proper execution ([b707e1f](https://github.com/y-miyazaki/config/commit/b707e1fc6c1bba7cb8585e6241c42b598bcec554))

### Changed

- Align pins to v1.8.52 (1d689aa) ([6dbc8d2](https://github.com/y-miyazaki/config/commit/6dbc8d2b70137ea2f89f2c569c54524bdc7cba59))
- Finalize all pins v1.8.52 (ff0ef35) ([1d689aa](https://github.com/y-miyazaki/config/commit/1d689aa8bf3617c8927c76db3f2ec79f874d7986))
- Pin all to release v1.8.52 (4454282) ([ff0ef35](https://github.com/y-miyazaki/config/commit/ff0ef354f01b9108273706cae86c4343ded2fdd0))
- Pin all to v1.8.52 (8ae84dd) ([4454282](https://github.com/y-miyazaki/config/commit/445428208e6aa11e9a674bca0b6627ddfc4ff135))
- Promote state for PR #472 [skip ci] (loop) ([e7061cc](https://github.com/y-miyazaki/config/commit/e7061ccd8aaaa9c9be44cc414b5924096b530e20))
- Loop-automated update (attempt 1) (#472) ([3d35056](https://github.com/y-miyazaki/config/commit/3d350567184d89c43684044c28d6966e3ab7de71))
- Append run log [skip ci] (loop) ([23ce47d](https://github.com/y-miyazaki/config/commit/23ce47d25cfa2be55a357d2d4b06ed5c470ccdfd))
- Update state [skip ci] (loop) ([9ea2c3f](https://github.com/y-miyazaki/config/commit/9ea2c3f2393c859e2c7d31fda4d469546308374a))
- Streamline JSON configuration and update changelog references ([8f456d9](https://github.com/y-miyazaki/config/commit/8f456d92b31f5b55900355a2c26fee33adac3ec2))
- Append run log [skip ci] (loop) ([531f216](https://github.com/y-miyazaki/config/commit/531f2160d26cb08b2eeb0d9a9cbd965bd7129831))
- Append run log [skip ci] (loop) ([d9144fa](https://github.com/y-miyazaki/config/commit/d9144fa8ac54e56c794343b4f933000f6ba28c82))
- Append run log [skip ci] (loop) ([e1b623c](https://github.com/y-miyazaki/config/commit/e1b623caac58dc93857b47e35e55cf4e08966114))
- Append run log [skip ci] (loop) ([1668535](https://github.com/y-miyazaki/config/commit/1668535873cee9ac7ce01d1e8ff149ea22ea3022))
- Append run log [skip ci] (loop) ([d6f3334](https://github.com/y-miyazaki/config/commit/d6f3334daae553c8748a9cb18f5a0c78236d6671))
- Update state [skip ci] (loop) ([49f377f](https://github.com/y-miyazaki/config/commit/49f377fcafb1865861f6ce7d5bf3ddfe0ce5d22a))
- Update APM configuration and enhance hook definitions ([0a7a344](https://github.com/y-miyazaki/config/commit/0a7a344ca4e99a83a04b9f82ed12d709009b8751))
- Refactor script paths and enhance sync functionality ([3462a84](https://github.com/y-miyazaki/config/commit/3462a8400b06961a37dd319e7e5c5b79a38fa3bf))
- Append run log [skip ci] (loop) ([cbbf08f](https://github.com/y-miyazaki/config/commit/cbbf08ff736e3e486019a08e35ceefe7c9b02593))
- Update state [skip ci] (loop) ([af4b4dd](https://github.com/y-miyazaki/config/commit/af4b4dd0b3d7c833aa2fe0bf7492726a8cb24d42))
- Append run log [skip ci] (loop) ([302a674](https://github.com/y-miyazaki/config/commit/302a674479064271fe26cfab0900049f8fe79d82))
- Update state [skip ci] (loop) ([2737cb4](https://github.com/y-miyazaki/config/commit/2737cb4cbd1fa829b3c07745bb8231d989fa9cdf))

#### Dependencies

- Update dependency aqua:BurntSushi/ripgrep to v15.2.0 (#470) (mise) ([93c851c](https://github.com/y-miyazaki/config/commit/93c851c3361ea752d535499587479d4525f01fee))
- Update zizmor to v1.27.0 (#452) (zizmor) ([62ceacb](https://github.com/y-miyazaki/config/commit/62ceacb75c82e7af845563232815fc884f7dbfe6))
- Update dependency claude to v2.1.211 (#469) (mise) ([50ccd0b](https://github.com/y-miyazaki/config/commit/50ccd0be12ebf8c5994d3188ff0e12d1bc4281f2))
- Update dependency aqua:github/copilot-cli to v1.0.71 (#468) (mise) ([277351c](https://github.com/y-miyazaki/config/commit/277351c5bfff6e952472a22bc0cf2f66bf39f69f))
- Update zizmorcore/zizmor-action action to v0.6.0 (#463) (github-actions) ([ba5d045](https://github.com/y-miyazaki/config/commit/ba5d045c15d4b9991c7ede6cd050e0732af272b0))
- Update dependency aqua:aws/aws-cli to v2.35.24 (#467) (mise) ([bd1bf21](https://github.com/y-miyazaki/config/commit/bd1bf21922ee4ea53defa5ba3c81c30db2bb1346))
- Update dependency aqua:astral-sh/uv to v0.11.29 (#466) (mise) ([f33e3ca](https://github.com/y-miyazaki/config/commit/f33e3ca1826fa4d664abc3c823fbcea2f145ec0e))
- Update mise to v2026.7.7 (#465) (github-actions-tool-version) ([f1b8542](https://github.com/y-miyazaki/config/commit/f1b8542c9746221e12e90a5725a62e407c658991))
- Update dependency astral-sh/uv to v0.11.29 (#464) (github-actions-tool-version) ([fc55058](https://github.com/y-miyazaki/config/commit/fc550586f154a596290ee8ab525962abff066abb))

## [1.8.51] - 2026-07-22

### Changed

- Align pins to v1.8.51 (e6c9d54) ([eb1edc2](https://github.com/y-miyazaki/config/commit/eb1edc2b99fc4c9557ed103d68f680c270d5f4b7))
- Finalize all pins v1.8.51 (e8cd1d1) ([e6c9d54](https://github.com/y-miyazaki/config/commit/e6c9d54dd8acbc9f72e2ae78c735414e420aee50))
- Pin all to release v1.8.51 (2cee14b) ([e8cd1d1](https://github.com/y-miyazaki/config/commit/e8cd1d13621f2a5159e479f7b874c0d825479329))
- Pin all to v1.8.51 (39a1b1a) ([2cee14b](https://github.com/y-miyazaki/config/commit/2cee14b0251c1758bd1da6ae3e5cd08b687e3933))
- Update APM packages and improve script documentation (config) ([39a1b1a](https://github.com/y-miyazaki/config/commit/39a1b1af7ad269a4b0d3a72ebc1fb1d892a86d69))
- Append run log [skip ci] (loop) ([060a2f2](https://github.com/y-miyazaki/config/commit/060a2f25dd3da6dc96b8a46f541f22f163d964b3))
- Update state [skip ci] (loop) ([990cf72](https://github.com/y-miyazaki/config/commit/990cf723def6891a1ffc759365b4833d4e74a11a))
- Append run log [skip ci] (loop) ([d96d066](https://github.com/y-miyazaki/config/commit/d96d0668e329d0131d1dd26c9c6a3f88a86e7f39))
- Update state [skip ci] (loop) ([8d60b53](https://github.com/y-miyazaki/config/commit/8d60b538da1473b9f06e2767a3016ce42b0e8fe4))
- Append run log [skip ci] (#460) (loop) ([3c67296](https://github.com/y-miyazaki/config/commit/3c67296e95fbe1e4fa589d7b4c296cd15cb7d7a7))
- Append run log [skip ci] (loop) ([f25fce8](https://github.com/y-miyazaki/config/commit/f25fce8e347b1138dc97f419a4b0c9754e3f1787))
- Append run log [skip ci] (loop) ([53c8a9e](https://github.com/y-miyazaki/config/commit/53c8a9e517e54af672cbfbe2df1d45643e996767))
- Append run log [skip ci] (loop) ([32d831c](https://github.com/y-miyazaki/config/commit/32d831c0589ee5d9a1398b7858397094579ddf3c))

#### Dependencies

- Update dependency claude to v2.1.210 (#462) (mise) ([24be01d](https://github.com/y-miyazaki/config/commit/24be01d21d98e1b35d3b2075ec6906ddf7ab4a19))
- Update ecschedule to v0.20.0 (#459) (github-actions-tool-version) ([34875a4](https://github.com/y-miyazaki/config/commit/34875a4fa149cd39be16ffa0ae440b144331ca1e))
- Update dependency mcp-compressor to v0.31.6 (#461) (apm-mcp) ([b27c249](https://github.com/y-miyazaki/config/commit/b27c249a87946bd550217d8d4c50182a14551e47))
- Update dependency aqua:aws/aws-cli to v2.35.23 (#458) (mise) ([fef842f](https://github.com/y-miyazaki/config/commit/fef842f7209f9a2154a716a7c5d23a977138a837))

## [1.8.50] - 2026-07-21

### Changed

- Align pins to v1.8.50 (1bdad6b) ([bfd190c](https://github.com/y-miyazaki/config/commit/bfd190c986327be5ea82e728a0e3a28d5cd4e76c))
- Finalize all pins v1.8.50 (1fc140a) ([1bdad6b](https://github.com/y-miyazaki/config/commit/1bdad6bbbe6c0acd740551a08a05e7eb3231a9a8))
- Pin all to release v1.8.50 (9127118) ([1fc140a](https://github.com/y-miyazaki/config/commit/1fc140ad9623cdd9cd9f3f25e2bd2b47cb74d541))
- Pin all to v1.8.50 (52673a7) ([9127118](https://github.com/y-miyazaki/config/commit/912711873bb40763d617b8be25b2456b5355b32f))
- Append run log [skip ci] (loop) ([5c9def0](https://github.com/y-miyazaki/config/commit/5c9def0b2780408ea598e3beb61ff31715f8553c))
- Update state [skip ci] (loop) ([225c942](https://github.com/y-miyazaki/config/commit/225c942f44ac868628525513fe5c6c00351496f7))
- Append run log [skip ci] (loop) ([e39473f](https://github.com/y-miyazaki/config/commit/e39473f7b7261543c13ccf333e252f895c145aaf))
- Update state [skip ci] (loop) ([101bdff](https://github.com/y-miyazaki/config/commit/101bdff50605d35ee9806fd7b7ed684daa722aba))
- Append run log [skip ci] (loop) ([0faacc3](https://github.com/y-miyazaki/config/commit/0faacc328b3ada5af64493d211c104dc7c0a848d))
- Update state [skip ci] (loop) ([e7856c1](https://github.com/y-miyazaki/config/commit/e7856c127f9a7fb5b8b877545c9aa8f3ac790e6a))
- Append run log [skip ci] (loop) ([fafae94](https://github.com/y-miyazaki/config/commit/fafae94ef030690df1b4c68c3a554db0293bb2ab))
- Update state [skip ci] (loop) ([2dacfd2](https://github.com/y-miyazaki/config/commit/2dacfd22776cc062875c3b3105fd2132902c2a9a))

#### Dependencies

- Update mise to v2026.7.6 (#457) (github-actions-tool-version) ([dceda0c](https://github.com/y-miyazaki/config/commit/dceda0ca834292df7fbebe630c8d3860a24315a1))

## [1.8.49] - 2026-07-21

### Fixed

- Automated documentation update (loop-docs-triage) (#454) (docs) ([b558690](https://github.com/y-miyazaki/config/commit/b558690cd02ede418bb986a1f95c634004c31c24))

### Changed

- Align pins to v1.8.49 (b7dbe0b) ([4fc34e8](https://github.com/y-miyazaki/config/commit/4fc34e869ac8529d0413afdcad036b8236f91ea5))
- Finalize all pins v1.8.49 (0575b2a) ([b7dbe0b](https://github.com/y-miyazaki/config/commit/b7dbe0b8b43ebe4e476c2466c858fefd9b7728d9))
- Pin all to release v1.8.49 (a2326ee) ([0575b2a](https://github.com/y-miyazaki/config/commit/0575b2ab2981ecfab8ac1a60a19eefc602af6fc3))
- Pin all to v1.8.49 (d7b7565) ([a2326ee](https://github.com/y-miyazaki/config/commit/a2326ee2152e85a0dff0ec92470ebb096b6d6643))
- Update lockfile and script permissions (apm) ([d7b7565](https://github.com/y-miyazaki/config/commit/d7b756574c37ff64cce11bfac3c4b371946b2cbb))
- Append run log [skip ci] (loop) ([f8ce33b](https://github.com/y-miyazaki/config/commit/f8ce33b1de6e1389efdda3b18053f139f6e4199a))
- Update state [skip ci] (loop) ([a149643](https://github.com/y-miyazaki/config/commit/a1496431cbd69c4c674ea00a45f3fa933b714593))
- Append run log [skip ci] (loop) ([525ab27](https://github.com/y-miyazaki/config/commit/525ab2764e047ec08102c6ec11a335d3f69fc180))
- Update zizmor grouping rules and documentation (renovate) ([8f75ab0](https://github.com/y-miyazaki/config/commit/8f75ab05d70c43467a0a09d89f2b2693bc2786c1))
- Append run log [skip ci] (loop) ([e532bdb](https://github.com/y-miyazaki/config/commit/e532bdb2f7538a0e450756bb569e481db927e9ab))
- Update state [skip ci] (loop) ([aa798e1](https://github.com/y-miyazaki/config/commit/aa798e11d1087b5b0c9c88c5883eb58ba948e574))
- Append run log [skip ci] (loop) ([df8bdc9](https://github.com/y-miyazaki/config/commit/df8bdc9aa81671e866ff11d37cf2c562b44e9269))
- Update state [skip ci] (loop) ([f9ea5fe](https://github.com/y-miyazaki/config/commit/f9ea5fedcb297a7e87e1ad6455a735bfd6071524))
- Promote state for PR #454 [skip ci] (loop) ([dc22d59](https://github.com/y-miyazaki/config/commit/dc22d59eabdad1c7731e7b0986ccb7176dd938fe))
- Append run log [skip ci] (loop) ([30b9843](https://github.com/y-miyazaki/config/commit/30b984318e3e2d6cbd1481901db82acdf4a068b6))
- Update state [skip ci] (loop) ([d089e6d](https://github.com/y-miyazaki/config/commit/d089e6df82f07e4144285ca461699196dbef9e77))
- Append run log [skip ci] (loop) ([f899b72](https://github.com/y-miyazaki/config/commit/f899b729c39776d99ad27f9fed7851e6629a6f24))
- Update state [skip ci] (loop) ([6dca48d](https://github.com/y-miyazaki/config/commit/6dca48d255c77109b2d02f3fe1a38f1fffbca6fe))
- Append run log [skip ci] (loop) ([2aa5d17](https://github.com/y-miyazaki/config/commit/2aa5d177def42bed9cf1d64bb92563092310aff8))
- Update state [skip ci] (loop) ([2931fe4](https://github.com/y-miyazaki/config/commit/2931fe421ecfd40a14cbb8fc0c89e73dacc06afa))
- Clear_pending state for PR #450 [skip ci] (loop) ([e041de4](https://github.com/y-miyazaki/config/commit/e041de4dcbaa40415a4c5f1b3b3c842dc0c1c696))
- Append run log [skip ci] (loop) ([0f01f16](https://github.com/y-miyazaki/config/commit/0f01f16d68d8d67d1d0bffffa72a9fc1255f8a89))
- Update state [skip ci] (loop) ([14f40bd](https://github.com/y-miyazaki/config/commit/14f40bd3fc3cd0a4350771766c64fa51ba26db73))
- Update action references to v1.8.48 (af5d284) ([ca0af62](https://github.com/y-miyazaki/config/commit/ca0af6234d0d8aeaf5d2fb2c6504aef8081aa015))

#### Dependencies

- Update dependency aqua:jdx/usage to v3.5.5 (#456) (mise) ([cdd7507](https://github.com/y-miyazaki/config/commit/cdd75072a247a435c0e0fd4f6e6c5c458443dd9a))
- Update dependency claude to v2.1.209 (#451) (mise) ([b737fa5](https://github.com/y-miyazaki/config/commit/b737fa59fd337ebe3d7c91cf8a40a438e2cc0477))
- Update actions/setup-node action to v7 (#448) (github-actions) ([c9eb9a4](https://github.com/y-miyazaki/config/commit/c9eb9a4b03b7d5c1e5f0bdd457a01ffc5c7308d5))
- Update y-miyazaki/config digest to af5d284 (#449) (github-actions) ([b884389](https://github.com/y-miyazaki/config/commit/b884389531d8968726dcbd277d307de69f214d29))
- Update actions/setup-node action to v6.5.0 (#447) (github-actions) ([77547a4](https://github.com/y-miyazaki/config/commit/77547a4e93946b7fbf93a33a1a26a23a1e9b1c05))

## [1.8.48] - 2026-07-21

### Added

- Add loop-refactor skill and related assets (refactor) ([8b8ba4c](https://github.com/y-miyazaki/config/commit/8b8ba4c560e95fd8246d03108b4ed46257f298e9))
- Introduce new refactor skill and evaluation framework (refactor) ([8f48a8e](https://github.com/y-miyazaki/config/commit/8f48a8e5698d63c9239464881181afea357ce0ec))

### Changed

- Finalize all pins v1.8.48 (346d93b) ([af5d284](https://github.com/y-miyazaki/config/commit/af5d2849a2897c2bbfd13e54afb010a865c95b39))
- Pin all to release v1.8.48 (9c95ed1) ([346d93b](https://github.com/y-miyazaki/config/commit/346d93b0dd99c6a278e333b44e368cd73af1bbde))
- Pin all to v1.8.48 (265ae2d) ([9c95ed1](https://github.com/y-miyazaki/config/commit/9c95ed14ad9e0a739516e3f08524fa36cd68a7bb))
- Update apm.lock.yaml with new generated_at timestamp and updated file hashes ([265ae2d](https://github.com/y-miyazaki/config/commit/265ae2d318a819713d8e56d99e1d76ac5adab977))

#### Dependencies

- Update dependency claude to v2.1.208 (#446) (mise) ([2ca47f2](https://github.com/y-miyazaki/config/commit/2ca47f2fbbe95dbe1dd75f97ee9a192b77ef608d))
- Update dependency aqua:aws/aws-cli to v2.35.22 (#445) (mise) ([7de6741](https://github.com/y-miyazaki/config/commit/7de6741e30df21372cda7eb47b2262e0f8404477))

## [1.8.47] - 2026-07-20

### Changed

- Align pins to v1.8.47 (0563091) ([ee597b2](https://github.com/y-miyazaki/config/commit/ee597b2d62c99efb97239c27b385216c101632ea))
- Finalize all pins v1.8.47 (9a66be4) ([0563091](https://github.com/y-miyazaki/config/commit/0563091c60057dabde8167fbb6e00bf3453639fc))
- Pin all to release v1.8.47 (a70151a) ([9a66be4](https://github.com/y-miyazaki/config/commit/9a66be48d73f617e756dafdcfa105c1fc25fa167))
- Pin all to v1.8.47 (c45fee3) ([a70151a](https://github.com/y-miyazaki/config/commit/a70151a9a3ce078c8f8b1f2db6bb96c9313dd222))
- Update loop-changelog and loop-docs-triage evaluations ([c45fee3](https://github.com/y-miyazaki/config/commit/c45fee35a1345e33d430261aecce14c71c1d296f))
- Update apm.lock.yaml and remove deprecated code-review.md files ([3e50c7b](https://github.com/y-miyazaki/config/commit/3e50c7b4956be1e191cfc3080aa5ea5c55da2dfe))
- Promote state for PR #444 [skip ci] (loop) ([f3c22eb](https://github.com/y-miyazaki/config/commit/f3c22eb388822a7a82df0fd6ee9c3a2a45d75234))
- Loop-automated update (attempt 1) (#444) ([bb5a498](https://github.com/y-miyazaki/config/commit/bb5a498b49f8f434bf5a62985698a0bad32ee951))
- Append run log [skip ci] (loop) ([baa148f](https://github.com/y-miyazaki/config/commit/baa148fa70164476e4a2732d3c8f283130818df4))
- Update state [skip ci] (loop) ([5654baf](https://github.com/y-miyazaki/config/commit/5654bafa84caa03a035348e61330057038176160))
- Append run log [skip ci] (loop) ([23ae252](https://github.com/y-miyazaki/config/commit/23ae2529938a08c4a700b8c4d0c9990fe606a94c))
- Update state [skip ci] (loop) ([ed7332b](https://github.com/y-miyazaki/config/commit/ed7332be4724ddb3ffc84f2e5f25770c2d7ae923))
- Promote state for PR #443 [skip ci] (loop) ([abbecda](https://github.com/y-miyazaki/config/commit/abbecda5732f0e28e67749e60674fc200649b639))
- Loop-automated update (attempt 1) (#443) ([21e0e4b](https://github.com/y-miyazaki/config/commit/21e0e4b8770f2f7303ef251fb64ce710ebf0ef7f))
- Update gitleaks and golangci-lint configurations for clarity ([3c1b9f5](https://github.com/y-miyazaki/config/commit/3c1b9f5a0098fe77958f742b7c0ae620b6b615a1))
- Append run log [skip ci] (loop) ([bb0e13f](https://github.com/y-miyazaki/config/commit/bb0e13f826492a8cd89b0a62cfd2097177e266d6))
- Update state [skip ci] (loop) ([6b7731b](https://github.com/y-miyazaki/config/commit/6b7731bf836a9733148f420697e80c6bcf3aace0))

## [1.8.46] - 2026-07-20

### Added

- Introduce repository path filtering library (repo-paths) ([edf6ad8](https://github.com/y-miyazaki/config/commit/edf6ad8be692df5f940dbc0b68f79a381b9e215e))
- Enhance evaluation suite and update skill version (loop-tech-debt) ([1454ee0](https://github.com/y-miyazaki/config/commit/1454ee037f3810e62b46d7d700f0f5b4c74d86a9))
- Introduce loop-tech-debt skill and evaluation suite (loop-tech-debt) ([52f40b0](https://github.com/y-miyazaki/config/commit/52f40b01ae0f4cccb333b9608627c7a4da73ebb0))
- Detect git churn hotspots (loop-tech-debt) ([a1ccd14](https://github.com/y-miyazaki/config/commit/a1ccd1450b9c17922cefcecc4735a526604e1139))
- Detect broken links and stale docs (loop-tech-debt) ([5f87436](https://github.com/y-miyazaki/config/commit/5f87436d1c4fa40d8a691d895de42364c0f8f1be))
- Detect dependency version signals (loop-tech-debt) ([f757176](https://github.com/y-miyazaki/config/commit/f757176d26d1e4b462fa04ef567212009ebd6035))
- Detect TODO/FIXME/HACK/XXX marker signals (loop-tech-debt) ([980c5cf](https://github.com/y-miyazaki/config/commit/980c5cf68629c198e933b58168bc05b1c91dae23))
- Scaffold detect_tech_debt CLI and JSON contract (loop-tech-debt) ([a9905a5](https://github.com/y-miyazaki/config/commit/a9905a5cc3e86eaee4f5496e869a05da17c0c46c))

### Fixed

- Update references and improve clarity in workflow documentation (docs) ([a8a3420](https://github.com/y-miyazaki/config/commit/a8a3420551681aa56a9bb36653e68245a130f0ac))
- Require git repo and align classification eval (loop-tech-debt) ([822974d](https://github.com/y-miyazaki/config/commit/822974d9cf4a54df229e1ee9a5320055b9e7843a))
- Preserve mlc skip warnings outside subshell (loop-tech-debt) ([112cfc2](https://github.com/y-miyazaki/config/commit/112cfc20e58f634146369e6a52f17644eda1bbd7))
- Warn on mlc/jq failures and accurate stale_doc source (loop-tech-debt) ([6e3acaf](https://github.com/y-miyazaki/config/commit/6e3acaf027c84d7ef607a378704e23aae4e2da6e))
- Separate dependency signal caps from markers (loop-tech-debt) ([c5e233b](https://github.com/y-miyazaki/config/commit/c5e233b7339685421894393a30c9bcffcb9b1381))

### Changed

- Align pins to v1.8.46 (7466dbe) ([f62642e](https://github.com/y-miyazaki/config/commit/f62642e2ae2becc53dd10e1d5f4b54d7b278e653))
- Finalize all pins v1.8.46 (f239745) ([7466dbe](https://github.com/y-miyazaki/config/commit/7466dbe9ec68181e11c785572180b940b1e56b3c))
- Pin all to release v1.8.46 (231a3d8) ([f239745](https://github.com/y-miyazaki/config/commit/f23974535bc3a1916323e20082d289f1c582886e))
- Pin all to v1.8.46 (a8a3420) ([231a3d8](https://github.com/y-miyazaki/config/commit/231a3d8bde740d533d16f724ae18c5b5030e9074))
- Clear_pending state for PR #442 [skip ci] (loop) ([94f4b2e](https://github.com/y-miyazaki/config/commit/94f4b2e97f1358cd5b4d168b7641fa5f47bcd332))
- Append run log [skip ci] (loop) ([a704cf9](https://github.com/y-miyazaki/config/commit/a704cf9b3c173679c8454a2731a2bdef630ad478))
- Update state [skip ci] (loop) ([9da3405](https://github.com/y-miyazaki/config/commit/9da34057f4f01017f68c846938316f218e89dedf))
- Update APM version to 0.26.0 and enhance hook configurations (apm) ([93c5ba6](https://github.com/y-miyazaki/config/commit/93c5ba61340bf676673b257d5d6cb9c35c557791))
- Complete package manifest, evals, and design docs (loop-tech-debt) ([b196db6](https://github.com/y-miyazaki/config/commit/b196db643a01a801bb3bf48fe269e97d993052e4))
- Update schema, taxonomy, and checklist for detect (loop-tech-debt) ([de22088](https://github.com/y-miyazaki/config/commit/de22088904812e088370382b20a9381ad42663f9))

## [1.8.45] - 2026-07-19

### Changed

- Align pins to v1.8.45 (580c092) ([907ca7e](https://github.com/y-miyazaki/config/commit/907ca7ec4605a86db7e9a80c3a045879702dbdc4))
- Finalize all pins v1.8.45 (e4ec1d7) ([580c092](https://github.com/y-miyazaki/config/commit/580c092e719ab1d45b9fa7f19fda2ea6bef69d8f))
- Pin all to release v1.8.45 (cc094c7) ([e4ec1d7](https://github.com/y-miyazaki/config/commit/e4ec1d796ac406d26940329d1d99f16b8ec10c0a))
- Pin all to v1.8.45 (01d6d68) ([cc094c7](https://github.com/y-miyazaki/config/commit/cc094c789980dae42e8c7f5a89b0fd05bd1c4526))
- Update lean-ctx and related dependencies ([01d6d68](https://github.com/y-miyazaki/config/commit/01d6d683ccf6b0853c6d84b8f73b00f27b8754f9))

## [1.8.44] - 2026-07-19

### Changed

- Align pins to v1.8.44 (c1fa673) ([4531522](https://github.com/y-miyazaki/config/commit/45315228b203ce6709e476dc8c5cc8b6da42aceb))
- Finalize all pins v1.8.44 (e41943f) ([c1fa673](https://github.com/y-miyazaki/config/commit/c1fa67315e4c3b77c23526d019c5375ee151aeda))
- Pin all to release v1.8.44 (06cef2b) ([e41943f](https://github.com/y-miyazaki/config/commit/e41943f0781da872580069b6ef7463d617246e20))
- Pin all to v1.8.44 (8eee13d) ([06cef2b](https://github.com/y-miyazaki/config/commit/06cef2b8c5297dd3853f8fa050abb0b16dea3a13))
- Enhance loop actions with MCP support ([8eee13d](https://github.com/y-miyazaki/config/commit/8eee13dc89bf0edbe4c6317b01cfb1511956db46))

#### Dependencies

- Update dependency @upstash/context7-mcp to v3 (#439) (apm-mcp) ([09d7f81](https://github.com/y-miyazaki/config/commit/09d7f8105d5455217de2d5e83164524afcfa23e2))
- Update dependency mcp-server-fetch to v2026 (#440) (apm-mcp) ([af4ba84](https://github.com/y-miyazaki/config/commit/af4ba849ea0be6497fcb5251e6d37a92745fbd01))

## [1.8.43] - 2026-07-19

### Changed

- Align pins to v1.8.43 (803cb18) ([1d6c877](https://github.com/y-miyazaki/config/commit/1d6c877d83a263774185aeb66a281ac5ef20564a))
- Finalize all pins v1.8.43 (a65e52c) ([803cb18](https://github.com/y-miyazaki/config/commit/803cb1805788ec38018a16c44c26e2b01f6b95ef))
- Pin all to release v1.8.43 (6bd3eeb) ([a65e52c](https://github.com/y-miyazaki/config/commit/a65e52cdc0a5b24a0531a4fec98cb6ea91d30305))
- Pin all to v1.8.43 (a6980b2) ([6bd3eeb](https://github.com/y-miyazaki/config/commit/6bd3eebe01b551760c55a742c40dca315b84ec89))
- Enhance shell-script validation with Bats test integration (apm) ([185c642](https://github.com/y-miyazaki/config/commit/185c6429f4140cd89094de0bea250b87fab18666))
- Update lean-ctx and context7 dependencies in configuration files (apm) ([5bdeb27](https://github.com/y-miyazaki/config/commit/5bdeb27b0239ff0669796c41dc0cbbf399dffeb1))
- Update lockfile version and dependencies (apm) ([9710865](https://github.com/y-miyazaki/config/commit/97108653bae869e0b4ce269f5b41d0963daed3bb))
- Promote state for PR #433 [skip ci] (loop) ([8425ecf](https://github.com/y-miyazaki/config/commit/8425ecfd311ab628e551a4d92cb80327125eb267))
- Append run log [skip ci] (loop) ([8e9fe72](https://github.com/y-miyazaki/config/commit/8e9fe7297a5dd53bb289f881e33fdf2bdde4f891))
- Update state [skip ci] (loop) ([f0f527f](https://github.com/y-miyazaki/config/commit/f0f527f589771c3b84b76baac8025020451ac578))

#### Dependencies

- Update dependency aqua to v2.61.0 (#438) (mise) ([a6980b2](https://github.com/y-miyazaki/config/commit/a6980b2404c79ac86684d385db0ff11c9a81dc9b))
- Update dependency @upstash/context7-mcp to v2.3.0 (#437) (apm-mcp) ([8b7f093](https://github.com/y-miyazaki/config/commit/8b7f093d25acaf6fa2ffd7a988f270a36f194e9e))
- Update dependency awslabs.aws-pricing-mcp-server to v1.0.31 (#436) (apm-mcp) ([55f37f3](https://github.com/y-miyazaki/config/commit/55f37f30e1de0b1f38f85b7e762b2df67f75beeb))
- Update dependency awslabs.aws-documentation-mcp-server to v1.1.26 (#435) (apm-mcp) ([722822e](https://github.com/y-miyazaki/config/commit/722822e01a3d595ba0cd58df367b48423263c335))
- Update dependency github:yvgude/lean-ctx to v3.9.7 (#434) (mise) ([2f98286](https://github.com/y-miyazaki/config/commit/2f98286810a7b4ec4b59c6cc853baf793d10548d))

## [1.8.42] - 2026-07-18

### Changed

- Align pins to v1.8.42 (4a0df8b) ([a8506d6](https://github.com/y-miyazaki/config/commit/a8506d6d80b7a549a0e3c275448a33c7523cf343))
- Finalize all pins v1.8.42 (d03b884) ([4a0df8b](https://github.com/y-miyazaki/config/commit/4a0df8bd929df6eeddc8f1286bdda0ad129d11d7))
- Pin all to release v1.8.42 (429abd3) ([d03b884](https://github.com/y-miyazaki/config/commit/d03b884b2ba00d8e91a84aef0200ac00496ed381))
- Pin all to v1.8.42 (b3c5b32) ([429abd3](https://github.com/y-miyazaki/config/commit/429abd350af721a28749aebbaa398df126804734))
- Refine loop state management and update concurrency settings (loop) ([b3c5b32](https://github.com/y-miyazaki/config/commit/b3c5b322661ff3a9bab566925174cf9f67aa6319))
- Update state [skip ci] (loop) ([d840a1c](https://github.com/y-miyazaki/config/commit/d840a1c3ac0a803e45ecd91a1ec4935723a90c73))
- Remove unnecessary acting_on section from state-changelog.json ([d110ad3](https://github.com/y-miyazaki/config/commit/d110ad3c8dfcdf89235c6381f424b84af0bb7b07))

## [1.8.41] - 2026-07-18

### Changed

- Align pins to v1.8.41 (14ad6ed) ([fc3d096](https://github.com/y-miyazaki/config/commit/fc3d0965e4baba252989f166dc227190134e1f1f))
- Finalize all pins v1.8.41 (0bc0175) ([14ad6ed](https://github.com/y-miyazaki/config/commit/14ad6edf009a0a68817066c32fd7f95e79616ccf))
- Pin all to release v1.8.41 (9aef81c) ([0bc0175](https://github.com/y-miyazaki/config/commit/0bc01759c30fbf8087d4f38bcbb16133cf862371))
- Pin all to v1.8.41 (86ab318) ([9aef81c](https://github.com/y-miyazaki/config/commit/9aef81c9782dd70ef4d1942b1173cc9c747502bc))
- Enhance loop-finalize and loop-execute workflows for improved JSON handling and clarity ([86ab318](https://github.com/y-miyazaki/config/commit/86ab318be57040e8ef1cb94fa251eca5f28b9858))
- Update state [skip ci] (loop) ([28f2ae8](https://github.com/y-miyazaki/config/commit/28f2ae8a28528e28b3cf5b24025ddd60bd57f90a))

## [1.8.40] - 2026-07-18

### Added

- Enhance loop-detect and loop-execute workflows with improved error handling and output descriptions ([4d66c69](https://github.com/y-miyazaki/config/commit/4d66c694bfb699f50ca40e2cff614a3c8f1c2e0f))

### Changed

- Align pins to v1.8.40 (2c8c9ce) ([2b657e3](https://github.com/y-miyazaki/config/commit/2b657e364e67e28ee5e1313a51e4d20ab923782a))
- Finalize all pins v1.8.40 (5b3d244) ([2c8c9ce](https://github.com/y-miyazaki/config/commit/2c8c9ce50a31e97aeec3f32b06763bc1e2b23637))
- Pin all to release v1.8.40 (898575a) ([5b3d244](https://github.com/y-miyazaki/config/commit/5b3d2443c521bd09d34206c45f43730aad11787e))
- Pin all to v1.8.40 (4d66c69) ([898575a](https://github.com/y-miyazaki/config/commit/898575aae33d1b3c77f823deb318d760089ee753))

## [1.8.39] - 2026-07-18

### Added

- Implement loop-handoff artifact handling in loop-detect and loop-execute workflows ([eff0313](https://github.com/y-miyazaki/config/commit/eff03137fb3ada00f27b8db5d9a013db683b2411))

### Changed

- Align pins to v1.8.39 (9ba61b9) ([129fc9b](https://github.com/y-miyazaki/config/commit/129fc9b79f30515fcd4664c62cbe1f93f38e91cd))
- Finalize all pins v1.8.39 (636a084) ([9ba61b9](https://github.com/y-miyazaki/config/commit/9ba61b96a0ba594c92eb957fed74482547a96fe7))
- Pin all to release v1.8.39 (3dd22ac) ([636a084](https://github.com/y-miyazaki/config/commit/636a084035a840f04a6993daa42cb2666a4f338b))
- Pin all to v1.8.39 (eff0313) ([3dd22ac](https://github.com/y-miyazaki/config/commit/3dd22ac9191797b87994df71484568b1d42abe22))

## [1.8.38] - 2026-07-18

### Changed

- Align pins to v1.8.38 (7e0adb3) ([99d9bd1](https://github.com/y-miyazaki/config/commit/99d9bd12fb971d644fea1fb88783a398aedcec8f))
- Finalize all pins v1.8.38 (da75e13) ([7e0adb3](https://github.com/y-miyazaki/config/commit/7e0adb3e57ad6674028134e05e8cf33aef4e4fd5))
- Pin all to release v1.8.38 (a468234) ([da75e13](https://github.com/y-miyazaki/config/commit/da75e133fa9dd70754c3f0122e8e9f02f60d77ed))
- Pin all to v1.8.38 (ebb7197) ([a468234](https://github.com/y-miyazaki/config/commit/a4682345686aafa2443f6a8b4044e0c739d3ac0b))
- Update build_loop_candidate_json and enrich_target_json_with_ci_context functions to use temporary files for jq processing and improve error handling ([ebb7197](https://github.com/y-miyazaki/config/commit/ebb7197da8cf5306a36dc5a865cf7c4519bad6dd))

#### Dependencies

- Update dependency claude to v2.1.207 (#431) (mise) ([922686f](https://github.com/y-miyazaki/config/commit/922686f7d1c5b76e5308eeebf3e7bb0b313aaf70))
- Update dependency github:yvgude/lean-ctx to v3.9.6 (#430) (mise) ([94e04a7](https://github.com/y-miyazaki/config/commit/94e04a7f13055e7d33cf704ba8af92f10d72b747))
- Update dependency github:microsoft/apm to v0.24.1 (#429) (mise) ([13d8d25](https://github.com/y-miyazaki/config/commit/13d8d25e8a66f2c915e808725dddde889868d815))
- Update dependency aqua:aws/aws-cli to v2.35.21 (#428) (mise) ([c4fd431](https://github.com/y-miyazaki/config/commit/c4fd431cd6cc80f2c156c35669f49abef13580fe))

## [1.8.37] - 2026-07-17

### Fixed

- Restore heading level for CI Sweeper Test to ensure lint compliance (docs) ([6d01b6c](https://github.com/y-miyazaki/config/commit/6d01b6c115473c5447f77fb3410ff74affb7713f))

### Changed

- Align pins to v1.8.37 (1f0b8eb) ([79bec97](https://github.com/y-miyazaki/config/commit/79bec97381f7b5d64448900f72487dac22457964))
- Finalize all pins v1.8.37 (041e469) ([1f0b8eb](https://github.com/y-miyazaki/config/commit/1f0b8eb1e74a8e0b12bb6c2cfc71b92071084e48))
- Pin all to release v1.8.37 (ad318c5) ([041e469](https://github.com/y-miyazaki/config/commit/041e46905396e645ac7557174249c6814bc54e5d))
- Pin all to v1.8.37 (c82a069) ([ad318c5](https://github.com/y-miyazaki/config/commit/ad318c5b796262edd68a1ca3ad670350604c144a))
- Remove CI Sweeper Test markdown file as it is no longer needed (docs) ([c82a069](https://github.com/y-miyazaki/config/commit/c82a06942d1299e640911e4dcac6c173b2e4ab7d))
- Promote state for PR #427 [skip ci] (loop) ([5fabd42](https://github.com/y-miyazaki/config/commit/5fabd4262fa1f16c9b4c6e9af3a5a468e335c726))
- Loop-automated update (attempt 1) (#427) ([d065fe2](https://github.com/y-miyazaki/config/commit/d065fe2d1686f0c4b7a13c05d7bd8cd2c5c51d0e))
- Promote state for PR #426 [skip ci] (loop) ([b4bf443](https://github.com/y-miyazaki/config/commit/b4bf443237197ff22f75b9dadbdd993e1cd73590))
- Loop-automated update (attempt 1) (#426) ([8fed37d](https://github.com/y-miyazaki/config/commit/8fed37d746d6d4e4c8160bcaa576cf6fcf826a19))
- Update retention policy for state targets and run ledger to 30 days (loop) ([16e9520](https://github.com/y-miyazaki/config/commit/16e9520d540f0184ecc6ac448c609cf33fce0f2e))
- Append run log [skip ci] (loop) ([927c3d5](https://github.com/y-miyazaki/config/commit/927c3d501585a9ecfad909c04ba106753dda0868))
- Update state [skip ci] (loop) ([ccb2354](https://github.com/y-miyazaki/config/commit/ccb2354f7fa03482dc547e80e8cafc8afecd9cec))
- Update state [skip ci] (loop) ([b20d8ec](https://github.com/y-miyazaki/config/commit/b20d8ec37922f6d0986c7ad33e299c8e5ae98682))
- Append run log [skip ci] (loop) ([974f94d](https://github.com/y-miyazaki/config/commit/974f94d44f751604ff586f6bcabff2e33747533d))
- Update state [skip ci] (loop) ([7969fd6](https://github.com/y-miyazaki/config/commit/7969fd6d5d1b0f2e6092d079e1bf3aa1c51d6c1c))
- Update state [skip ci] (loop) ([29b61b9](https://github.com/y-miyazaki/config/commit/29b61b9429d69c4ec9ce2650be30a9e98ea0641a))
- Promote state for PR #425 [skip ci] (loop) ([f76d614](https://github.com/y-miyazaki/config/commit/f76d614f5b465397fc3a3a21616bf228542d01af))
- Loop-automated update (attempt 1) (#425) ([f73b703](https://github.com/y-miyazaki/config/commit/f73b7036f1f18112d7771fd9c252a90988e14f5c))

## [1.8.36] - 2026-07-17

### Changed

- Align pins to v1.8.36 (e9f7e78) ([a6fd278](https://github.com/y-miyazaki/config/commit/a6fd278ea6ba23f4eb7f59c86ed3514d08699189))
- Finalize all pins v1.8.36 (de4f533) ([e9f7e78](https://github.com/y-miyazaki/config/commit/e9f7e78c864e2bcdc0ed724ea718573f9ff4df55))
- Pin all to release v1.8.36 (663a0fa) ([de4f533](https://github.com/y-miyazaki/config/commit/de4f5337e3a5e1ca8f940b2e8af0e8c06d3c2d92))
- Pin all to v1.8.36 (982a508) ([663a0fa](https://github.com/y-miyazaki/config/commit/663a0facdfaefcb90a11bcb28596aedeab4a1307))
- Enhance notify_context and create_pr_body scripts for improved JSON handling and diff calculations (loop) ([982a508](https://github.com/y-miyazaki/config/commit/982a508d5c0da5ed62b1954968d084d272af950b))
- Append run log [skip ci] (loop) ([aba5f54](https://github.com/y-miyazaki/config/commit/aba5f54c5e043240f79f62ac696700101aa428bd))
- Update state [skip ci] (loop) ([cc0dc48](https://github.com/y-miyazaki/config/commit/cc0dc48f38d491ee44dc1ad0ff04e94f3bb87a71))
- Update state [skip ci] (loop) ([56b9b8e](https://github.com/y-miyazaki/config/commit/56b9b8ee503a71adbd41234bf72e2e83c62a2bba))
- Update heading level in CI Sweeper Test documentation for lint compliance ([81d0aa8](https://github.com/y-miyazaki/config/commit/81d0aa886aa07e52e533c338902c0aa480683ac2))

## [1.8.35] - 2026-07-17

### Changed

- Align pins to v1.8.35 (3373cba) ([d06d196](https://github.com/y-miyazaki/config/commit/d06d19646570abb849987552c0df528c5ca41f68))
- Finalize all pins v1.8.35 (a25657c) ([3373cba](https://github.com/y-miyazaki/config/commit/3373cba072024c0883ccc3ebe38da46c481118f2))
- Pin all to release v1.8.35 (27db91b) ([a25657c](https://github.com/y-miyazaki/config/commit/a25657c15359fd518a5bf24f433a999d98f161cc))
- Pin all to v1.8.35 (0444696) ([27db91b](https://github.com/y-miyazaki/config/commit/27db91b96e1cd7144d7c6f9d22abad17a55cfb84))
- Align pins to v1.8.35 (afac8e4) ([0444696](https://github.com/y-miyazaki/config/commit/044469656dec3ed550de362c5619ada3b4da1788))
- Finalize all pins v1.8.35 (4fcde27) ([281cec8](https://github.com/y-miyazaki/config/commit/281cec8e6422573ef61b303311b4046067c724d9))
- Pin all to release v1.8.35 (e4f04bb) ([eee78f5](https://github.com/y-miyazaki/config/commit/eee78f55762a8299de7b52f1902acb43d3e16715))
- Pin all to v1.8.35 (39ddcd7) ([ba11b20](https://github.com/y-miyazaki/config/commit/ba11b20309e2082617a2b6173182a1403b9ff1d9))
- Update pending PR handling in loop-detect actions and enhance documentation for clarity (loop) ([39ddcd7](https://github.com/y-miyazaki/config/commit/39ddcd7e1c260db0f1d1ad6cc0c064d56dc53830))
- Increase max runs per day for CI sweeper from 10 to 50 (loop) ([850904e](https://github.com/y-miyazaki/config/commit/850904e2172730b95b8e3259bb8dd5ad6f52c283))
- Append run log [skip ci] (loop) ([50b395e](https://github.com/y-miyazaki/config/commit/50b395e79e67bdc2852545b5509b609a3d49ea66))
- Standardize agent implementer model description across workflow documentation (workflows) ([d3e0e10](https://github.com/y-miyazaki/config/commit/d3e0e10963bf439bf80c3eb4ccaed0e7f3d78629))
- Update agent implementer model to cursor-grok-4.5-low across multiple workflow files (workflows) ([0e3fbe5](https://github.com/y-miyazaki/config/commit/0e3fbe5c19853a4e4423ec38832921ec0f6f6ef0))
- Append run log [skip ci] (loop) ([0689f7b](https://github.com/y-miyazaki/config/commit/0689f7b24ef9a02e8f8caef7e37c46651c6b0ca9))
- Add CI Sweeper Test markdown file with intentional lint failures for testing ([568a3b4](https://github.com/y-miyazaki/config/commit/568a3b411ba75ef776a84d23e708489443fca7cb))

#### Dependencies

- Update dependency github:yvgude/lean-ctx to v3.9.5 (#424) (mise) ([ffdb638](https://github.com/y-miyazaki/config/commit/ffdb63846d068ed81f8dde9130aaa03f9318e047))
- Update dependency pnpm to v11.11.0 (#419) (mise) ([3c25c16](https://github.com/y-miyazaki/config/commit/3c25c16e80a66c24f9c49d1555b6471359d670d9))

## [1.8.34] - 2026-07-17

### Changed

- Align pins to v1.8.34 (9387019) ([c3c6770](https://github.com/y-miyazaki/config/commit/c3c6770d88a5cf5031f34fb352ebb63154237483))
- Finalize all pins v1.8.34 (52504b6) ([9387019](https://github.com/y-miyazaki/config/commit/938701916a57f5f1f482bc2ddab9da3b2e5e91b3))
- Pin all to release v1.8.34 (7f0a619) ([52504b6](https://github.com/y-miyazaki/config/commit/52504b6a518baf7e7773d04f7cbe719d60c399c1))
- Pin all to v1.8.34 (f8bce82) ([7f0a619](https://github.com/y-miyazaki/config/commit/7f0a6194ae4f402522f2d24893e9093ca3d75d8c))
- Append run log [skip ci] (#421) (loop) ([f8bce82](https://github.com/y-miyazaki/config/commit/f8bce821a461ac5b0a02db554b690d9c142fb62c))
- Append run log [skip ci] (#423) (loop) ([7dd4480](https://github.com/y-miyazaki/config/commit/7dd4480b055e52074555f4f30ba56ced52727947))
- Append run log [skip ci] (#422) (loop) ([f5b9a66](https://github.com/y-miyazaki/config/commit/f5b9a667432239607f0c100bb3d76248c3210885))
- Append run log [skip ci] (loop) ([93d45b4](https://github.com/y-miyazaki/config/commit/93d45b4809422328076ee191c078bed5826f4e09))
- Append run log [skip ci] (loop) ([72292af](https://github.com/y-miyazaki/config/commit/72292afc7a062d7c615343ddb8eeabd1ec28a911))
- Append run log [skip ci] (loop) ([7e9f56e](https://github.com/y-miyazaki/config/commit/7e9f56ea626e660c92fe9557a29b62fe8625f77c))
- Append run log [skip ci] (loop) ([3a2d594](https://github.com/y-miyazaki/config/commit/3a2d594b8d4893fce5db8a9ecef413d70307c2cf))

## [1.8.33] - 2026-07-17

### Changed

- Append run log [skip ci] (loop) ([eea103d](https://github.com/y-miyazaki/config/commit/eea103d45241265498bea0027bdd0357b49cdfdb))
- Clear_pending state for PR #416 [skip ci] (loop) ([f3c0355](https://github.com/y-miyazaki/config/commit/f3c03559f1178ddeca1e764e5d1d644150fde2e5))
- Append run log [skip ci] (loop) ([e471320](https://github.com/y-miyazaki/config/commit/e471320e895faccea194fdc3e89bb134483ed8d7))
- Update state [skip ci] (loop) ([b00e12d](https://github.com/y-miyazaki/config/commit/b00e12dc59ca82aa347afdec5111c848eede8320))
- Update state [skip ci] (loop) ([9024b44](https://github.com/y-miyazaki/config/commit/9024b447571162cd238494d47812983bf2e275d4))
- Add reversed link syntax example to CI Sweeper Test documentation ([87ad883](https://github.com/y-miyazaki/config/commit/87ad883c8f31e69c592521a835ddfb8c0899b644))
- Append run log [skip ci] (loop) ([64b7ded](https://github.com/y-miyazaki/config/commit/64b7dedc4e1a40c0f447233233dc9c2e161077fe))
- Update state [skip ci] (loop) ([f046fe6](https://github.com/y-miyazaki/config/commit/f046fe69ed3f8dd36fd56b61cf82cf3cd404f76b))

#### Dependencies

- Update dependency github:yvgude/lean-ctx to v3.9.4 (#418) (mise) ([44cb198](https://github.com/y-miyazaki/config/commit/44cb19869475c5f54768775937e9939f45044806))

## [1.8.32] - 2026-07-17

### Added

- Enhance detection logic with scoped head branch support (loop-detect) ([5e5d12f](https://github.com/y-miyazaki/config/commit/5e5d12faf4b3885c24149c2232793612164dc8b6))
- Add markdown link check configuration and update checksums in lockfile ([9d32136](https://github.com/y-miyazaki/config/commit/9d321360ff992f27fe855bbdac63ef4a42c251bd))

### Changed

- Align pins to v1.8.32 (7a51271) ([cc768d3](https://github.com/y-miyazaki/config/commit/cc768d3ffd34d21a1e6f17f42c5fce01af9412eb))
- Finalize all pins v1.8.32 (365a11e) ([7a51271](https://github.com/y-miyazaki/config/commit/7a51271120c6ab965a606d86d3cc4dbad8922477))
- Pin all to release v1.8.32 (11168cd) ([365a11e](https://github.com/y-miyazaki/config/commit/365a11ee0b4e4ecce364d84279c48cfc1a3be777))
- Pin all to v1.8.32 (3eb752d) ([11168cd](https://github.com/y-miyazaki/config/commit/11168cd8c77cf8c4d54320d51ef84decb49bc147))
- Clear_pending state for PR #415 [skip ci] (loop) ([3eb752d](https://github.com/y-miyazaki/config/commit/3eb752d9df00bb257bab35c1551cd4746f1d0ce2))
- Append run log [skip ci] (loop) ([0cd3a62](https://github.com/y-miyazaki/config/commit/0cd3a62d4251d645ac5f58f31020015fc9e145e6))
- Update state [skip ci] (loop) ([dc4ed1a](https://github.com/y-miyazaki/config/commit/dc4ed1a05b9dadca77c8faeddb8932dad94bc81e))
- Append run log [skip ci] (loop) ([a76a10d](https://github.com/y-miyazaki/config/commit/a76a10d40d8ff6639b0c072291d0395553a72978))
- Update state [skip ci] (loop) ([45deea6](https://github.com/y-miyazaki/config/commit/45deea61534e15900389fcee953f6d0490dac894))
- Update state [skip ci] (loop) ([f3ff7c2](https://github.com/y-miyazaki/config/commit/f3ff7c233194f7657649ae19e6cb8443aed5703c))
- Add CI Sweeper Test markdown file for dogfood testing ([bd64af5](https://github.com/y-miyazaki/config/commit/bd64af5ffbe73498aa7442cc6315045c238f1e99))
- Update lockfile with new generated timestamps and updated script checksums ([0fa1e4a](https://github.com/y-miyazaki/config/commit/0fa1e4af81f64ac71d75c9b8dd89891eb28c6687))

#### Dependencies

- Update dependency pipx:headroom-ai to v0.31.0 (#409) (mise) ([7a18340](https://github.com/y-miyazaki/config/commit/7a1834060acfb22e4711649dfcf7e16f9b25cf7b))
- Update dependency claude to v2.1.206 (#414) (mise) ([7fe2ce4](https://github.com/y-miyazaki/config/commit/7fe2ce44c41672989003859670b2c45b4b25f6d6))
- Update dependency aqua:github/copilot-cli to v1.0.70 (#413) (mise) ([4c886c9](https://github.com/y-miyazaki/config/commit/4c886c949807b8899daa9b16bb9e18fb6df53581))

## [1.8.31] - 2026-07-17

### Changed

- Align pins to v1.8.31 (73d74ce) ([4e116d9](https://github.com/y-miyazaki/config/commit/4e116d994437398ce74580f4de6f779d2662da36))
- Finalize all pins v1.8.31 (4f3ef86) ([73d74ce](https://github.com/y-miyazaki/config/commit/73d74ce12720bcad2e95b56c30cf475d2a7e751a))
- Pin all to release v1.8.31 (cf5428b) ([4f3ef86](https://github.com/y-miyazaki/config/commit/4f3ef86bd5699872523e0e3a80985320db4a46bd))
- Pin all to v1.8.31 (ece3e47) ([cf5428b](https://github.com/y-miyazaki/config/commit/cf5428b7f8ec2b9bf4b052bc8517ee45cb9c8e35))
- Append run log [skip ci] (loop) ([e21a326](https://github.com/y-miyazaki/config/commit/e21a3261a8b5efa11e3374a74a48455836ce13f1))
- Update state [skip ci] (loop) ([92a9a3e](https://github.com/y-miyazaki/config/commit/92a9a3e0b39ae76ddd96c93d0000d72af552208c))
- Update state [skip ci] (loop) ([7096e12](https://github.com/y-miyazaki/config/commit/7096e12b0e58d7082ed39306684e4d3eacf683d8))
- Update state [skip ci] (loop) ([2c7d03b](https://github.com/y-miyazaki/config/commit/2c7d03b77b6ffdb397cd8f6f22920e23ef261eac))
- Update state [skip ci] (loop) ([dca0bd4](https://github.com/y-miyazaki/config/commit/dca0bd47ec6e9b270f0622bb5605dae235c88260))
- Clear_pending state for PR #406 [skip ci] (loop) ([069c8a1](https://github.com/y-miyazaki/config/commit/069c8a15b30e894691aa4887fcab8300fc782141))
- Clear_pending state for PR #407 [skip ci] (loop) ([8d369ae](https://github.com/y-miyazaki/config/commit/8d369aed9e27ad19d4925a1198d452ba967c563a))

#### Dependencies

- Update dependency aqua to v2.60.2 (#412) (mise) ([e3ed505](https://github.com/y-miyazaki/config/commit/e3ed5059ca55f401fbc10c1ce58c1490460d2974))
- Update mise to v2026.7.5 (#411) (github-actions-tool-version) ([c993d15](https://github.com/y-miyazaki/config/commit/c993d159232795c76da0ccfba9a0c34855be6c15))
- Update dependency aqua:aws/aws-cli to v2.35.20 (#410) (mise) ([33ec3b2](https://github.com/y-miyazaki/config/commit/33ec3b262ad82be59e83e7f72f7b46bba62a4491))
- Update mise to v2026.7.4 (#408) (github-actions-tool-version) ([96d6ac1](https://github.com/y-miyazaki/config/commit/96d6ac1a8cc3e6f185856c89a230bd36c2b68807))

## [1.8.30] - 2026-07-16

### Changed

- Update dependencies to version 1.8.29 across various workflows and configuration files, including changes to AWS MCP command execution method and documentation updates for OAuth integration. This ensures consistency and reflects the latest improvements in the project. ([0098282](https://github.com/y-miyazaki/config/commit/0098282039f73bf3aba3a67a02568c0dec11c2a5))

## [1.8.29] - 2026-07-16

### Changed

- Update AWS MCP configuration to use bash for command execution and remove deprecated awslabs-aws-api-mcp-server. Adjust documentation to reflect these changes and clarify the adoption of AWS MCP as the primary API operation tool. ([45afa9c](https://github.com/y-miyazaki/config/commit/45afa9c0f1dd5b8227bfd9efc86345fd45b0e65c))

## [1.8.28] - 2026-07-16

### Changed

- Align pins to v1.8.28 (7b0e855) ([23aab56](https://github.com/y-miyazaki/config/commit/23aab5619704545acaed28993f57424c9d8871d7))
- Finalize all pins v1.8.28 (918e16a) ([7b0e855](https://github.com/y-miyazaki/config/commit/7b0e8557d0544acef512cb7e5e81f96abf19bd44))
- Pin all to release v1.8.28 (c805e7f) ([918e16a](https://github.com/y-miyazaki/config/commit/918e16aeda601e99b06c7d119ad6fe8a834c9b26))
- Pin all to v1.8.28 (b0b0883) ([c805e7f](https://github.com/y-miyazaki/config/commit/c805e7f2236741af7eac11f0e83ca3ccd1d0eba9))
- Standardize PR handling configurations and enhance notification features (loop) ([b0b0883](https://github.com/y-miyazaki/config/commit/b0b0883e3f5b2d0708cb441a6808fb78030becc9))
- Append run log [skip ci] (loop) ([4c389fe](https://github.com/y-miyazaki/config/commit/4c389fe0fb356672e67b534cfb7b20ebe10d0e94))
- Update state [skip ci] (loop) ([0ca2f14](https://github.com/y-miyazaki/config/commit/0ca2f1464818a713c543aacb987aecffbe93274c))
- Update state [skip ci] (loop) ([1875e9b](https://github.com/y-miyazaki/config/commit/1875e9bfd50ea4a6a582f39c3f02898c1005533f))
- Update loop caller configuration and finalize strategies for PR handling (loop) ([625e178](https://github.com/y-miyazaki/config/commit/625e1787e4f77c66b9cdbad51aefe52f8e1edcbf))
- Append run log [skip ci] (loop) ([861fb08](https://github.com/y-miyazaki/config/commit/861fb08764c735ef9b2e35e40ad9623edfada160))
- Update state [skip ci] (loop) ([d6f041b](https://github.com/y-miyazaki/config/commit/d6f041b82e51e28f4dd2ec714760a645fcb6999e))
- Update state [skip ci] (loop) ([6f6f07c](https://github.com/y-miyazaki/config/commit/6f6f07ccf6f3094c17be2bbb26ff4e17f92509c5))
- Append run log [skip ci] (loop) ([f87b61d](https://github.com/y-miyazaki/config/commit/f87b61d9c264309459a04b1769942bc26a3c3455))
- Update state [skip ci] (loop) ([8db6661](https://github.com/y-miyazaki/config/commit/8db6661438e4afa5a97570b109c827c7f11884b7))
- Update state [skip ci] (loop) ([8972963](https://github.com/y-miyazaki/config/commit/89729633bc9e3ff06fcf1e03e991cda2e53fb501))

## [1.8.27] - 2026-07-16

### Changed

- Align pins to v1.8.27 (918db24) ([35953d5](https://github.com/y-miyazaki/config/commit/35953d539383a4f5503772f47a73c5c7c6853481))
- Finalize all pins v1.8.27 (33508f1) ([918db24](https://github.com/y-miyazaki/config/commit/918db24bc160b02462748456a742eba08c78cbf0))
- Pin all to release v1.8.27 (e043354) ([33508f1](https://github.com/y-miyazaki/config/commit/33508f1dc107530fb90b4401e0a033e6efa3079f))
- Pin all to v1.8.27 (47f3fb5) ([e043354](https://github.com/y-miyazaki/config/commit/e0433542c1084203d5684f97f593346186e391fa))

## [1.8.26] - 2026-07-16

### Fixed

- Set git identity on push_head finalize and fix notify trap (#404) (loop) ([86080c9](https://github.com/y-miyazaki/config/commit/86080c96bb7a03745719a81205b693bff6906e4c))
- Scope concurrency group per workflow_run id (#403) (ci-sweeper) ([fb54ce0](https://github.com/y-miyazaki/config/commit/fb54ce0bbe13f3c8cfdd48f9f44115f5bb1ef123))
- Escape JSON braces in detect_domain_env_json format() (#402) (ci-sweeper) ([dcbfd3d](https://github.com/y-miyazaki/config/commit/dcbfd3d37726b1daaca55a83fe3025e0bedbed08))

### Changed

- Align pins to v1.8.26 (f2c4021) ([47f3fb5](https://github.com/y-miyazaki/config/commit/47f3fb54aa5eda88b51ec09e003608a82fa51278))
- Finalize all pins v1.8.26 (179c4a3) ([f2c4021](https://github.com/y-miyazaki/config/commit/f2c4021e7dbe45f824eaf46d86641a3ff6624979))
- Pin all to release v1.8.26 (ce70870) ([179c4a3](https://github.com/y-miyazaki/config/commit/179c4a3d75aff08f72f6083131dfbb98803243e6))
- Pin all to v1.8.26 (13975e8) ([ce70870](https://github.com/y-miyazaki/config/commit/ce70870e6b5943030c3193a59972616f0d9b644c))
- Align pins to v1.8.27 (ecb346a) ([13975e8](https://github.com/y-miyazaki/config/commit/13975e897b6ccbada17ded542e7568f63daa6fa1))
- Finalize all pins v1.8.27 (cf11d87) ([8fa45bb](https://github.com/y-miyazaki/config/commit/8fa45bb95ac8a3b7f57118fd6ff7cd1788db5487))
- Pin all to release v1.8.27 (9834099) ([77ffacd](https://github.com/y-miyazaki/config/commit/77ffacd257f3472e1c4ed063e55a5a3af03d4882))
- Pin all to v1.8.27 (86080c9) ([93d9638](https://github.com/y-miyazaki/config/commit/93d9638ed0bd25e373ae56c9fe92d7ee1c48acd6))
- Update state [skip ci] (loop) ([5a950a0](https://github.com/y-miyazaki/config/commit/5a950a0133486ea2fa9ac924b77761476a6bd557))
- Update state [skip ci] (loop) ([c2e7efb](https://github.com/y-miyazaki/config/commit/c2e7efb76844757114b509bb880881c655c98ad8))
- Update state [skip ci] (loop) ([31ff768](https://github.com/y-miyazaki/config/commit/31ff768e91e64faa7974e6c953f5073bbc3ad213))
- Update state [skip ci] (loop) ([04a2319](https://github.com/y-miyazaki/config/commit/04a2319ba105d0200f640aa835099094831efa05))
- Update state [skip ci] (loop) ([fb8a669](https://github.com/y-miyazaki/config/commit/fb8a6694995e652068e48088cb90af32adcb9e13))
- Update state [skip ci] (loop) ([41a1875](https://github.com/y-miyazaki/config/commit/41a1875a17cf2baf2def445cc5bceffb714367fa))
- Update state [skip ci] (loop) ([940683d](https://github.com/y-miyazaki/config/commit/940683d775cfb86f4cafade6d16a0644d5a0e542))
- Align pins to v1.8.26 (0ae1c02) ([3743990](https://github.com/y-miyazaki/config/commit/374399044ebd57ed070290924f5e2205d4fc751a))
- Finalize all pins v1.8.26 (c587cbf) ([0ae1c02](https://github.com/y-miyazaki/config/commit/0ae1c021964530c4bf7e0f1e9f3ba78e422d32a9))
- Pin all to release v1.8.26 (ac9b8d7) ([c587cbf](https://github.com/y-miyazaki/config/commit/c587cbf767dedadc7a61f993d3cdd092e6421f91))
- Pin all to v1.8.26 (7fc465f) ([ac9b8d7](https://github.com/y-miyazaki/config/commit/ac9b8d75db3a25ddbe6430fbc229ac514a8ef81f))
- Reorganize loop engineering documentation and workflows ([1764dca](https://github.com/y-miyazaki/config/commit/1764dcaaa3aa2b361b2255b3b155237883520529))
- Clean up apm-hooks and settings configuration ([59125dc](https://github.com/y-miyazaki/config/commit/59125dc90f28eab925c69f6bb5940030faea25ec))

#### Dependencies

- Update dependency github:DeusData/codebase-memory-mcp to v0.9.0 (#395) (mise) ([70c7779](https://github.com/y-miyazaki/config/commit/70c7779102967ae9c628b017d6e880470f291523))
- Update dependency claude to v2.1.205 (#400) (mise) ([e4aa672](https://github.com/y-miyazaki/config/commit/e4aa672051e6c8b3fbaba72aa42441cb56b48fd5))
- Update dependency aqua:aws/aws-cli to v2.35.19 (#399) (mise) ([3526acb](https://github.com/y-miyazaki/config/commit/3526acbc03d8e1f93c830bf32bf09d2f0a0b2c46))
- Update terraform to v1.15.8 (#398) (terraform) ([295d387](https://github.com/y-miyazaki/config/commit/295d387a5e18c2ac7aba350c129a502e46c994ed))
- Update dependency aqua:aws/aws-cli to v2.35.18 (#397) (mise) ([211b25f](https://github.com/y-miyazaki/config/commit/211b25f83291c06940fc19a70a257525b033a39a))
- Update mise to v2026.7.3 (#396) (github-actions-tool-version) ([19284d5](https://github.com/y-miyazaki/config/commit/19284d577ee45b1647c060492c246fe9dc59e42d))

## [1.8.25] - 2026-07-15

### Changed

- Align pins to v1.8.25 (175b15b) ([72f4607](https://github.com/y-miyazaki/config/commit/72f4607806a44f3dec515526da1012271c14379d))
- Finalize all pins v1.8.25 (3de8f8a) ([175b15b](https://github.com/y-miyazaki/config/commit/175b15b5ccc689524c9370247597666446007cc8))
- Pin all to release v1.8.25 (097c069) ([3de8f8a](https://github.com/y-miyazaki/config/commit/3de8f8a241ead56612f2436297d90cc114df7014))
- Pin all to v1.8.25 (7cbcd01) ([097c069](https://github.com/y-miyazaki/config/commit/097c069ac1f3efd659479adb74395b997ae06eb8))
- Append run log [skip ci] (loop) ([b738cdb](https://github.com/y-miyazaki/config/commit/b738cdbcbfdfd3686abbfe18dbb3fe80dda8f0bc))

#### Dependencies

- Update dependency github:yvgude/lean-ctx to v3.9.3 (#394) (mise) ([66c707b](https://github.com/y-miyazaki/config/commit/66c707b9bedc2346816504e9c336915d4474893d))
- Update aws-actions/configure-aws-credentials action to v6.2.2 (#386) (github-actions) ([a188072](https://github.com/y-miyazaki/config/commit/a188072d5758dcaa37954e1758bcefd614b798a4))
- Update actions/setup-java action to v5.5.0 (#391) (github-actions) ([d1bff9e](https://github.com/y-miyazaki/config/commit/d1bff9e11d0f452662a3fbf7c1ea917fd3db6c89))
- Update module go:golang.org/x/tools/gopls to v0.23.0 (#392) (mise) ([94e7f51](https://github.com/y-miyazaki/config/commit/94e7f513dea6ad5e7991290beaa1f30fc5683519))

## [1.8.24] - 2026-07-15

### Changed

- Align pins to v1.8.24 (b69a441) ([9cad779](https://github.com/y-miyazaki/config/commit/9cad7792fa027690541612ba5dd8e194e0832357))
- Finalize all pins v1.8.24 (ef50439) ([b69a441](https://github.com/y-miyazaki/config/commit/b69a441bbf15cf3d7a02f5fb7377f9ec81f14e45))
- Pin all to release v1.8.24 (eff5232) ([ef50439](https://github.com/y-miyazaki/config/commit/ef50439e351489dfb4503a47fb7cbef5a72e76d3))
- Pin all to v1.8.24 (266cff5) ([eff5232](https://github.com/y-miyazaki/config/commit/eff5232023d6139ae064aaff01d86680e5bc7b32))
- Enhance loop script with grouping for verifier attempts ([266cff5](https://github.com/y-miyazaki/config/commit/266cff567d0447cdf7f4024630518f6bc95d4089))
- Promote state for PR #393 [skip ci] (loop) ([f17a519](https://github.com/y-miyazaki/config/commit/f17a519ddcd90c8ab7ba2fedc39cced906dfd917))
- Loop-automated update (attempt 1) (#393) ([9ca7f08](https://github.com/y-miyazaki/config/commit/9ca7f086b4dccbf044e223b3da017e60157c77fc))
- Append run log [skip ci] (loop) ([2bd26c7](https://github.com/y-miyazaki/config/commit/2bd26c7a9789a5272d1a1d6b7691814c9cc5a6d1))
- Update state [skip ci] (loop) ([6a7eb99](https://github.com/y-miyazaki/config/commit/6a7eb998209b32d2ad8b23d10ce227c0d89c40ad))
- Update state [skip ci] (loop) ([95e824c](https://github.com/y-miyazaki/config/commit/95e824c382f2acbe12f48857cd0f670468667951))

## [1.8.23] - 2026-07-15

### Changed

- Align pins to v1.8.23 (8f636c5) ([c07d006](https://github.com/y-miyazaki/config/commit/c07d006edcf1860ce5ba85cbeb999bd319d40692))
- Finalize all pins v1.8.23 (e89bafc) ([8f636c5](https://github.com/y-miyazaki/config/commit/8f636c5439196590a9de61b5ec4710bcbdd7cca5))
- Pin all to release v1.8.23 (479d3b1) ([e89bafc](https://github.com/y-miyazaki/config/commit/e89bafc00a46b0a808394f11a87cad3f4b461363))
- Pin all to v1.8.23 (87aa50a) ([479d3b1](https://github.com/y-miyazaki/config/commit/479d3b1b9b4baf729186079c6a72b7fa32ed8df7))
- Update instruction and checklist files for improved clarity and precision ([87aa50a](https://github.com/y-miyazaki/config/commit/87aa50ae1b35e43948678f80bd5ba1c36e726594))

#### Dependencies

- Update dependency claude to v2.1.204 (#390) (mise) ([2ca60ea](https://github.com/y-miyazaki/config/commit/2ca60eaa2f7aa5605c7ddcd8351cf5ff8145d0e5))
- Update dependency aqua:github/copilot-cli to v1.0.69 (#389) (mise) ([1c4761c](https://github.com/y-miyazaki/config/commit/1c4761cb7bdcbb488c140a2685ee9ea232c3de1c))
- Update dependency aqua:aws/aws-cli to v2.35.17 (#388) (mise) ([40fca05](https://github.com/y-miyazaki/config/commit/40fca05edfde676028c9b48ad5ab8c071b048635))
- Update dependency aqua:astral-sh/uv to v0.11.28 (#387) (mise) ([9755d48](https://github.com/y-miyazaki/config/commit/9755d48990f5fd012fbd7ab77563bde1d5252015))
- Update dependency astral-sh/uv to v0.11.28 (#385) (github-actions-tool-version) ([1e9880c](https://github.com/y-miyazaki/config/commit/1e9880c352a66d903941900f864987ff6c1bd8a3))
- Update mise to v2026.7.2 (#384) (github-actions-tool-version) ([9cc74fd](https://github.com/y-miyazaki/config/commit/9cc74fdedc8ecd6057f5ba0c1a4bb3bb01d3d672))
- Update dependency golang/go to v1.26.5 (#383) (github-actions-tool-version) ([7de604c](https://github.com/y-miyazaki/config/commit/7de604c5a5ab05cb368bd47bdf60b6be266712e7))

## [1.8.22] - 2026-07-14

### Changed

- Align pins to v1.8.22 (4885292) ([3283b34](https://github.com/y-miyazaki/config/commit/3283b34bd5d549ecceaba0fbf0916e910f8f21c9))
- Finalize all pins v1.8.22 (a6478a1) ([4885292](https://github.com/y-miyazaki/config/commit/4885292fd83f1a0db7d8bbdee476486ee566d4b6))
- Pin all to release v1.8.22 (6f6613e) ([a6478a1](https://github.com/y-miyazaki/config/commit/a6478a1fc17618904de851702a499a78b0766fcb))
- Pin all to v1.8.22 (e64f1af) ([6f6613e](https://github.com/y-miyazaki/config/commit/6f6613ec09af4ba3744bb14ae809b3458ff325e0))
- Promote state for PR #381 [skip ci] (loop) ([dfe9268](https://github.com/y-miyazaki/config/commit/dfe9268a3a15aa7cb12848a1243c08949139fa38))
- Loop-automated update (attempt 1) (#381) ([a74ce08](https://github.com/y-miyazaki/config/commit/a74ce084cdc65c77d1a32e66a798b9d8da78cb18))
- Append run log [skip ci] (loop) ([8fe16af](https://github.com/y-miyazaki/config/commit/8fe16af124e2882c6495648b49fa12a7d409d38d))
- Update state [skip ci] (loop) ([4fd691d](https://github.com/y-miyazaki/config/commit/4fd691dd764159bc7aed9a4b623eec9962eeeb9c))
- Update state [skip ci] (loop) ([4303d0d](https://github.com/y-miyazaki/config/commit/4303d0d9f8ffe4085d9c01864bfd82203719e525))
- Promote state for PR #379 [skip ci] (loop) ([25424ea](https://github.com/y-miyazaki/config/commit/25424ea6d7c81da0de6bd8a2c13ef313404ada5f))
- Loop-automated update (attempt 1) (#379) ([9aec23b](https://github.com/y-miyazaki/config/commit/9aec23bc0b5f7a710d0ad486981faf7f84701ec6))
- Append run log [skip ci] (loop) ([40f32c6](https://github.com/y-miyazaki/config/commit/40f32c649277fd743e4ee6b59129811d448a95c4))
- Update state [skip ci] (loop) ([f5ccde7](https://github.com/y-miyazaki/config/commit/f5ccde7461a935822972d9701c0570062a3a5d68))
- Update state [skip ci] (loop) ([98c4627](https://github.com/y-miyazaki/config/commit/98c46277d918b1a0b2bae8b20f171e5fe3cd5a02))
- Update mcp configurations and dependencies to use lean-ctx-bin and new uvx version ([806c4d8](https://github.com/y-miyazaki/config/commit/806c4d8f46135e08c756fef9bc7dffc19874b3d7))

#### Dependencies

- Update ecspresso to v2.8.5 (#382) (ecspresso) ([e64f1af](https://github.com/y-miyazaki/config/commit/e64f1af97634cbf7a6f51a58997d1e115da8b8af))
- Update dependency github:yvgude/lean-ctx to v3.9.2 (#380) (mise) ([6d04020](https://github.com/y-miyazaki/config/commit/6d04020a928aa85ec6961c6a8bcf60e978eb05df))
- Update mise to v2026.7.1 (#378) (github-actions-tool-version) ([4ef0b9f](https://github.com/y-miyazaki/config/commit/4ef0b9fa0048aa828ddcb8afbe396595e68feb15))

## [1.8.21] - 2026-07-14

### Changed

- Align pins to v1.8.21 (98020d8) ([d4b44ec](https://github.com/y-miyazaki/config/commit/d4b44ecf01aa52a08aed550da99a735009af531b))
- Finalize all pins v1.8.21 (2361d1b) ([98020d8](https://github.com/y-miyazaki/config/commit/98020d80e7a86fa253748b23b19443ff57f97e1b))
- Pin all to release v1.8.21 (34074c9) ([2361d1b](https://github.com/y-miyazaki/config/commit/2361d1b8a03c043bb568581362af340e82c7d363))
- Pin all to v1.8.21 (77ca5b0) ([34074c9](https://github.com/y-miyazaki/config/commit/34074c97d7efc2db36a63dc9887d24a3b02b9b38))
- Update exclude patterns in pre-commit configuration files to include .loop/ state ([4a83ca3](https://github.com/y-miyazaki/config/commit/4a83ca30097c12fff60f04f61b76d72b13070c89))
- Update last_sha in state-changelog.json (loop) ([a1f76b3](https://github.com/y-miyazaki/config/commit/a1f76b3100ada8fbdff495c3bf5814663d92c018))

#### Dependencies

- Update module go:github.com/oapi-codegen/oapi-codegen/v2/cmd/oapi-codegen to v2.7.2 (#377) (mise) ([77ca5b0](https://github.com/y-miyazaki/config/commit/77ca5b091c315c3a8177ab802511b038abf52c97))
- Update dependency claude to v2.1.202 (#376) (mise) ([1c8daad](https://github.com/y-miyazaki/config/commit/1c8daad582ad7d9d2935d0de336365ae5e44a8ca))
- Update dependency aqua:astral-sh/uv to v0.11.27 (#375) (mise) ([6b83afa](https://github.com/y-miyazaki/config/commit/6b83afa570961f5ef4f8b2d86b122fb44a00f833))
- Update dependency aqua:jdx/usage to v3.5.4 (#374) (mise) ([4f31067](https://github.com/y-miyazaki/config/commit/4f31067ef4701f155df1501725bb3aba1a3da0d3))
- Update dependency aqua:aws/aws-cli to v2.35.16 (#373) (mise) ([429d910](https://github.com/y-miyazaki/config/commit/429d910e0e0c28596e3ccf75b857f3836c96af14))
- Update dependency github:yvgude/lean-ctx to v3.9.1 (#355) (mise) ([c3a1a79](https://github.com/y-miyazaki/config/commit/c3a1a790b4492dfe9f9b24e2eb0e138014ef484f))

## [1.8.20] - 2026-07-13

### Added

- Add run_agent_capture function to preserve USAGE_* globals and update agent calls (loop) ([02fb2c7](https://github.com/y-miyazaki/config/commit/02fb2c73f242d1544de2ae0561b25b37de9787c3))

### Changed

- Align pins to v1.8.20 (fd6e4af) ([18bb7a9](https://github.com/y-miyazaki/config/commit/18bb7a935d5c91d056fba9120e513d90b8c968c9))
- Finalize all pins v1.8.20 (c4ca066) ([fd6e4af](https://github.com/y-miyazaki/config/commit/fd6e4af7771901f16cd1780fa777f9f2c7539753))
- Pin all to release v1.8.20 (ffc0f95) ([c4ca066](https://github.com/y-miyazaki/config/commit/c4ca0661925756794dfe888a4c91f6c880558f3e))
- Pin all to v1.8.20 (02fb2c7) ([ffc0f95](https://github.com/y-miyazaki/config/commit/ffc0f9575b6d3d4f0dc9aab40e498b862205f455))
- Promote state for PR #372 [skip ci] (loop) ([8b8e065](https://github.com/y-miyazaki/config/commit/8b8e065e3ecbdd41084f3b254e46c08c5858f12d))
- Loop-automated update (attempt 1) (#372) ([efecc24](https://github.com/y-miyazaki/config/commit/efecc2477026b50c116492a1aaf135c49e832958))
- Append run log [skip ci] (loop) ([77830d8](https://github.com/y-miyazaki/config/commit/77830d81009ca3536cc909fec05ded1c338f5f94))
- Update state [skip ci] (loop) ([1b23f8c](https://github.com/y-miyazaki/config/commit/1b23f8cd8eba3aa7098e67b30516bb3cd8004e35))
- Update state [skip ci] (loop) ([f1c7ee7](https://github.com/y-miyazaki/config/commit/f1c7ee731f0b5ae491fc68532f446d20841829ed))
- Raise changelog daily run budget for verification (loop) ([c88ec17](https://github.com/y-miyazaki/config/commit/c88ec170e8073ec9aea283a811cec84f0ec3f183))
- Append run log [skip ci] (loop) ([c71f337](https://github.com/y-miyazaki/config/commit/c71f3371e1494329468f35aecb5b1ffa442cbf5a))
- Append run log [skip ci] (loop) ([2b5f4d2](https://github.com/y-miyazaki/config/commit/2b5f4d2815ee8302972d74d4c3d8680d9e61fd42))
- Append run log [skip ci] (loop) ([86e1474](https://github.com/y-miyazaki/config/commit/86e1474190376631e03a924d23b009eb4d26d12b))
- Update state [skip ci] (loop) ([4a7e61c](https://github.com/y-miyazaki/config/commit/4a7e61cc67e3f9d2ee610f12981421fa01797a56))
- Update state [skip ci] (loop) ([9bd18ea](https://github.com/y-miyazaki/config/commit/9bd18ea0a586e644171111e716c24cef39b5aa1a))
- Append run log [skip ci] (loop) ([cdee5e1](https://github.com/y-miyazaki/config/commit/cdee5e15b689520b10d49f9bb1785ec5d3bd0f1d))
- Update state [skip ci] (loop) ([3603856](https://github.com/y-miyazaki/config/commit/3603856051ac0080c3ee80125d514baf887ac020))
- Update state [skip ci] (loop) ([6cf2905](https://github.com/y-miyazaki/config/commit/6cf29050513796511faf40cc1b664ec6f083bc09))

## [1.8.19] - 2026-07-13

### Changed

- Align pins to v1.8.19 (dba789f) ([134c3b0](https://github.com/y-miyazaki/config/commit/134c3b03d624a0d4884c8285197427e7f4e07cd9))
- Finalize all pins v1.8.19 (4828344) ([dba789f](https://github.com/y-miyazaki/config/commit/dba789ff1d2fe4146e28b9128d61476c9c5576bd))
- Pin all to release v1.8.19 (aa83d9a) ([4828344](https://github.com/y-miyazaki/config/commit/4828344317149e19cb697d7dcb2a0cf1044cb167))
- Pin all to v1.8.19 (5cba13b) ([aa83d9a](https://github.com/y-miyazaki/config/commit/aa83d9a4ded0c972ee833e2cadb59857f0b1ed32))
- Update workflows to utilize explicit secrets mapping for maintenance bot ([5cba13b](https://github.com/y-miyazaki/config/commit/5cba13bb0996626a60e22421815205ace55ab8bd))

## [1.8.18] - 2026-07-13

### Changed

- Align pins to v1.8.18 (a4f597f) ([a3c85ba](https://github.com/y-miyazaki/config/commit/a3c85ba40048840ae454b720c4f845b45fae7b09))
- Finalize all pins v1.8.18 (4d93be4) ([a4f597f](https://github.com/y-miyazaki/config/commit/a4f597fa5f88923d8d0d012d356d5bc11409265f))
- Pin all to release v1.8.18 (873701a) ([4d93be4](https://github.com/y-miyazaki/config/commit/4d93be4adee01e60c48fb3deaee0ab7930e22fa6))
- Pin all to v1.8.18 (bcdeced) ([873701a](https://github.com/y-miyazaki/config/commit/873701ac06836bd2a8813e55edc44f29526ac41f))
- Add maintenance bot token generation and update workflows to use it ([bcdeced](https://github.com/y-miyazaki/config/commit/bcdeced6e62a31dbb5cc56043f874ab2873a9be7))

## [1.8.17] - 2026-07-13

### Changed

- Align pins to v1.8.17 (6f1947b) ([a8c7575](https://github.com/y-miyazaki/config/commit/a8c75754f830ffd4aa201a1cf1340ede8296cf8a))
- Finalize all pins v1.8.17 (0ed0898) ([6f1947b](https://github.com/y-miyazaki/config/commit/6f1947b75d02265f87cd97888193497add65ac7f))
- Pin all to release v1.8.17 (5d8dbb5) ([0ed0898](https://github.com/y-miyazaki/config/commit/0ed08987892ba7b169a46a4c4d58aafba0d52256))
- Pin all to v1.8.17 (fe30066) ([5d8dbb5](https://github.com/y-miyazaki/config/commit/5d8dbb56cea54537561e86da81184201fabe5a56))
- Finalize all pins v1.8.17 (fe15f0d) ([fe30066](https://github.com/y-miyazaki/config/commit/fe3006679ab2f80c530619894ee48b1e858d3e15))
- Pin all to release v1.8.17 (e40edea) ([442eac5](https://github.com/y-miyazaki/config/commit/442eac5028e7e229166d23078d22e054c61af52f))
- Pin all to v1.8.17 (85cdd84) ([4534eac](https://github.com/y-miyazaki/config/commit/4534eac4f96d3bd2efdce2ab033b297e58421ff7))
- Loop-automated update (attempt 1) (#366) ([f74661d](https://github.com/y-miyazaki/config/commit/f74661d956029e91ee7e346e30f384160762df75))
- Update loop-changelog to support undocumented releases ([85cdd84](https://github.com/y-miyazaki/config/commit/85cdd8420d16e571381c9add44e005d230a7d5a4))

## [1.8.16] - 2026-07-13

### Added

- Enhance failure detection and logging for startup failures (loop-ci-sweeper) ([4ec2afa](https://github.com/y-miyazaki/config/commit/4ec2afac47573cef117edf82166360498647299e))

### Changed

- Align pins to v1.8.16 (79d74d1) ([732e63a](https://github.com/y-miyazaki/config/commit/732e63a2937d807787b5316c684650b7667080db))
- Finalize all pins v1.8.16 (8171ef0) ([79d74d1](https://github.com/y-miyazaki/config/commit/79d74d1dadea776a3a99178c3e082e7fe5d7db65))
- Pin all to release v1.8.16 (5159954) ([8171ef0](https://github.com/y-miyazaki/config/commit/8171ef0fb582e1d650e87c3851c7d4136901740f))
- Pin all to v1.8.16 (4ec2afa) ([5159954](https://github.com/y-miyazaki/config/commit/515995443de1a545b589b5cc88b03b6e9006d845))

## [1.8.15] - 2026-07-13

### Fixed

- Restore workflow pins broken in finalize commit ([43fadab](https://github.com/y-miyazaki/config/commit/43fadab51578769b295a0a2a2a64ccd56941bbbf))

### Changed

- Align pins to v1.8.15 (905185e) ([78a7272](https://github.com/y-miyazaki/config/commit/78a7272b209511b559d75f5ef45e6f564c9b16a5))
- Finalize all pins v1.8.15 (b6b0f25) ([905185e](https://github.com/y-miyazaki/config/commit/905185e56867e4ba406ba7d77d34395ac969530e))
- Pin all to release v1.8.15 (96eb1d0) ([b6b0f25](https://github.com/y-miyazaki/config/commit/b6b0f2535131f1b189af9ca5f8abca81c476d372))
- Pin all to v1.8.15 (9cd7438) ([96eb1d0](https://github.com/y-miyazaki/config/commit/96eb1d0a2491e233fce6abb039c43ea4a46897c1))
- Remove nested composite actions and add lib tests (loop) ([9cd7438](https://github.com/y-miyazaki/config/commit/9cd74389135a1a4888f68a896ec9aed347bda3df))
- Sync workflow pins to release SHA e9584c0 ([703a60d](https://github.com/y-miyazaki/config/commit/703a60d6b2bf3f627ec52fbbd51de097a36abd8c))

#### Dependencies

- Update y-miyazaki/config digest to f4d9a47 (#357) (github-actions) ([0705e5c](https://github.com/y-miyazaki/config/commit/0705e5c607de110bc56e1bd08e196c045dc3621b))

## [1.8.14] - 2026-07-13

### Changed

- Finalize workflow pins v1.8.14 (c36da55) ([27acb41](https://github.com/y-miyazaki/config/commit/27acb41d6df94e81b05adce9a30d00241680dec9))
- Pin workflows to release v1.8.14 (6c2e00a) ([c36da55](https://github.com/y-miyazaki/config/commit/c36da5529289217d73a2c98d1493b688400a2a7c))
- Pin workflows to v1.8.14 (703a60d) ([6c2e00a](https://github.com/y-miyazaki/config/commit/6c2e00ac48b6424902da6f5eb0b5cb9795f94ed7))
- Finalize workflow pins for v1.8.14 (b338036) ([e9584c0](https://github.com/y-miyazaki/config/commit/e9584c0415c85cfb351b49cc13d5b88dc729768d))
- Pin workflows to v1.8.14 release (b255049) ([b338036](https://github.com/y-miyazaki/config/commit/b3380368e9a5ecabf60601d1feedf81031c387c1))
- Pin workflows to v1.8.14 (43fadab) ([b255049](https://github.com/y-miyazaki/config/commit/b25504956ed42e022112d6fa215efd4052902abe))
- Finalize workflow pins for v1.8.14 ([c3779fb](https://github.com/y-miyazaki/config/commit/c3779fb333745428fce5b749ca4b50a424154e22))
- Pin workflows to v1.8.14 release (22ac86b) ([f4d9a47](https://github.com/y-miyazaki/config/commit/f4d9a47e5dd291ae096004eeb77efc84cd3f7a17))
- Pin action internals to v1.8.14 tag ref ([22ac86b](https://github.com/y-miyazaki/config/commit/22ac86bfbe8f805f3a4277fe73c0bdfbd875af68))
- Pin workflows to v1.8.14 (2051327) ([ea3f5d0](https://github.com/y-miyazaki/config/commit/ea3f5d033aeaf6bdfeb2ab2ef8ffe4da9be6ff27))
- Pin config actions to v1.8.14 (pass 2) ([2051327](https://github.com/y-miyazaki/config/commit/205132765340fd775496c067a3841a6791455248))
- Pin config actions to v1.8.14 (pass 1) ([3b6cde7](https://github.com/y-miyazaki/config/commit/3b6cde76d477e0878c6c4bf84f47a6d63eb9e6f5))
- Enhance loop detection script with JSON handling functions ([ea3d28e](https://github.com/y-miyazaki/config/commit/ea3d28e1abe411e21443eba7f57c7d5cdab585f9))
- Update GitHub Actions to use version 1.8.13 for loop actions ([14c1564](https://github.com/y-miyazaki/config/commit/14c15649f9ad935ed18adf377fecaad4e7e15ae4))

## [1.8.13] - 2026-07-13

### Changed

- Update GitHub Actions to use version 1.8.12 for loop actions ([138fed8](https://github.com/y-miyazaki/config/commit/138fed890fd0a20e0ac1cfceb8d2c1752d177cce))

## [1.8.12] - 2026-07-13

### Changed

- Enhance JSON escaping function across multiple scripts ([ac1e7be](https://github.com/y-miyazaki/config/commit/ac1e7be20e48cdff0216362ecfca66e8459bceb6))
- Update documentation and references in AWS service comparison reports ([7c72d01](https://github.com/y-miyazaki/config/commit/7c72d017b76f50719135801f190964eb4010b2e4))
- Update GitHub Actions to use version 1.8.11 for loop actions ([576036c](https://github.com/y-miyazaki/config/commit/576036c0c9779b4c775003994fcd11c743af85f9))

## [1.8.11] - 2026-07-13

### Changed

- Update GitHub Actions to use version 1.8.10 for loop actions ([80b985d](https://github.com/y-miyazaki/config/commit/80b985dd67f10ac3604817999902c893fba578db))

## [1.8.10] - 2026-07-13

### Changed

- Update checklist documentation and generated files ([2764111](https://github.com/y-miyazaki/config/commit/276411164d29b6f174f4e64b6b25ea5fb2cc73a4))

## [1.8.9] - 2026-07-12

### Changed

- Update GitHub Actions to use version 1.8.8 for loop actions ([5a54080](https://github.com/y-miyazaki/config/commit/5a5408053a1d6bf357808590ae74f5ccb8eb31f4))
- Update GitHub Actions to use loop-install-cli and other actions version 1.8.8 ([0f703f2](https://github.com/y-miyazaki/config/commit/0f703f2b8c74ec8ce7bfa017431e69739c0cc7b6))

## [1.8.8] - 2026-07-12

### Fixed

- Change file permissions for update_run_ledger.sh and update devcontainer.json ([6aa8c76](https://github.com/y-miyazaki/config/commit/6aa8c76c4f1a720cd9b5d2ed25b234c4c095ac38))

### Changed

- Enhance loop workflows and documentation ([f8209c2](https://github.com/y-miyazaki/config/commit/f8209c294e79f51f618531ced4022e5a50c239a9))
- Enhance loop workflows and documentation ([8b68659](https://github.com/y-miyazaki/config/commit/8b686591fdbc2e3e670c8e6c5d2d9e431ed3380f))
- Update loop-changelog skill and related scripts ([f9396d5](https://github.com/y-miyazaki/config/commit/f9396d59b113cb8dd0dda1ceebc266a7a086e9d7))
- Update tool comparison matrix for AI agent hooks ([3c534a2](https://github.com/y-miyazaki/config/commit/3c534a2b6ee594a08eb6cce6ff02b391a42282f7))
- Update GitHub Actions to use loop-install-cli and other actions version 1.8.7 ([0247a76](https://github.com/y-miyazaki/config/commit/0247a7601c6f8efefb568c802efa8ca7bcdf959b))

#### Dependencies

- Lock file maintenance (#354) (mise) ([75a7436](https://github.com/y-miyazaki/config/commit/75a743620abf3bcc1ec3fae34f3d82c035024beb))

## [1.8.7] - 2026-07-12

### Changed

- Update GitHub Actions to use loop-install-cli and other actions version 1.8.6 ([7600459](https://github.com/y-miyazaki/config/commit/7600459ef9155b734fb641e68bc556f097bcfaeb))

## [1.8.6] - 2026-07-12

### Changed

- Enhance tool comparison matrix for AI agent hooks ([841a196](https://github.com/y-miyazaki/config/commit/841a1962c1ecbd79867cccc2cbf22a6c201afccf))
- Add loop-changelog skill and update related configurations ([d9a6a9b](https://github.com/y-miyazaki/config/commit/d9a6a9b51af78c6879a21baf4dc2b33d939a5407))
- Update documentation and scripts for loop-docs-triage skill ([edba084](https://github.com/y-miyazaki/config/commit/edba0848bb34ff183d759230e091a397168c86f6))
- Loop-automated update (attempt 1) (#350) ([e9c068e](https://github.com/y-miyazaki/config/commit/e9c068e8988a4a0405bcddfc47a0b8907e93fad6))

#### Dependencies

- Update dependency github:microsoft/apm to v0.24.0 (#353) (mise) ([fe7a10f](https://github.com/y-miyazaki/config/commit/fe7a10f4ef6f49a1a9722474f0f2653d4b3e585d))
- Update dependency pnpm to v11.10.0 (#313) (mise) ([4238e81](https://github.com/y-miyazaki/config/commit/4238e8154e6b6e50afd34c2b0ccdfbb28245d146))
- Update goreleaser to v2.17.0 (#352) (goreleaser) ([b4a0f6b](https://github.com/y-miyazaki/config/commit/b4a0f6b43587ba6c14e9ebb17e6a5db77220642a))

## [1.8.5] - 2026-07-11

### Changed

- Update GitHub Actions to use loop-install-cli and other actions version 1.8.4 ([2c56aa0](https://github.com/y-miyazaki/config/commit/2c56aa01ad05ff9a45d6dd0dfb3f65b39a03766c))

[1.12.38]: https://github.com/y-miyazaki/config/compare/v1.12.37...914aa2d19c9514891d705d28ce38da74db1a1f58
[1.12.37]: https://github.com/y-miyazaki/config/compare/v1.12.36...b9e86706accaa6414587e1a71730c4f8fbb18910
[1.12.36]: https://github.com/y-miyazaki/config/compare/v1.12.35...2adf40e618adf15f58f5b8596a2b5126dccdf699
[1.12.35]: https://github.com/y-miyazaki/config/compare/v1.12.34...bf697a3864dbb3abad6e060b60a351d9709e79a8
[1.12.34]: https://github.com/y-miyazaki/config/compare/v1.12.33...2b8fd876031b41e9de7ff80cb861dfe33eb25a1b
[1.12.33]: https://github.com/y-miyazaki/config/compare/v1.12.32...0ce18d67dc2cf592a7fd1494762c5411415b5207
[1.12.32]: https://github.com/y-miyazaki/config/compare/v1.12.31...8de0d2b4db878797fea2aa04b2fb54892ec93d45
[1.12.31]: https://github.com/y-miyazaki/config/compare/v1.12.30...c01560bea16c19d884ceedad1cbda4af8576bc22
[1.12.30]: https://github.com/y-miyazaki/config/compare/v1.12.29...e10eb5b60c74a087e51459c1db2414ccd0d7c8e8
[1.12.29]: https://github.com/y-miyazaki/config/compare/v1.12.28...04a0393187300956755713d4723758ed1e78f3ed
[1.12.28]: https://github.com/y-miyazaki/config/compare/v1.12.27...40c0990f23434118585624c5833ffff20a19a1d5
[1.12.27]: https://github.com/y-miyazaki/config/compare/v1.12.26...144e35782752101c55dca88dabd1d4ee903dbfc6
[1.12.26]: https://github.com/y-miyazaki/config/compare/v1.12.25...01b77fc5a0efd5f42562aad6e80905b36a81715c
[1.12.25]: https://github.com/y-miyazaki/config/compare/v1.12.24...002f96b38d9a932b22225e4ec7c61a35362fd8e1
[1.12.24]: https://github.com/y-miyazaki/config/compare/v1.12.23...f569bf5feaae1d9caf10bde264c164db6e13827e
[1.12.23]: https://github.com/y-miyazaki/config/compare/v1.12.22...b3f3954e5f3555001b6bf406b50b4dd23f67e02e
[1.12.22]: https://github.com/y-miyazaki/config/compare/v1.12.21...97a526a87b26dacb9baf03b4e0792d6a1542933f
[1.12.21]: https://github.com/y-miyazaki/config/compare/v1.12.20...7254e7996fe8a7e2b2d7cbedd4a41b2e0b13407f
[1.12.20]: https://github.com/y-miyazaki/config/compare/v1.12.19...aa73e4b92c299d98331ee121e194db9b50366885
[1.12.19]: https://github.com/y-miyazaki/config/compare/v1.12.18...95423e6021ad777a08fe91d961abd5605a024f64
[1.12.18]: https://github.com/y-miyazaki/config/compare/v1.12.17...de6fa4cb25527a1a462db71226ce96cd120f7c03
[1.12.17]: https://github.com/y-miyazaki/config/compare/v1.12.16...b484703b06acf3764e0baa3547f31b0f4914bb8e
[1.12.16]: https://github.com/y-miyazaki/config/compare/v1.12.15...0a663c6afd5515d366a57eb1c490a8514d2efee3
[1.12.15]: https://github.com/y-miyazaki/config/compare/v1.12.14...62fb65e73dca2fd536176b5a6b0b4bdb955bf07e
[1.12.14]: https://github.com/y-miyazaki/config/compare/v1.12.13...e04280b99b1453c338ce45f1b98eccc36367ecf9
[1.12.13]: https://github.com/y-miyazaki/config/compare/v1.12.12...d4f57eb17513050a32611db15d82fb9c3792f1c0
[1.12.12]: https://github.com/y-miyazaki/config/compare/v1.12.11...ca4de6c3dfd808a603dd09d3cf2881b8bf9f335a
[1.12.11]: https://github.com/y-miyazaki/config/compare/v1.12.10...eaf7a04e7da08c05fdbef28324db0334b1a51518
[1.12.10]: https://github.com/y-miyazaki/config/compare/v1.12.9...efdec894d1f66b643208c3027586a60bd0d31d0a
[1.12.9]: https://github.com/y-miyazaki/config/compare/v1.12.8...20694f21b02aafe2b5f1985133006b7ac984d1d7
[1.12.8]: https://github.com/y-miyazaki/config/compare/v1.12.7...7ea41a9f9ff9628ee2d1e08707d9d861d22c1017
[1.12.7]: https://github.com/y-miyazaki/config/compare/v1.12.6...5b2b4ce5162b9281f8314b47b8f941653bbd4dec
[1.12.6]: https://github.com/y-miyazaki/config/compare/v1.12.5...1722592a5b3ce8361acc44685d5c68fb21600f3e
[1.12.5]: https://github.com/y-miyazaki/config/compare/v1.12.4...13a388ba597bab83c536452c7d38973be361230c
[1.12.4]: https://github.com/y-miyazaki/config/compare/v1.12.3...28ac3938c5b7cde230117225db7e139f936e94e5
[1.12.3]: https://github.com/y-miyazaki/config/compare/v1.12.2...d74eff8da84e0d5986b1e778f66893c932790559
[1.12.2]: https://github.com/y-miyazaki/config/compare/v1.12.1...9b82ebc60914c05f631ebed67b0b60d4b96276bc
[1.12.1]: https://github.com/y-miyazaki/config/compare/v1.12.0...04d2c065fb58f38c6eb15c25791f43308b2d28eb
[1.12.0]: https://github.com/y-miyazaki/config/compare/v1.11.10...705e4c1cffd57a2a7450ca61f99dc5f78fee1183
[1.11.10]: https://github.com/y-miyazaki/config/compare/v1.11.9...eba9b5202b11c8af9542571ea05d10e47304dc54
[1.11.9]: https://github.com/y-miyazaki/config/compare/v1.11.8...60d1c7a61a6285f4bb684687fdf7a99efcb83a04
[1.11.8]: https://github.com/y-miyazaki/config/compare/v1.11.7...36abca981e84541099181bccd6402af942dd5061
[1.11.7]: https://github.com/y-miyazaki/config/compare/v1.11.6...7f21d7c28627fac6498db150dcba237e2f573db3
[1.11.6]: https://github.com/y-miyazaki/config/compare/v1.11.5...cba7236fc535b7a3279700a585aa6f5889a72b84
[1.11.5]: https://github.com/y-miyazaki/config/compare/v1.11.4...1e236bd61359d4d7f84b3e4ae96e8ebf6245040c
[1.11.4]: https://github.com/y-miyazaki/config/compare/v1.11.3...5cd3a9ecf11f734c914dec8de79db3cb88f9a3a0
[1.11.3]: https://github.com/y-miyazaki/config/compare/v1.11.2...1bf1f28e2e20485b8e3a35fdee0ac865ac8232c5
[1.11.2]: https://github.com/y-miyazaki/config/compare/v1.11.1...8f62223b49374f40a016a5367eb0bec5278e36da
[1.11.1]: https://github.com/y-miyazaki/config/compare/v1.11.0...81ac2ac1a4ace6cd7456c59f6097c151e1d2e2fa
[1.11.0]: https://github.com/y-miyazaki/config/compare/v1.10.5...c484b7f58ee3fc32c2bb9d4c80c6eed0393e1d0c
[1.10.5]: https://github.com/y-miyazaki/config/compare/v1.10.4...f3871b97ec3d395c6373b589a3a69c3bbb625ff8
[1.10.4]: https://github.com/y-miyazaki/config/compare/v1.10.3...6a21278f5a8d5f028370e29a97288399ca0ac7e7
[1.10.3]: https://github.com/y-miyazaki/config/compare/v1.10.2...786883bff3ca78ad1c72d7424c8f7f4f83bab3ca
[1.10.2]: https://github.com/y-miyazaki/config/compare/v1.10.1...16d03d024c19852ed608c09cb99b24a1e0822699
[1.10.1]: https://github.com/y-miyazaki/config/compare/v1.10.0...b3f81e1b304b66ffcaadc6553a94ba7901c08a8e
[1.10.0]: https://github.com/y-miyazaki/config/compare/v1.9.16...2f0b609a7456baed06979fcc05639ac6be38242e
[1.9.16]: https://github.com/y-miyazaki/config/compare/v1.9.15...619efea37d6fc3a47939f63d7c38d8f838f5241d
[1.9.15]: https://github.com/y-miyazaki/config/compare/v1.9.14...3875443aae2b0ec89efa6a3c3bdbc594ad4462bf
[1.9.14]: https://github.com/y-miyazaki/config/compare/v1.9.13...04b42b14773f264063526b4b0e675c18489f2501
[1.9.13]: https://github.com/y-miyazaki/config/compare/v1.9.12...5eea4824916e0193eb01c6ead96dd5241c91f1d6
[1.9.12]: https://github.com/y-miyazaki/config/compare/v1.9.11...51b50cb4fd63e9b9da76a8b0bd3c6597b0763220
[1.9.11]: https://github.com/y-miyazaki/config/compare/v1.9.10...3abd33a0f989cc822b05ab14000c087aa64455de
[1.9.10]: https://github.com/y-miyazaki/config/compare/v1.9.9...afefe9039498c217f204d19a4682c95deb6e4d69
[1.9.9]: https://github.com/y-miyazaki/config/compare/v1.9.8...ab1f8a2cd328e4335b9fde58f1569e528deb8799
[1.9.8]: https://github.com/y-miyazaki/config/compare/v1.9.7...baafc3262f3fc1aceec2e5043cbf4f9de4c45d47
[1.9.7]: https://github.com/y-miyazaki/config/compare/v1.9.6...c9f65f197397cc4e7f797148381b3c5b53bf15bf
[1.9.6]: https://github.com/y-miyazaki/config/compare/v1.9.5...24740d69ea56bf5b54c9815e168966a51fc0908c
[1.9.5]: https://github.com/y-miyazaki/config/compare/v1.9.4...53455d7f69e9baf9e4e708035321153bbec354e9
[1.9.4]: https://github.com/y-miyazaki/config/compare/v1.9.3...48aeeea484a2b74d90043c803523e0b80126a063
[1.9.3]: https://github.com/y-miyazaki/config/compare/v1.9.2...692397176eb84f691ce3a5eb0ba3acb38125adf8
[1.9.2]: https://github.com/y-miyazaki/config/compare/v1.9.1...c4ca6c4193026059c93c165fdff772bf894a1274
[1.9.1]: https://github.com/y-miyazaki/config/compare/v1.9.0...edb41ab1459e4450544283da50beb27fc7617e39
[1.9.0]: https://github.com/y-miyazaki/config/compare/v1.8.125...a00170af8db10cc0e55ab2662a12e1cefec791ca
[1.8.125]: https://github.com/y-miyazaki/config/compare/v1.8.124...af1b8a160e79cbd6fccb21d12036eb63fc779932
[1.8.124]: https://github.com/y-miyazaki/config/compare/v1.8.123...d44802e6d2205946090a4ef6cb85d4d22b7e6a1c
[1.8.123]: https://github.com/y-miyazaki/config/compare/v1.8.121...327f5778c6eeb733921fb00970960c4acafb4bfe
[1.8.121]: https://github.com/y-miyazaki/config/compare/v1.8.120...5da13eb637a89cfa6d46d1a254ccb2463d87c4df
[1.8.120]: https://github.com/y-miyazaki/config/compare/v1.8.119...fc7153542006aa1476d069debbd6e2b854463e8a
[1.8.119]: https://github.com/y-miyazaki/config/compare/v1.8.118...8103690c11ef708b382835505bbfb7eb5e7c1561
[1.8.118]: https://github.com/y-miyazaki/config/compare/v1.8.117...41e4748d29ae85324d581359f98a2fc6d89dadb3
[1.8.117]: https://github.com/y-miyazaki/config/compare/v1.8.116...64feb80c9d7d1203b0ab775967fbeaeb39846451
[1.8.116]: https://github.com/y-miyazaki/config/compare/v1.8.115...16f5972345cfa022bf804156bb34a62dc2d85e1e
[1.8.115]: https://github.com/y-miyazaki/config/compare/v1.8.114...6023dba529619cbd7234c96e2e9aadfa05d6db3c
[1.8.114]: https://github.com/y-miyazaki/config/compare/v1.8.113...2cd91cc15440e23964dd2193cb950d20f0083c77
[1.8.113]: https://github.com/y-miyazaki/config/compare/v1.8.112...a52fffabc51768550f43c5ea35493f312d75e8b0
[1.8.112]: https://github.com/y-miyazaki/config/compare/v1.8.111...0507d0cd4a8b8528f20c3f3144786b75292ff319
[1.8.111]: https://github.com/y-miyazaki/config/compare/v1.8.110...12ec819647128121975b5bd7861eff76818e16d2
[1.8.110]: https://github.com/y-miyazaki/config/compare/v1.8.109...6523de35e3ec346584eb575c2f276134aa138e04
[1.8.109]: https://github.com/y-miyazaki/config/compare/v1.8.108...a3dc545d5667c8c3987497f18637777204a56597
[1.8.108]: https://github.com/y-miyazaki/config/compare/v1.8.107...ba26b4a274a013866cc086d39e65fc4d33e3ed61
[1.8.107]: https://github.com/y-miyazaki/config/compare/v1.8.106...d4f6ae4d4b8fdae840b0c35a5d0a61d79aefa149
[1.8.106]: https://github.com/y-miyazaki/config/compare/v1.8.105...31327bf6a3beb5f39af19d192a70db75ae60e29a
[1.8.105]: https://github.com/y-miyazaki/config/compare/v1.8.104...3aedbf979f40b7e3a90188d550d93c587dff65f4
[1.8.104]: https://github.com/y-miyazaki/config/compare/v1.8.103...c14e8c8666d6edcea7eec23d8c0d20f0f1610707
[1.8.103]: https://github.com/y-miyazaki/config/compare/v1.8.102...3c71cc203f50908c901c6f0917711152c328c36c
[1.8.102]: https://github.com/y-miyazaki/config/compare/v1.8.101...ce98bd9b786c7d17b67910f73f1f5e548e0bf4ab
[1.8.101]: https://github.com/y-miyazaki/config/compare/v1.8.100...d4fa362e4fae0121bd002e9487f3db3ca660a744
[1.8.100]: https://github.com/y-miyazaki/config/compare/v1.8.99...6161084dd07868b76ba056e0717817347c266517
[1.8.99]: https://github.com/y-miyazaki/config/compare/v1.8.98...0f74a61f8478fdc6d984bd6deb937ef7901d4403
[1.8.98]: https://github.com/y-miyazaki/config/compare/v1.8.97...f3ede5f3e6b4eab2392edef0c9b1912c2721174f
[1.8.97]: https://github.com/y-miyazaki/config/compare/v1.8.96...6d19fdbb586624e8c23da19c0c2961a4f2bb5c1e
[1.8.96]: https://github.com/y-miyazaki/config/compare/v1.8.95...2c7fc32ab491c79b9e87a296a99d68d3b7839918
[1.8.95]: https://github.com/y-miyazaki/config/compare/v1.8.94...e3e0b48915de1940dc92525eb66b6452775246c3
[1.8.94]: https://github.com/y-miyazaki/config/compare/v1.8.93...5c63d4f17e325af80cb35f16c6a79240da564d9a
[1.8.93]: https://github.com/y-miyazaki/config/compare/v1.8.92...346ffb484d5d8430d864b4d7e9218367f53404a4
[1.8.92]: https://github.com/y-miyazaki/config/compare/v1.8.91...8d505770ce51faa61b0181756dafe6a630f4cc6f
[1.8.91]: https://github.com/y-miyazaki/config/compare/v1.8.90...533c1a7adb2db8a5d11976338085a5deb6ff80a5
[1.8.90]: https://github.com/y-miyazaki/config/compare/v1.8.89...60773602c5072b4fdb6752a32dd2cc660e098169
[1.8.89]: https://github.com/y-miyazaki/config/compare/v1.8.88...f1f51ff63c296fd06f85f01a670689ee0f8f2519
[1.8.88]: https://github.com/y-miyazaki/config/compare/v1.8.87...29b6b39fd05b90f7f1fda33f467679725235310e
[1.8.87]: https://github.com/y-miyazaki/config/compare/v1.8.86...85b694da37ac5e2e225409d46776ab668cfbda17
[1.8.86]: https://github.com/y-miyazaki/config/compare/v1.8.85...95643afe3234c58ceaa9c8d4ebf08e6b5706b71f
[1.8.85]: https://github.com/y-miyazaki/config/compare/v1.8.84...de782bdea32cf4aa332bc3b11f04daf5bbf9b14c
[1.8.84]: https://github.com/y-miyazaki/config/compare/v1.8.83...a5c658aac81562809f2314a99f8928412140c682
[1.8.83]: https://github.com/y-miyazaki/config/compare/v1.8.82...88107626b8696f174d7bee35c70f377657bfaa1e
[1.8.82]: https://github.com/y-miyazaki/config/compare/v1.8.81...af7a507bfb677cca56a6ac97a6f05666bb42a8cb
[1.8.81]: https://github.com/y-miyazaki/config/compare/v1.8.80...0c09ffce133525aaecb7ffbfd45053eefaf3daa0
[1.8.80]: https://github.com/y-miyazaki/config/compare/v1.8.79...368d248b83bc7bba4410a5858fe56a2f30a89f20
[1.8.79]: https://github.com/y-miyazaki/config/compare/v1.8.78...6268b2323ae57994b488f2262a41302b273ff50e
[1.8.78]: https://github.com/y-miyazaki/config/compare/v1.8.77...93f29ddb86b09e8c81f9e5e82b4c87446ffc17c6
[1.8.77]: https://github.com/y-miyazaki/config/compare/v1.8.76...06f84d98a415f02750132aada0da639380d8b125
[1.8.76]: https://github.com/y-miyazaki/config/compare/v1.8.75...c0501cf11737a931ff309d4079cebfaf796e7890
[1.8.75]: https://github.com/y-miyazaki/config/compare/v1.8.74...0017d3d0180d8daca8dc7842c32bd9213587360a
[1.8.74]: https://github.com/y-miyazaki/config/compare/v1.8.73...23e5cf3067e2caa53307b6f49d88545bd74af7f5
[1.8.73]: https://github.com/y-miyazaki/config/compare/v1.8.72...f08036eec97fcf6d488b7f0a522b0feae0fc37be
[1.8.72]: https://github.com/y-miyazaki/config/compare/v1.8.71...f6417a973be4e65076f589738f1c7776e8fe9926
[1.8.71]: https://github.com/y-miyazaki/config/compare/v1.8.70...8612741d8f077d90272d8ce341d070b49fbe4a62
[1.8.70]: https://github.com/y-miyazaki/config/compare/v1.8.69...303df93309a3b2f1df07096ca23d83bcdb0a472b
[1.8.69]: https://github.com/y-miyazaki/config/compare/v1.8.68...bd470e36adc4935cba33b1fdef81802d5b11dcf7
[1.8.68]: https://github.com/y-miyazaki/config/compare/v1.8.67...7e230aecc3007d1c7e8263e41bf3b7eb79d265bd
[1.8.67]: https://github.com/y-miyazaki/config/compare/v1.8.66...21ec79cfb0eb6e5a462a83ff2296c1df6f6c9caa
[1.8.66]: https://github.com/y-miyazaki/config/compare/v1.8.65...21201537b6f1f7cfd6b784e7c8192bf9052ea40c
[1.8.65]: https://github.com/y-miyazaki/config/compare/v1.8.64...8a1a0fde176521e2b992ba4f3ea0aa119333b648
[1.8.64]: https://github.com/y-miyazaki/config/compare/v1.8.63...faab08e963cabefc61b34524a3edff97cfcac544
[1.8.63]: https://github.com/y-miyazaki/config/compare/v1.8.62...44531129e584e57731c8c8d0dcb0154cb4bae0d0
[1.8.62]: https://github.com/y-miyazaki/config/compare/v1.8.61...dfa0b39309eb5ef075d543255f05e4d04c85e643
[1.8.61]: https://github.com/y-miyazaki/config/compare/v1.8.60...10f7147e1b7e3f4349d655f7ef6e3f20c314846c
[1.8.60]: https://github.com/y-miyazaki/config/compare/v1.8.59...d23ac04b070af6e1df85cfe175479a9511e6018b
[1.8.59]: https://github.com/y-miyazaki/config/compare/v1.8.58...8b07b501759bbe4716c759dfdbd914d4d5ebbdc3
[1.8.58]: https://github.com/y-miyazaki/config/compare/v1.8.57...00d6e7a9346341b5fc6318893ff71b80b670fd62
[1.8.57]: https://github.com/y-miyazaki/config/compare/v1.8.56...71c34979da6e9fc36c18431859f68c2680a5bb9f
[1.8.56]: https://github.com/y-miyazaki/config/compare/v1.8.55...01a42fc43c278cf8a38616de8de24fe7b6285f04
[1.8.55]: https://github.com/y-miyazaki/config/compare/v1.8.54...5a725c44406bb5a7d7e32cdc69ddf3fe20d4afd3
[1.8.54]: https://github.com/y-miyazaki/config/compare/v1.8.53...59dd8fabd9d9396711cb913ccc707da47634d164
[1.8.53]: https://github.com/y-miyazaki/config/compare/v1.8.52...a593e0f8e283e5595f1d31675a3a117bca713706
[1.8.52]: https://github.com/y-miyazaki/config/compare/v1.8.51...1d689aa8bf3617c8927c76db3f2ec79f874d7986
[1.8.51]: https://github.com/y-miyazaki/config/compare/v1.8.50...e6c9d54dd8acbc9f72e2ae78c735414e420aee50
[1.8.50]: https://github.com/y-miyazaki/config/compare/v1.8.49...1bdad6bbbe6c0acd740551a08a05e7eb3231a9a8
[1.8.49]: https://github.com/y-miyazaki/config/compare/v1.8.48...b7dbe0b8b43ebe4e476c2466c858fefd9b7728d9
[1.8.48]: https://github.com/y-miyazaki/config/compare/v1.8.47...af5d2849a2897c2bbfd13e54afb010a865c95b39
[1.8.47]: https://github.com/y-miyazaki/config/compare/v1.8.46...0563091c60057dabde8167fbb6e00bf3453639fc
[1.8.46]: https://github.com/y-miyazaki/config/compare/v1.8.45...7466dbe9ec68181e11c785572180b940b1e56b3c
[1.8.45]: https://github.com/y-miyazaki/config/compare/v1.8.44...580c092e719ab1d45b9fa7f19fda2ea6bef69d8f
[1.8.44]: https://github.com/y-miyazaki/config/compare/v1.8.43...c1fa67315e4c3b77c23526d019c5375ee151aeda
[1.8.43]: https://github.com/y-miyazaki/config/compare/v1.8.42...803cb1805788ec38018a16c44c26e2b01f6b95ef
[1.8.42]: https://github.com/y-miyazaki/config/compare/v1.8.41...4a0df8bd929df6eeddc8f1286bdda0ad129d11d7
[1.8.41]: https://github.com/y-miyazaki/config/compare/v1.8.40...14ad6edf009a0a68817066c32fd7f95e79616ccf
[1.8.40]: https://github.com/y-miyazaki/config/compare/v1.8.39...2c8c9ce50a31e97aeec3f32b06763bc1e2b23637
[1.8.39]: https://github.com/y-miyazaki/config/compare/v1.8.38...9ba61b96a0ba594c92eb957fed74482547a96fe7
[1.8.38]: https://github.com/y-miyazaki/config/compare/v1.8.37...7e0adb3e57ad6674028134e05e8cf33aef4e4fd5
[1.8.37]: https://github.com/y-miyazaki/config/compare/v1.8.36...1f0b8eb1e74a8e0b12bb6c2cfc71b92071084e48
[1.8.36]: https://github.com/y-miyazaki/config/compare/v1.8.35...e9f7e78c864e2bcdc0ed724ea718573f9ff4df55
[1.8.35]: https://github.com/y-miyazaki/config/compare/v1.8.34...3373cba072024c0883ccc3ebe38da46c481118f2
[1.8.34]: https://github.com/y-miyazaki/config/compare/v1.8.33...938701916a57f5f1f482bc2ddab9da3b2e5e91b3
[1.8.33]: https://github.com/y-miyazaki/config/compare/v1.8.32...c2e43ed67ab1e08878771acc267841f12e9f601f
[1.8.32]: https://github.com/y-miyazaki/config/compare/v1.8.31...7a51271120c6ab965a606d86d3cc4dbad8922477
[1.8.31]: https://github.com/y-miyazaki/config/compare/v1.8.30...73d74ce12720bcad2e95b56c30cf475d2a7e751a
[1.8.30]: https://github.com/y-miyazaki/config/compare/v1.8.29...0098282039f73bf3aba3a67a02568c0dec11c2a5
[1.8.29]: https://github.com/y-miyazaki/config/compare/v1.8.28...45afa9c0f1dd5b8227bfd9efc86345fd45b0e65c
[1.8.28]: https://github.com/y-miyazaki/config/compare/v1.8.27...7b0e8557d0544acef512cb7e5e81f96abf19bd44
[1.8.27]: https://github.com/y-miyazaki/config/compare/v1.8.26...918db24bc160b02462748456a742eba08c78cbf0
[1.8.26]: https://github.com/y-miyazaki/config/compare/v1.8.25...f2c4021e7dbe45f824eaf46d86641a3ff6624979
[1.8.25]: https://github.com/y-miyazaki/config/compare/v1.8.24...175b15b5ccc689524c9370247597666446007cc8
[1.8.24]: https://github.com/y-miyazaki/config/compare/v1.8.23...b69a441bbf15cf3d7a02f5fb7377f9ec81f14e45
[1.8.23]: https://github.com/y-miyazaki/config/compare/v1.8.22...8f636c5439196590a9de61b5ec4710bcbdd7cca5
[1.8.22]: https://github.com/y-miyazaki/config/compare/v1.8.21...4885292fd83f1a0db7d8bbdee476486ee566d4b6
[1.8.21]: https://github.com/y-miyazaki/config/compare/v1.8.20...98020d80e7a86fa253748b23b19443ff57f97e1b
[1.8.20]: https://github.com/y-miyazaki/config/compare/v1.8.19...fd6e4af7771901f16cd1780fa777f9f2c7539753
[1.8.19]: https://github.com/y-miyazaki/config/compare/v1.8.18...dba789ff1d2fe4146e28b9128d61476c9c5576bd
[1.8.18]: https://github.com/y-miyazaki/config/compare/v1.8.17...a4f597fa5f88923d8d0d012d356d5bc11409265f
[1.8.17]: https://github.com/y-miyazaki/config/compare/v1.8.16...6f1947b75d02265f87cd97888193497add65ac7f
[1.8.16]: https://github.com/y-miyazaki/config/compare/v1.8.15...79d74d1dadea776a3a99178c3e082e7fe5d7db65
[1.8.15]: https://github.com/y-miyazaki/config/compare/v1.8.14...905185e56867e4ba406ba7d77d34395ac969530e
[1.8.14]: https://github.com/y-miyazaki/config/compare/v1.8.13...f4d9a47e5dd291ae096004eeb77efc84cd3f7a17
[1.8.13]: https://github.com/y-miyazaki/config/compare/v1.8.12...138fed890fd0a20e0ac1cfceb8d2c1752d177cce
[1.8.12]: https://github.com/y-miyazaki/config/compare/v1.8.11...ac1e7be20e48cdff0216362ecfca66e8459bceb6
[1.8.11]: https://github.com/y-miyazaki/config/compare/v1.8.10...80b985dd67f10ac3604817999902c893fba578db
[1.8.10]: https://github.com/y-miyazaki/config/compare/v1.8.9...276411164d29b6f174f4e64b6b25ea5fb2cc73a4
[1.8.9]: https://github.com/y-miyazaki/config/compare/v1.8.8...5a5408053a1d6bf357808590ae74f5ccb8eb31f4
[1.8.8]: https://github.com/y-miyazaki/config/compare/v1.8.7...f8209c294e79f51f618531ced4022e5a50c239a9
[1.8.7]: https://github.com/y-miyazaki/config/compare/v1.8.6...7600459ef9155b734fb641e68bc556f097bcfaeb
[1.8.6]: https://github.com/y-miyazaki/config/compare/v1.8.5...fe7a10f4ef6f49a1a9722474f0f2653d4b3e585d
[1.8.5]: https://github.com/y-miyazaki/config/compare/v1.8.4...v1.8.5
